# Azure Cloud Shell (PowerShell). Apenas leitura. Use a assinatura do projeto.
param([ValidateRange(1,720)][int]$Horas = 24)
$ErrorActionPreference = 'Stop'
$df = @{ ResourceGroupName = 'Projeto-01'; DataFactoryName = 'PortifolioADF-01' }
$fim = (Get-Date).ToUniversalTime()
$inicio = $fim.AddHours(-$Horas)
Get-AzDataFactoryV2Trigger @df -Name TRG_Blob_Chegada_Arquivo | Select-Object Name,RuntimeState
$runs = Get-AzDataFactoryV2PipelineRun @df -LastUpdatedAfter $inicio -LastUpdatedBefore $fim |
    Where-Object PipelineName -eq 'PL_Ingestao_Automatizada'
foreach ($r in $runs) {
    $acts = @(Get-AzDataFactoryV2ActivityRun @df -PipelineRunId $r.RunId -RunStartedAfter $r.RunStart.AddMinutes(-1) -RunStartedBefore $fim)
    $situacao = $r.Status
    if ($r.Status -eq 'Succeeded') {
        if ($acts | Where-Object { $_.ActivityName -eq 'Publicar_Lote' -and $_.Status -eq 'Succeeded' }) { $situacao = 'Publicado' }
        elseif ($acts.Count -eq 1 -and $acts[0].ActivityName -eq 'Verificar_Arquivo') { $situacao = 'Ignorado pelo filtro' }
        else { $situacao = 'Conferir atividades' }
    }
    [pscustomobject]@{Execucao=$r.RunId; InicioUTC=$r.RunStart; Estado=$situacao; Falhas=($acts | Where-Object Status -eq 'Failed' | Select-Object -ExpandProperty ActivityName) -join ', '} | Format-List
}
