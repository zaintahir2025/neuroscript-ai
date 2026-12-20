# Use a child process so the Gemini credential never enters the calling shell.
param([switch]$TestLive)
$ErrorActionPreference = 'Stop'
$process = [System.Diagnostics.ProcessStartInfo]::new('dotnet')
$process.UseShellExecute = $false
$process.WorkingDirectory = $PSScriptRoot
$process.Environment['LESSON_PROVIDER'] = 'gemini'
foreach ($line in Get-Content -LiteralPath "$PSScriptRoot/.env") {
    if ($line -match '^(GEMINI_API_KEY|GEMINI_MODEL|NEUROSCRIPT_PROXY_API_KEY)=(.+)$') {
        $process.Environment[$Matches[1]] = $Matches[2].Trim()
    }
}
if ($TestLive) {
    $process.Environment['TEST_LIVE_GEMINI'] = '1'
    $process.Arguments = 'test NeuroScriptProxy/NeuroScriptProxy.sln --no-restore --logger "console;verbosity=detailed" --filter FullyQualifiedName~LiveSyntheticLesson'
} else {
    $process.Arguments = 'run --project NeuroScriptProxy --no-launch-profile --urls https://localhost:7076'
    $process.Environment['ASPNETCORE_ENVIRONMENT'] = 'Development'
}
$child = [System.Diagnostics.Process]::Start($process)
$child.WaitForExit()
if ($child.ExitCode -ne 0) { throw 'Proxy command failed.' }
