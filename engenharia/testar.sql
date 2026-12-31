-- Apenas em banco de teste descartável, vazio.
\set ON_ERROR_STOP on
\ir base_teste.sql
\ir ../scripts_banco/prata/procedimentos/carregar_prata.sql
CALL prata.carregar_prata();
\ir ouro.sql
\ir ouro.sql
\ir casos.sql
