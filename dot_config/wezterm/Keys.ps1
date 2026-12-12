. (Join-Path $PSScriptRoot 'Shell.ps1') -Quiet
# The guide itself is keys.txt, shared with Linux (where WezTerm shows it in less).
Write-Host ([IO.File]::ReadAllText((Join-Path $PSScriptRoot 'keys.txt')))
