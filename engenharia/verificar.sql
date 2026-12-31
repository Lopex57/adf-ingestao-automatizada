SELECT current_database() AS banco, current_user AS usuario,
 (SELECT count(*) FROM staging.cooperados) AS cooperados_origem,
 (SELECT count(*) FROM ouro.dim_cooperado) AS cooperados_ouro,
 (SELECT count(*) FROM staging.contratos) AS contratos_origem,
 (SELECT count(*) FROM ouro.fato_credito) AS contratos_ouro,
 (SELECT count(*) FROM ouro.fato_credito f LEFT JOIN ouro.dim_cooperado d USING(id_cliente)
 WHERE d.id_cliente IS NULL) AS orfaos,
 (SELECT count(*) FROM ouro.dim_calendario) AS dias,
 (SELECT count(*) FROM ouro.vw_cargas) AS fontes_auditadas,
 (SELECT rolcanlogin FROM pg_roles WHERE rolname='powerbi_reader') AS login_ativo,
 has_table_privilege('powerbi_reader','ouro.fato_credito','SELECT') AS leitura,
 has_table_privilege('powerbi_reader','ouro.fato_credito','INSERT,UPDATE,DELETE') AS escrita,
 current_setting('ssl') AS ssl;
