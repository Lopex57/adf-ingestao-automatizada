let
    Servidor = "SEU_SERVIDOR:5432",
    Banco = "postgres",
    Conexao = PostgreSQL.Database(Servidor, Banco, [CreateNavigationProperties=false, CommandTimeout=#duration(0,0,5,0)]),
    Ouro = Table.SelectRows(Conexao, each [Schema] = "ouro")
in
    Ouro
