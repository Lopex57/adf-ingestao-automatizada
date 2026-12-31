CREATE SCHEMA staging;
CREATE SCHEMA prata;
CREATE SCHEMA entrada;
CREATE TABLE staging.cooperados(id_cliente integer,cidade text,estado_civil text,renda_mensal numeric,score_credito integer,data_filiacao text);
CREATE TABLE staging.contratos(id_contrato integer,id_cliente integer,valor_emprestimo numeric,data_contrato text,status text);
CREATE TABLE prata.fato_credito(id_cliente int,id_cidade int,renda_mensal numeric(15,2),score_credito int);
CREATE TABLE IF NOT EXISTS entrada.destinos (
    tabela text PRIMARY KEY CHECK (tabela ~ '^[a-z][a-z0-9_]{0,62}$')
);
INSERT INTO entrada.destinos VALUES ('cooperados') ON CONFLICT DO NOTHING;

CREATE OR REPLACE PROCEDURE entrada.preparar(destino text, arquivo text, execucao uuid)
LANGUAGE plpgsql AS $$
BEGIN
    IF lower(arquivo) IS DISTINCT FROM destino || '.csv'
       OR NOT EXISTS (SELECT FROM entrada.destinos WHERE tabela = destino) THEN
        RAISE EXCEPTION 'Arquivo ou destino não autorizado';
    END IF;
    EXECUTE format('CREATE TABLE IF NOT EXISTS entrada.%I (LIKE staging.%I)',
                   'lote_' || execucao, destino);
END;
$$;


INSERT INTO entrada.destinos VALUES ('contratos');
CREATE PROCEDURE entrada.publicar(destino text, execucao uuid, linhas bigint)
LANGUAGE plpgsql AS $$
DECLARE
    lote text := 'lote_' || execucao;
    total bigint;
BEGIN
    IF NOT EXISTS (SELECT FROM entrada.destinos WHERE tabela = destino) THEN
        RAISE EXCEPTION 'Destino não autorizado';
    END IF;
    EXECUTE format('LOCK TABLE entrada.%I IN ACCESS EXCLUSIVE MODE', lote);
    EXECUTE format('SELECT count(*) FROM entrada.%I', lote) INTO total;
    IF total = 0 OR total IS DISTINCT FROM linhas THEN
        RAISE EXCEPTION 'Quantidade de linhas inválida';
    END IF;
    EXECUTE format('TRUNCATE TABLE staging.%I', destino);
    EXECUTE format('INSERT INTO staging.%I SELECT * FROM entrada.%I', destino, lote);
    IF destino = 'cooperados' THEN
        CALL prata.carregar_prata();
    END IF;
    EXECUTE format('DROP TABLE entrada.%I', lote);
END;
$$;
