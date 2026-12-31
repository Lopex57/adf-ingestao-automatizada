-- Migração para a instalação existente. Executar o arquivo inteiro em uma transação.
BEGIN;
SET LOCAL lock_timeout = '8s';
CREATE SCHEMA IF NOT EXISTS ouro;
CREATE TABLE IF NOT EXISTS entrada.historico_credito(
 execucao uuid PRIMARY KEY, destino text NOT NULL, linhas bigint NOT NULL,
 publicado_em timestamptz NOT NULL DEFAULT clock_timestamp()
);
CREATE OR REPLACE FUNCTION entrada.data_credito(v text) RETURNS date
LANGUAGE plpgsql IMMUTABLE STRICT AS $f$
DECLARE d text := btrim(v);
BEGIN
 IF d ~ '^[0-9]{2}/[0-9]{2}/[0-9]{4}$' THEN
   RETURN make_date(right(d,4)::int,substr(d,4,2)::int,left(d,2)::int);
 ELSIF d ~ '^[0-9]{4}-[0-9]{2}-[0-9]{2}$' THEN
   RETURN make_date(left(d,4)::int,substr(d,6,2)::int,right(d,2)::int);
 END IF;
 RAISE EXCEPTION 'Data fora do formato AAAA-MM-DD ou DD/MM/AAAA';
END $f$;

CREATE OR REPLACE VIEW prata.v_contratos AS
 SELECT id_contrato,id_cliente,valor_emprestimo,
 entrada.data_credito(data_contrato) AS data_contrato, upper(btrim(status)) AS status
 FROM staging.contratos;

CREATE OR REPLACE VIEW ouro.dim_cooperado AS
 SELECT d.id_cliente,d.estado_civil,d.data_filiacao,l.cidade,
 s.renda_mensal,s.score_credito
 FROM prata.dim_cooperados d
 JOIN prata.dim_localidade l USING(id_cidade)
 JOIN staging.cooperados s USING(id_cliente);
CREATE OR REPLACE VIEW ouro.fato_credito AS
 SELECT id_contrato,id_cliente,valor_emprestimo,data_contrato,status
 FROM prata.v_contratos;
CREATE OR REPLACE VIEW ouro.dim_calendario AS
 WITH limites AS (
 SELECT date_trunc('year',coalesce(min(data_contrato),current_date)::timestamp) AS inicio,
 date_trunc('year',coalesce(max(data_contrato),current_date)::timestamp)+interval '1 year - 1 day' AS fim
 FROM ouro.fato_credito)
 SELECT d::date AS data,extract(year from d)::integer AS ano,
 extract(quarter from d)::integer AS trimestre,extract(month from d)::integer AS mes,
 to_char(d,'YYYY-MM') AS ano_mes
 FROM limites CROSS JOIN LATERAL generate_series(inicio,fim,interval '1 day') AS g(d);
CREATE OR REPLACE VIEW ouro.vw_indicadores_carteira AS
 SELECT status,count(*) AS contratos,count(distinct id_cliente) AS cooperados,
 sum(valor_emprestimo) AS valor_contratado,avg(valor_emprestimo) AS ticket_medio
 FROM ouro.fato_credito GROUP BY status;
CREATE OR REPLACE VIEW ouro.vw_cargas AS
 SELECT DISTINCT ON (destino) destino,linhas,publicado_em,execucao::text AS execucao
 FROM entrada.historico_credito ORDER BY destino,publicado_em DESC;

CREATE OR REPLACE PROCEDURE entrada.validar_credito()
LANGUAGE plpgsql AS $v$
BEGIN
 IF EXISTS(SELECT FROM staging.cooperados WHERE id_cliente IS NULL OR nullif(btrim(cidade),'') IS NULL
  OR renda_mensal<0 OR renda_mensal::text IN ('NaN','Infinity') OR score_credito NOT BETWEEN 0 AND 1000)
 OR EXISTS(SELECT FROM staging.cooperados GROUP BY id_cliente HAVING count(*)>1)
 OR EXISTS(SELECT FROM staging.cooperados s LEFT JOIN ouro.dim_cooperado d USING(id_cliente)
  WHERE d.id_cliente IS NULL OR upper(btrim(s.cidade)) IS DISTINCT FROM d.cidade)
 OR (SELECT count(*) FROM staging.cooperados)<>(SELECT count(*) FROM ouro.dim_cooperado)
 THEN RAISE EXCEPTION 'Cooperados inconsistentes, duplicados ou ausentes na Prata'; END IF;
 IF EXISTS(SELECT FROM prata.v_contratos c LEFT JOIN ouro.dim_cooperado d USING(id_cliente)
  WHERE c.id_contrato IS NULL OR d.id_cliente IS NULL OR c.valor_emprestimo IS NULL
  OR c.valor_emprestimo<=0 OR c.valor_emprestimo::text IN ('NaN','Infinity')
  OR c.data_contrato IS NULL OR nullif(c.status,'') IS NULL)
 OR EXISTS(SELECT FROM staging.contratos GROUP BY id_contrato HAVING count(*)>1)
 THEN RAISE EXCEPTION 'Contrato duplicado, incompleto, sem cooperado ou com valor inválido'; END IF;
END $v$;

DO $setup$
BEGIN
 IF to_regprocedure('entrada.publicar_base_credito(text,uuid,bigint)') IS NULL THEN
  ALTER PROCEDURE entrada.publicar(text,uuid,bigint) RENAME TO publicar_base_credito;
 END IF;
 IF NOT EXISTS (SELECT FROM pg_roles WHERE rolname='powerbi_reader') THEN
  CREATE ROLE powerbi_reader NOLOGIN NOSUPERUSER NOCREATEDB NOCREATEROLE NOINHERIT;
  COMMENT ON ROLE powerbi_reader IS 'Leitor Ouro do projeto credito';
 ELSIF NOT EXISTS (SELECT FROM pg_roles WHERE rolname='powerbi_reader'
  AND shobj_description(oid,'pg_authid')='Leitor Ouro do projeto credito'
  AND NOT (rolsuper OR rolcreatedb OR rolcreaterole OR rolreplication OR rolbypassrls)) THEN
  RAISE EXCEPTION 'Verifique o papel preexistente powerbi_reader';
 END IF;
END $setup$;
CREATE OR REPLACE PROCEDURE entrada.publicar(destino text,execucao uuid,linhas bigint)
LANGUAGE plpgsql AS $p$
BEGIN
 PERFORM pg_advisory_xact_lock(71042026);
 IF destino IS NULL OR destino NOT IN ('cooperados','contratos') OR execucao IS NULL OR coalesce(linhas,0)<1
 THEN RAISE EXCEPTION 'Publicação inválida'; END IF;
 IF EXISTS(SELECT FROM entrada.historico_credito h WHERE h.execucao=$2)
 THEN RAISE EXCEPTION 'Execução já publicada'; END IF;
 CALL entrada.publicar_base_credito(destino,execucao,linhas);
 CALL entrada.validar_credito();
 INSERT INTO entrada.historico_credito(execucao,destino,linhas) VALUES ($2,$1,$3);
END $p$;
CALL entrada.validar_credito();
GRANT USAGE ON SCHEMA ouro TO powerbi_reader;
GRANT SELECT ON ouro.dim_cooperado,ouro.fato_credito,ouro.dim_calendario,
 ouro.vw_indicadores_carteira,ouro.vw_cargas TO powerbi_reader;
COMMIT;
