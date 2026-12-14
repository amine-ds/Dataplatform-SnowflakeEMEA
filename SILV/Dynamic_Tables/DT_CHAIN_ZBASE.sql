/*
    Objet        : Table dynamique DT_CHAIN_ZBASE
    Auteur       : CI/CD test
    Date         : 2026-12-067
    Description  : Premier maillon de la chaine (TEST-005), lit la table
                   source BROZ.DT_CHAIN_SOURCE. Nommee "Z..." volontairement
                   pour verifier que la detection ne depend pas de l'ordre
                   alphabetique des fichiers (DT_CHAIN_AFTER doit quand
                   meme etre deploye APRES celui-ci, malgre A < Z).
*/

-----------
DECLARE
    vEnv varchar := 'QUA';
    vSchema varchar := 'SILV';
    vTable varchar := 'DT_CHAIN_ZBASE';
    vTableComplet varchar := :vEnv || '.' || :vSchema || '.' || :vTable;
    vSource varchar := :vEnv || '.BROZ.DT_CHAIN_SOURCE';
BEGIN
    USE DATABASE IDENTIFIER(:vEnv);

    CREATE OR REPLACE DYNAMIC TABLE IDENTIFIER(:vTableComplet)
    (
        ID NUMBER COMMENT 'Identifiant technique',
        LB_LIBELLE VARCHAR COMMENT 'Libelle de test',
        DT_CREATION TIMESTAMP_NTZ COMMENT 'Date de creation de la ligne'
    )
    TARGET_LAG = DOWNSTREAM
    WAREHOUSE = NP_COMPUTE_WH
    REFRESH_MODE = INCREMENTAL
    INITIALIZE = ON_CREATE
    COMMENT = 'Maillon 1/3 de la chaine de test TEST-005'
    AS
    SELECT
        ID,
        LB_LIBELLE,
        DT_CREATION
    FROM IDENTIFIER(:vSource);

    RETURN 'Table dynamique ' || :vTableComplet || ' creee avec succes';
END;
