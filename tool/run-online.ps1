param([Parameter(Mandatory)][uri]$ProxyUrl)
$ErrorActionPreference = 'Stop'
if ($ProxyUrl.Scheme -ne 'https' -or $ProxyUrl.AbsolutePath -ne '/' -or
    $ProxyUrl.UserInfo -or $ProxyUrl.Query -or $ProxyUrl.Fragment) {
    throw 'Use the trusted HTTPS origin of your NeuroScript proxy.'
}
$line = Get-Content "$PSScriptRoot/../server/.env" | Where-Object { $_ -cmatch '^NEUROSCRIPT_PROXY_API_KEY=.+' }
if (@($line).Count -ne 1) { throw 'Set a separate proxy client key in server/.env.' }
$key = ($line -split '=',2)[1].Trim()
if (Get-Content "$PSScriptRoot/../server/.env" | Where-Object { $_.Trim() -eq "GEMINI_API_KEY=$key" }) {
    throw 'The proxy key must differ from the Gemini key.'
}
flutter run "--dart-define=PROXY_URL=$($ProxyUrl.GetLeftPart([UriPartial]::Authority))" "--dart-define=API_KEY=$key"
