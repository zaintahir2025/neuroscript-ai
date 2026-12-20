$ErrorActionPreference = 'Stop'
$url = [uri]$env:PROXY_URL
if ($url.Scheme -ne 'https' -or !$url.Host.EndsWith('.azurewebsites.net') -or
    $url.UserInfo -or !$url.IsDefaultPort -or !$env:NEUROSCRIPT_PROXY_API_KEY) {
    throw 'Set the Azure App Service HTTPS origin and proxy credential.'
}
$origin = $url.GetLeftPart([UriPartial]::Authority)
$health = Invoke-RestMethod "$origin/health" -MaximumRedirection 0 -TimeoutSec 90
if ($health.status -ne 'Healthy' -or $health.provider -ne 'Gemini') {
    throw 'Gemini provider unavailable.'
}
$body = @{
    noteHash = 'synthetic-smoke'
    lines = @('Plants use light for photosynthesis.', 'Chlorophyll absorbs light.')
    profile = 'ADHD'
    clientVersion = 'deployment-test'
} | ConvertTo-Json
$lesson = Invoke-RestMethod "$origin/api/v1/lessons/generate" -Method Post -Body $body -ContentType 'application/json' -MaximumRedirection 0 -TimeoutSec 60 -Headers @{
    'X-Api-Key' = $env:NEUROSCRIPT_PROXY_API_KEY
    'X-Install-Id' = 'deployment-test'
}
if ($lesson.meta.source -ne 'cloud' -or !$lesson.flashcards.Count -or !$lesson.conceptMap.nodes.Count) {
    throw 'Incomplete cloud lesson.'
}
Write-Output 'Gemini lesson smoke test passed.'
