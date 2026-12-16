# Dataplatform-SnowflakeEMEA — scripts SQL Snowflake

Ce dépôt contient le code SQL à déployer sur Snowflake, les 3 branches
longues `DEV`/`QUA`/`PRD`, **et** le workflow GitHub Actions complet
(`.github/workflows/snowflake-cicd.yml`) avec ses Environments `QUA`/`PRD`
et leurs secrets Snowflake (voir section 5). Seuls les scripts Python
partagés (lint, déploiement, tri des dépendances) vivent dans un dépôt
séparé et mutualisé :
**[amine-ds/Dataplatform-SnowflakeEMEA-Admin](https://github.com/amine-ds/Dataplatform-SnowflakeEMEA-Admin)**
— le workflow les récupère via un second checkout à chaque run ; ce
dépôt-ci n'a lui-même accès à aucun secret.

## 1. Modèle de branches

```
PRD ──(create branch TICKET-123)──> TICKET-123
                                        │
                                        ▼  merge, aucune pipeline
                                       DEV
                                        │
                                        ▼  PR vers QUA (branche Git) :
                                        │  lint + déploiement automatique
                                        │  sur l'environnement Snowflake QUA
                                       QUA
                                        │
                                        ▼  PR vers PRD : lint + déploiement
                                            sur PRD, validation manuelle requise
                                       PRD
```

- Une branche de ticket est créée **depuis `PRD`**, généralement nommée
  d'après le numéro de ticket.
- Merge dans `DEV` : **aucune pipeline ne se déclenche** (vous avez déjà
  testé manuellement sur votre environnement DEV avant ce merge).
- PR vers la branche Git `QUA` : lint + déploiement automatique sur
  l'environnement Snowflake `QUA`, sans validation manuelle.
- PR vers `PRD` : lint + déploiement sur `PRD`, avec validation manuelle
  obligatoire d'un admin Snowflake.

> La branche Git s'appelait à l'origine `QUAL` et le GitHub Environment
> `qua` (minuscules), précisément pour éviter qu'ils portent le même nom
> que l'environnement/code Snowflake `QUA` (vEnv). Les deux ont depuis été
> renommés en majuscules : la branche Git `QUA`, le code d'environnement
> Snowflake `QUA` (vEnv) et le GitHub Environment `QUA` portent maintenant
> **le même nom, dans les trois espaces de nommage**. Ce sont toujours
> trois choses différentes (une branche Git, une valeur substituée dans
> le SQL, un Environment GitHub avec ses secrets et son reviewer
> obligatoire) — à garder en tête en cas de confusion dans les logs ou la
> documentation. Le nom du GitHub Environment doit correspondre
> **exactement**, y compris la casse, à `environment_name` dans le
> workflow (section 5.2) : un renommage de l'Environment qui ne serait pas
> suivi d'une mise à jour du YAML fait créer par GitHub un nouvel
> Environment vide à la volée, sans secret ni reviewer obligatoire.

Comme auparavant, le déploiement a lieu **avant** le merge (sur la PR
elle-même) : attendez que la PR passe au vert avant de la merger.

Le workflow **ne committe jamais rien** sur votre branche : `vEnv` et le
warehouse restent toujours écrits dans le fichier avec leur valeur
**non-prod** (`vEnv='QUA'` ou `vEnv='DEV'`, warehouse préfixé `NP_`), quel
que soit l'environnement réellement déployé — voir section 3.

## 2. Arborescence attendue

```
BROZ/                        zone bronze
  Tables/, Stage/, Tasks/, Streams/, File_Format/, Storage_Integrations/...
BROZ_RESTRICTED/              zone bronze restreinte (même rang que BROZ)
SILV/                        zone silver
  Tables/, Dynamic_Tables/, Views/, Function/, Procedures/, Stage/, Tasks/, Streams/...
Gold/                        zone gold
  Tables/, Dynamic_Tables/, Stage/, Tasks/, Streams/, Storage_Integrations/...
pipeline-zones.json           déclare les zones ci-dessus et leur ordre de déploiement
.github/workflows/snowflake-cicd.yml   workflow appelant (invoque Dataplatform-SnowflakeEMEA-Admin)
```

Chaque zone (`BROZ`, `SILV`, `Gold`) est à la racine du dépôt — pas sous un
dossier `sql/` — avec un sous-dossier par type d'objet (ignoré par le calcul
de zone/ordre). `pipeline-zones.json` déclare ces noms de zone et leur
rang de déploiement ; sans lui, `Dataplatform-SnowflakeEMEA-Admin` utiliserait sa convention
par défaut (`sql/brz|slv|gld/`), qui ne correspond pas à notre organisation.

