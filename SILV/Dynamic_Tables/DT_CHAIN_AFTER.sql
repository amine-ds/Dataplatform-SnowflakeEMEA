/*
    Objet        : Table dynamique DT_CHAIN_AFTER
    Auteur       : CI/CD test
    Date         : 2026-12-07
    Description  : Deuxieme maillon de la chaine (TEST-005), lit
                   SILV.DT_CHAIN_ZBASE. Dans la MEME zone/type de dossier
                   que ZBASE : seule la detection par nom d'objet peut fixer
                   le bon ordre ici (la zone ne depart pas les deux). test
*/

-------
DECLARE
    vEnv varchar := 'QUA';
    vSchema varchar := 'SILV';
    vTable varchar := 'DT_CHAIN_AFTER';
    vTableComplet varchar := :vEnv || '.' || :vSchema || '.' || :vTable;
    vSource varchar := :vEnv || '.SILV.DT_CHAIN_ZBASE';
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
    COMMENT = 'Maillon 2/3 de la chaine de test TEST-005'
    AS
    SELECT
        ID,
        LB_LIBELLE,
        DT_CREATION
    FROM IDENTIFIER(:vSource);

    RETURN 'Table dynamique ' || :vTableComplet || ' creee avec succes';
END;
