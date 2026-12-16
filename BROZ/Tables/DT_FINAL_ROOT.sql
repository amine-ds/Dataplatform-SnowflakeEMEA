/*
    Objet        : Table DT_FINAL_ROOT
    Auteur       : CI/CD test
    Date         : 2026-12-06
sedcriptio,
  
*/
DECLARE
    vEnv varchar := 'QUA';
    vSchema varchar := 'BROZ';
    vTable varchar := 'DT_FINAL_ROOT';
    vTableComplet varchar := :vEnv || '.' || :vSchema || '.' || :vTable;
BEGIN
    USE DATABASE IDENTIFIER(:vEnv);

    CREATE TABLE IF NOT EXISTS IDENTIFIER(:vTableComplet)
    (
        ID NUMBER COMMENT 'Identifiant technique',
        LB_LIBELLE VARCHAR COMMENT 'Libelle de test',
        DT_CREATION TIMESTAMP_NTZ COMMENT 'Date de creation de la ligne'
    )
    COMMENT = 'Table source du test de dependance TEST-008';

    INSERT INTO IDENTIFIER(:vTableComplet) (ID, LB_LIBELLE, DT_CREATION)
    SELECT SEQ4(), 'Ligne ' || SEQ4()::VARCHAR, CURRENT_TIMESTAMP()
    FROM TABLE(GENERATOR(ROWCOUNT => 5));

    RETURN 'Table ' || :vTableComplet || ' creee avec succes';
END;--