Chaque fichier `.sql` est un bloc anonyme Snowflake Scripting
(`DECLARE ... BEGIN ... END;`), déployé d'un bloc.

## 3. Conventions attendues par le lint

- Pas de `SELECT *` (hors `COUNT(*)`).
- **La seule variable de session à déclarer est `vEnv`** (pas de
  `vSchema`/`vTable`/`vTableComplet` séparés) : `USE DATABASE
  IDENTIFIER(:vEnv);` en début de bloc suffit à fixer la base, le schéma
  et l'objet restent écrits en dur (ex. `CREATE OR REPLACE DYNAMIC TABLE
  SILV.MA_TABLE`).
- `vEnv` déclarée **avec la valeur `'QUA'` ou `'DEV'`, jamais `'PRD'`**
  (`DECLARE vEnv varchar := 'QUA'`) : le développeur committe la valeur
  sur laquelle il a testé localement, peu importe laquelle des deux (même
  convention que pour le warehouse ci-dessous — le fichier contient
  toujours une valeur non-prod). **Au déploiement, cette valeur est
  remplacée en mémoire par la cible réelle (QUA ou PRD) à chaque fois**,
  quelle que soit la valeur de départ dans le fichier — y compris si elle
  vaut `'DEV'`, jamais une cible de déploiement elle-même ; le
  remplacement n'est un no-op que si la valeur du fichier est déjà
  strictement identique à la cible — jamais réécrite sur disque. Le lint
  **bloque** toute PR qui committerait `vEnv='PRD'` (règle
  `no-prod-venv-in-file`).
- **Une seule base par environnement** (`DEV`, `QUA`, `PRD`) ; les zones
  (`BROZ`/`BROZ_RESTRICTED`/`SILV`/`Gold`) sont des **schémas** à
  l'intérieur de cette base, pas des bases séparées. Référencer la base
  via `vEnv` (ex. `IDENTIFIER(:vEnv)`), jamais en dur.
- Pas de nom de base en dur (`DEV`/`QUA`/`PRD` utilisé tel quel ailleurs que
  dans la déclaration de la variable `vEnv`).
- Un warehouse référencé en dur (`WAREHOUSE = ...`, utilisé par les tables
  dynamiques et les tasks — cette clause n'accepte pas de variable de
  session) **doit toujours être écrit dans le fichier avec le préfixe
  non-prod** (ex. `NP_COMPUTE_WH`, warehouse non-prod partagé par DEV et
  QUA) : c'est la seule valeur versionnée. Au déploiement sur `QUA`, le
  nom reste tel quel. Au déploiement sur `PRD`, le préfixe `NP_` est
  retiré **uniquement en mémoire**, pour la requête envoyée à Snowflake —
  jamais réécrit sur disque. Le lint **bloque** toute PR qui committerait
  un `WAREHOUSE = ...` sans préfixe `NP_` (règle `no-prod-warehouse-in-file`).

Ni `vEnv` ni le warehouse ne sont jamais réécrits sur disque : un fichier
donné a donc toujours le même contenu, quelle que soit la branche où on le
regarde — aucune divergence possible entre branches à cause d'un
déploiement passé (une version antérieure de cette pipeline réécrivait ces
deux champs sur la branche de la PR après chaque déploiement réussi, ce qui
faisait paraître modifiés, dans les PR suivantes, des fichiers qu'un
ticket ne touchait pourtant pas réellement).
- Pas de mot de passe ni de clé privée en clair dans le script.

Recommandé mais **optionnel** (ne bloque jamais) : un en-tête de
commentaire en début de fichier (bloc `/* ... Auteur / Date / Description
... */`). Absent, il est signalé en `::warning::` dans l'onglet *Files
changed* et dans le résumé de la PR (règle `require-header-comment`), mais
le job lint passe quand même et le déploiement n'est pas bloqué.

## 4. Dépendances entre scripts d'une même PR

L'ordre de déploiement entre les fichiers d'une PR est **détecté
automatiquement** pour les objets `TABLE`, `VIEW`, `TASK`, `FUNCTION`,
`PROCEDURE`, `STREAM` et `STAGE` : si le nom de l'objet créé par un script
(le nom donné à la variable utilisée dans le `CREATE ... IDENTIFIER(:var)`)
apparaît dans un autre script de la même PR, ce premier script est déployé
avant. Rien à faire dans le cas général — y compris pour un objet déjà
déployé par une PR précédente, qui n'a besoin d'aucune déclaration.

Une `TASK` est en plus **toujours déployée en dernier** parmi les fichiers
sans contrainte restante d'une même zone (elle consomme en général tout le
reste : tables, vues, fonctions, procédures, streams). C'est une règle de
départage par défaut, pas une contrainte dure : une dépendance explicite
(détectée automatiquement ou via `-- depends-on`, ci-dessous) reste
toujours prioritaire et peut très bien forcer une task à être déployée
*avant* un autre fichier.

Dans les cas que la détection automatique ne peut pas voir (SQL dynamique,
nom construit morceau par morceau — ou un type d'objet non listé ci-dessus,
qui n'est jamais vu comme un objet "créé"), ajouter dans l'en-tête du
script concerné :
```sql
-- depends-on: NOM_OBJET
```
(plusieurs noms possibles, séparés par des virgules). L'ordre calculé et la
raison de chaque dépendance détectée sont affichés dans le résumé de la PR
dès le job `lint` — donc visibles avant toute validation manuelle.

Pour le détail du fonctionnement du lint et du déploiement eux-mêmes (tri,
réécriture de `vEnv`/warehouse...), voir le README de
[Dataplatform-SnowflakeEMEA-Admin](https://github.com/amine-ds/Dataplatform-SnowflakeEMEA-Admin).

## 5. Mise en place (comptes de service, Environments, secrets)

Tout se fait **dans ce dépôt** (`amine-ds/Dataplatform-SnowflakeEMEA`), pas dans
`Dataplatform-SnowflakeEMEA-Admin` : c'est ce dépôt qui déclenche le déploiement et dont le
job `deploy` référence `environment:` — voir section 1 pour pourquoi
(les secrets d'un Environment ne traversent pas les dépôts via un
reusable workflow).

### 5.1 Comptes de service Snowflake

Deux comptes suffisent (aucun déploiement automatique ne va sur DEV). Une
seule base par environnement (`QUA`, `PRD`) ; les zones sont des schémas à
l'intérieur :

```sql
-- Compte QUAL : accès uniquement à la base QUA
CREATE USER SVC_CICD_QUAL
  RSA_PUBLIC_KEY = '<clé publique PEM>'
  DEFAULT_ROLE = ROLE_CICD_QUAL
  DEFAULT_WAREHOUSE = <NOM_WAREHOUSE_QUAL>
  MUST_CHANGE_PASSWORD = FALSE;

