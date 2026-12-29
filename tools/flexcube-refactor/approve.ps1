param([Parameter(Mandatory = $true)][string]$Step)
$script = (Join-Path $PSScriptRoot "refactor.sh").Replace("\", "/")
& "$env:ProgramFiles\Git\bin\bash.exe" $script approve $Step.PadLeft(2, "0")
exit $LASTEXITCODE
