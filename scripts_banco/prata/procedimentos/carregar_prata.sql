-- Procedimento chamado pelo pipeline (atividade Carregar_Prata) depois da cópia para o staging.
-- Recarrega a camada prata inteira a partir de staging.cooperados.
-- Pode rodar quantas vezes precisar: cria as tabelas se não existirem, esvazia e carrega de novo.
-- Rodar este arquivo uma vez no PostgreSQL para criar o procedimento.

CREATE SCHEMA IF NOT EXISTS prata;

CREATE OR REPLACE PROCEDURE prata.carregar_prata()
LANGUAGE plpgsql
AS $$
BEGIN
    -- 1. Estrutura (DDL)
    CREATE TABLE IF NOT EXISTS prata.dim_localidade (
        id_cidade SERIAL PRIMARY KEY,
        cidade VARCHAR(100) NOT NULL
    );

    CREATE TABLE IF NOT EXISTS prata.dim_cooperados (
        id_cliente INT PRIMARY KEY,
        estado_civil VARCHAR(50),
        data_filiacao DATE,
        id_cidade INT
    );

    CREATE TABLE IF NOT EXISTS prata.fato_credito (
        id_cliente INT,
        id_cidade INT,
        renda_mensal NUMERIC(15,2),
        score_credito INT
    );

    -- 2. Esvazia a prata para recarregar sem duplicar
    TRUNCATE TABLE prata.fato_credito, prata.dim_cooperados, prata.dim_localidade RESTART IDENTITY;

    -- 3. Dimensão de localidade
    INSERT INTO prata.dim_localidade (cidade)
    SELECT DISTINCT UPPER(TRIM(cidade::TEXT))
    FROM staging.cooperados
    WHERE NULLIF(TRIM(cidade::TEXT), '') IS NOT NULL;

    -- 4. Dimensão de cooperados (um registro por cliente)
    INSERT INTO prata.dim_cooperados (id_cliente, estado_civil, data_filiacao, id_cidade)
    SELECT DISTINCT ON (c.id_cliente::INT)
        c.id_cliente::INT,
        UPPER(TRIM(c.estado_civil::TEXT)),
        NULLIF(TRIM(c.data_filiacao::TEXT), '')::DATE,
        l.id_cidade
    FROM staging.cooperados c
    INNER JOIN prata.dim_localidade l
        ON UPPER(TRIM(c.cidade::TEXT)) = l.cidade
    ORDER BY c.id_cliente::INT, c.data_filiacao::TEXT DESC;

    -- 5. Fato de crédito
    INSERT INTO prata.fato_credito (id_cliente, id_cidade, renda_mensal, score_credito)
    SELECT
        c.id_cliente::INT,
        l.id_cidade,
        COALESCE(NULLIF(TRIM(c.renda_mensal::TEXT), '')::NUMERIC(15,2), 0.00),
        COALESCE(NULLIF(TRIM(c.score_credito::TEXT), '')::INT, 0)
    FROM staging.cooperados c
    LEFT JOIN prata.dim_localidade l
        ON UPPER(TRIM(c.cidade::TEXT)) = l.cidade;
END;
$$;
