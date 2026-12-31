BEGIN;
SET LOCAL plpgsql.check_asserts=on;
DO $teste$
DECLARE
 u uuid := '143defab-b7b1-423c-a52a-d86782a901af';
 c uuid := '453defab-b7b1-423c-a52a-d86782a901af';
 x uuid := '563defab-b7b1-423c-a52a-d86782a901af';
 caso text;
BEGIN
 CALL entrada.preparar('cooperados','cooperados.csv',u);
 INSERT INTO entrada."lote_143defab-b7b1-423c-a52a-d86782a901af" (id_cliente,cidade,estado_civil,renda_mensal,score_credito,data_filiacao)
 VALUES (7,'BH','solteiro',1600,740,'2020-05-01'),(9,'SP','casado',2000,760,'2020-03-01');
 CALL entrada.publicar('cooperados',u,2);
 CALL entrada.preparar('contratos','contratos.csv',c);
 INSERT INTO entrada."lote_453defab-b7b1-423c-a52a-d86782a901af" VALUES
 (1,7,100.25,'2024-02-29',' ativo '),(2,7,199.75,'31/12/2024','PAGO');
 CALL entrada.publicar('contratos',c,2);
 ASSERT (SELECT count(*)=2 AND sum(valor_emprestimo)=300 FROM ouro.fato_credito);
 ASSERT (SELECT count(*)=366 FROM ouro.dim_calendario);
 ASSERT (SELECT sum(renda_mensal)=3600 FROM ouro.dim_cooperado);
 ASSERT (SELECT count(*)=2 FROM ouro.vw_cargas);
 FOREACH caso IN ARRAY ARRAY['duplicado','orfao','valor','data','contagem','vazio','status','repetido'] LOOP
  BEGIN
   IF caso='repetido' THEN CALL entrada.publicar('contratos',c,2); END IF;
   CALL entrada.preparar('contratos','contratos.csv',x);
   INSERT INTO entrada."lote_563defab-b7b1-423c-a52a-d86782a901af"
   SELECT 3,CASE WHEN caso='orfao' THEN 10 ELSE 7 END,
    CASE WHEN caso='valor' THEN -1 ELSE 20 END,
    CASE WHEN caso='data' THEN '31/02/2024' ELSE '2024-07-01' END,
    CASE WHEN caso='status' THEN ' ' ELSE 'PAGO' END
   FROM generate_series(1,CASE caso WHEN 'duplicado' THEN 2 WHEN 'vazio' THEN 0 ELSE 1 END);
   CALL entrada.publicar('contratos',x,CASE WHEN caso IN ('duplicado','contagem') THEN 2 ELSE 1 END);
   RAISE EXCEPTION 'Falha esperada em %',caso USING ERRCODE='ZX001';
  EXCEPTION WHEN SQLSTATE 'P0001' OR datetime_field_overflow THEN
    ASSERT (SELECT sum(valor_emprestimo)=300 FROM ouro.fato_credito);
    ASSERT NOT EXISTS(SELECT FROM entrada.historico_credito WHERE execucao=x);
  END;
 END LOOP;
END $teste$;
SET LOCAL ROLE powerbi_reader;
SELECT * FROM ouro.vw_indicadores_carteira;
SELECT count(*) FROM ouro.dim_cooperado;
SELECT count(*) FROM ouro.dim_calendario;
SELECT count(*) FROM ouro.fato_credito;
SELECT count(*) FROM ouro.vw_cargas;
DO $$ BEGIN
 ASSERT NOT has_table_privilege(current_user,'ouro.fato_credito','INSERT,UPDATE,DELETE');
 ASSERT NOT has_schema_privilege(current_user,'staging','USAGE');
 ASSERT NOT has_schema_privilege(current_user,'entrada','USAGE');
END $$;
ROLLBACK;
