# Crédito • PostgreSQL e Power BI Desktop

## Instalação
O banco postgres deve conter a instalação anterior com staging.cooperados, staging.contratos, as dimensões de prata, entrada.destinos com os dois destinos, entrada.preparar e entrada.publicar. O script mantém a publicação anterior sob o nome entrada.publicar_base_credito e chama essa rotina na mesma transação. Use um backup atualizado antes da implantação. Execute ouro.sql por inteiro uma vez no SQLTools, como proprietário das tabelas, depois verificar.sql. Se a instalação falhar, execute ROLLBACK e corrija a inconsistência indicada. Não rode os scripts de teste no banco real.

O papel powerbi_reader nasce sem login. Para definir uma senha sem a registrar em arquivo, abra psql como administrador, na VM ou por canal seguro, no banco postgres, e execute `\i ativar_leitor.psql` na pasta do pacote. O psql solicita a senha duas vezes. Verifique o login com uma conexão separada. Acesso de leitura restrito às cinco visões do projeto. Os privilégios globais concedidos a PUBLIC continuam aplicáveis. Não use a conta postgres no Power BI.

## Arquivos e qualidade
Na pasta de origem basecop, publique somente arquivos completos, com o cabeçalho exato e UTF-8 separado por ponto e vírgula. A carga substitui o conjunto anterior do mesmo destino. O modelo contratos_modelo.csv contém só o cabeçalho. Não o envie vazio. Carregue cooperados antes de contratos. Use ponto decimal e datas AAAA-MM-DD. A transformação de contratos também aceita DD/MM/AAAA. Os nomes de arquivo aceitos são cooperados.csv, base_cooperativa_credito(cooperados).csv e contratos.csv. O evento exige extensão .csv em minúsculas.

O lote de contratos exige ID único, cooperado presente, valor positivo, data válida e status preenchido. A carga de cooperados exige IDs únicos, cidade, renda não negativa e score entre 0 e 1000 quando informados. Contratos existentes impedem remover cooperados referenciados. A transação rejeitada mantém a publicação anterior. As visões refletem o último estado confirmado, sem guardar históricos de saldo.

## Importação futura
1. Com a VM ligada, use o conector PostgreSQL nativo do Desktop, banco postgres e o endereço validado da VM por rede privada ou túnel protegido. Substitua SEU_SERVIDOR pelo endereço seguro da VM. Para TLS utilize o nome compatível com o certificado do servidor. Não exponha 5432 à internet nem desative a verificação do certificado.
2. Modo Importação, autenticação Banco de dados, usuário powerbi_reader. No navegador escolha as visões ouro. Como alternativa crie uma consulta em branco chamada Fonte, cole powerbi/Fonte.pq no Editor Avançado e desabilite sua carga. Ajuste o servidor conforme a rota segura. Crie cada outra consulta com o nome do arquivo .pq sem a extensão e cole seu conteúdo.
3. Relacione dim_cooperado[id_cliente] e dim_calendario[data] pelo lado 1 a fato_credito[id_cliente] e fato_credito[data_contrato] pelo lado muitos. Use direção única e marque dim_calendario como tabela de datas. Atualize manualmente no Desktop.
4. Uma linha em fato_credito representa um contrato. Renda e score pertencem a dim_cooperado. O calendário cobre anos completos dos contratos ou o ano atual sem contratos. vw_indicadores_carteira resume valores contratados por status. Não some contagens distintas entre status. O valor contratado não representa saldo devedor e os dados não permitem apurar dias de atraso sem vencimentos e pagamentos. Não há classificação automática de inadimplência.

## Operação
vw_cargas informa a última publicação por destino após a instalação. entrada.historico_credito conserva todas as confirmações a partir da migração. Para falhas e arquivos ignorados use Monitor do ADF ou acompanhar.ps1 no Azure Cloud Shell na assinatura do projeto. Confira Publicar_Lote e a execução em vw_cargas. Uma execução Succeeded só com Verificar_Arquivo indica arquivo ignorado. Após falha, preserve o lote para diagnóstico, corrija a origem e envie o arquivo completo com nova execução. Nunca invoque a rotina base diretamente. A VM e o runtime precisam estar disponíveis. Eventos recebidos com a VM desligada podem precisar de reprocessamento.

## Testes
Em um PostgreSQL descartável vazio use psql -X -f testar.sql a partir desta pasta, com o arquivo adjacente ../scripts_banco/prata/procedimentos/carregar_prata.sql. A base de teste instala o modelo mínimo. Os casos incluem dois contratos para um cooperado, ano bissexto, oito rejeições, permissões e reinstalação. Os arquivos base_teste.sql, casos.sql e testar.sql são exclusivos para ambiente descartável.
