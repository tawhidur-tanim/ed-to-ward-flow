# Signs in with your Windows login.
param([string]$Server = 'localhost')
$ErrorActionPreference = 'Stop'
$data = Join-Path $PSScriptRoot 'data'
if (-not (Test-Path "$data/answers/truth/spells.csv")) { throw 'There is no data yet. Run get-data.ps1 first.' }

$env:DataFolder = $data   # the SQL files read this as $(DataFolder)

foreach ($folder in 'sql', 'tests') {
    foreach ($script in Get-ChildItem (Join-Path $PSScriptRoot $folder) -Filter *.sql | Sort-Object Name) {
        Write-Host "== $folder/$($script.Name)"
        sqlcmd -S $Server -E -C -I -b -W -i $script.FullName
        if ($LASTEXITCODE -ne 0) { throw "$($script.Name) failed." }
    }
}
