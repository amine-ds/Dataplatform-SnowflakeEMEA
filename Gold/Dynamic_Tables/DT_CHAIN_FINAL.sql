/*
    Objet        : Table dynamique DT_CHAIN_FINAL
    Auteur       : CI/CD test
    Date         : 2026-12-067
    Description  : Troisieme et dernier maillon de la chaine (TEST-005),
                   lit SILV.DT_CHAIN_AFTER.
*/------
DECLARE
    vEnv varchar := 'QUA';
    vSchema varchar := 'Gold';
    vTable varchar := 'DT_CHAIN_FINAL';
    vTableComplet varchar := :vEnv || '.' || :vSchema || '.' || :vTable;
    vSource varchar := :vEnv || '.SILV.DT_CHAIN_AFTER';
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
    COMMENT = 'Maillon 3/3 de la chaine de test TEST-005'
    AS
    SELECT
        ID,--test
        LB_LIBELLE,
        DT_CREATION
    FROM IDENTIFIER(:vSource);

    RETURN 'Table dynamique ' || :vTableComplet || ' creee avec succes';
END;
