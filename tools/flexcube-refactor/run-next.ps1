$script = (Join-Path $PSScriptRoot "refactor.sh").Replace("\", "/")
& "$env:ProgramFiles\Git\bin\bash.exe" $script run
exit $LASTEXITCODE