CREATE ROLE ROLE_CICD_QUAL;
GRANT USAGE ON WAREHOUSE <NOM_WAREHOUSE_QUAL> TO ROLE ROLE_CICD_QUAL;
GRANT ALL ON DATABASE QUA TO ROLE ROLE_CICD_QUAL;
GRANT ALL ON ALL SCHEMAS IN DATABASE QUA TO ROLE ROLE_CICD_QUAL;
GRANT ALL ON FUTURE SCHEMAS IN DATABASE QUA TO ROLE ROLE_CICD_QUAL;
GRANT ALL ON ALL TABLES IN DATABASE QUA TO ROLE ROLE_CICD_QUAL;
GRANT ALL ON FUTURE TABLES IN DATABASE QUA TO ROLE ROLE_CICD_QUAL;
GRANT ROLE ROLE_CICD_QUAL TO USER SVC_CICD_QUAL;

-- Compte PROD : accès uniquement à la base PRD
CREATE USER SVC_CICD_PROD
  RSA_PUBLIC_KEY = '<clé publique PEM>'
  DEFAULT_ROLE = ROLE_CICD_PROD
  DEFAULT_WAREHOUSE = <NOM_WAREHOUSE_PROD>
  MUST_CHANGE_PASSWORD = FALSE;

CREATE ROLE ROLE_CICD_PROD;
GRANT USAGE ON WAREHOUSE <NOM_WAREHOUSE_PROD> TO ROLE ROLE_CICD_PROD;
GRANT ALL ON DATABASE PRD TO ROLE ROLE_CICD_PROD;
GRANT ALL ON ALL SCHEMAS IN DATABASE PRD TO ROLE ROLE_CICD_PROD;
GRANT ALL ON FUTURE SCHEMAS IN DATABASE PRD TO ROLE ROLE_CICD_PROD;
GRANT ALL ON ALL TABLES IN DATABASE PRD TO ROLE ROLE_CICD_PROD;
GRANT ALL ON FUTURE TABLES IN DATABASE PRD TO ROLE ROLE_CICD_PROD;
GRANT ROLE ROLE_CICD_PROD TO USER SVC_CICD_PROD;
```

Génération de la paire de clés (une fois, en local, jamais commitée) :

```bash
openssl genrsa 2048 | openssl pkcs8 -topk8 -inform PEM -out rsa_key.p8 -nocrypt
openssl rsa -in rsa_key.p8 -pubout -out rsa_key.pub
```
`rsa_key.pub` (sans les en-têtes `-----BEGIN/END-----`) va dans
`RSA_PUBLIC_KEY` côté Snowflake ; `rsa_key.p8` va dans le secret GitHub
`SNOWFLAKE_PRIVATE_KEY`.

> Important : chaque rôle ne doit avoir **aucun droit** sur les objets de
> l'autre environnement.

### 5.2 GitHub Environments — dans CE dépôt (Dataplatform-SnowflakeEMEA)

`Settings > Environments` sur `amine-ds/Dataplatform-SnowflakeEMEA` → créer deux
environnements, nommés **exactement** `QUA` et `PRD` (en majuscules — un
nom différent, y compris une différence de casse, fait créer un nouvel
Environment vide à la volée, sans secret, symptôme observé : "Secrets
manquants" alors qu'ils sont bien configurés ailleurs, sous un autre
nom) :

**`QUA`**
- Pas de "Required reviewers" (déploiement automatique, sans validation).
- Environment secrets : `SNOWFLAKE_ACCOUNT`, `SNOWFLAKE_USER`
  (`SVC_CICD_QUAL`), `SNOWFLAKE_PRIVATE_KEY`,
  `SNOWFLAKE_PRIVATE_KEY_PASSPHRASE` (si clé chiffrée), `SNOWFLAKE_ROLE`
  (`ROLE_CICD_QUAL`), `SNOWFLAKE_WAREHOUSE`.

**`PRD`**
- **Required reviewers** : les comptes GitHub des admins Snowflake
  habilités à valider le déploiement prod.
- Ne PAS restreindre "Deployment branches and tags" à une branche : pour
  un job déclenché par une PR, la branche du run est
  `refs/pull/<n>/merge`, jamais `PRD` littéralement — laisser
  "No restriction".
- Environment secrets : mêmes noms, avec les valeurs du compte
  `SVC_CICD_PROD`/`ROLE_CICD_PROD`.

Ces noms (`QUA`/`PRD`) doivent correspondre exactement, **y compris la
casse**, à l'expression `environment:` du job `deploy` dans
`.github/workflows/snowflake-cicd.yml` (sortie `environment_name` du job
`determine-target`).

> Si ces Environments s'appelaient auparavant `qua`/`prd` (minuscules) et
> que vous les renommez en `QUA`/`PRD` : faites-le dans le même mouvement
> que le merge du YAML qui écrit `environment_name=QUA`/`PRD` (déjà fait
> dans ce dépôt). Entre les deux, toute PR vers `PRD` déclenchera un
> `deploy` qui pointe vers un Environment introuvable à l'ancienne casse
> → GitHub en crée un nouveau vide, sans secret ni reviewer obligatoire :
> le déploiement échoue proprement (secrets manquants) sur `QUA`, mais sur
> `PRD` c'est surtout la perte silencieuse de la validation manuelle qui
> est dangereuse. Si le renommage a déjà eu lieu côté GitHub, vérifiez
> immédiatement dans `Settings > Environments > PRD` que "Required
> reviewers" est toujours configuré sur l'Environment qui porte
> maintenant ce nom.
