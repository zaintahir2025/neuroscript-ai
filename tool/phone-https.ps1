using namespace System.Security.Cryptography
using namespace System.Security.Cryptography.X509Certificates
param([string]$Address='192.168.1.21',[switch]$BuildApk)
$ErrorActionPreference='Stop'
$root = Split-Path $PSScriptRoot
Set-Location $root
$ip=[ipaddress]::Parse($Address)
if (!$Address.StartsWith('192.168.') -or !(Get-NetIPAddress -IPAddress $Address -ErrorAction SilentlyContinue)) {throw 'Use the PC private Wi-Fi address.'}
$dir="$env:LOCALAPPDATA\NeuroScript\phone-$Address"
[void](New-Item $dir -ItemType Directory -Force)
if (!(Test-Path "$dir/server.pfx")) {
    $now=[DateTimeOffset]::UtcNow.AddMinutes(-10)
    $caKey=[RSA]::Create(2048)
    $caReq=[CertificateRequest]::new('CN=NeuroScript Phone Test CA',$caKey,[HashAlgorithmName]::SHA256,[RSASignaturePadding]::Pkcs1)
    $caReq.CertificateExtensions.Add([X509BasicConstraintsExtension]::new($true,$true,0,$true))
    $caReq.CertificateExtensions.Add([X509KeyUsageExtension]::new([X509KeyUsageFlags]::KeyCertSign,$true))
    $ca=$caReq.CreateSelfSigned($now,$now.AddDays(91))
    $key=[RSA]::Create(2048)
    $req=[CertificateRequest]::new("CN=$Address",$key,[HashAlgorithmName]::SHA256,[RSASignaturePadding]::Pkcs1)
    $san=[SubjectAlternativeNameBuilder]::new()
    $san.AddIpAddress($ip)
    $req.CertificateExtensions.Add($san.Build())
    $req.CertificateExtensions.Add([X509BasicConstraintsExtension]::new($false,$false,0,$true))
    $leaf=$req.Create($ca,$now,$now.AddDays(90),[RandomNumberGenerator]::GetBytes(16))
    $cert=[RSACertificateExtensions]::CopyWithPrivateKey($leaf,$key)
    $password=[Convert]::ToHexString([RandomNumberGenerator]::GetBytes(32))
    ConvertTo-SecureString $password -AsPlainText -Force | ConvertFrom-SecureString | Set-Content "$dir/password"
    [IO.File]::WriteAllBytes("$dir/server.pfx",$cert.Export([X509ContentType]::Pfx,$password))
    $ca.ExportCertificatePem() | Set-Content "$dir/ca.pem" -Encoding ascii
    $caKey.Dispose()
    $key.Dispose()
}
$settings=@{}
foreach($line in Get-Content server/.env){
    if($line -match '^(GEMINI_API_KEY|GEMINI_MODEL|NEUROSCRIPT_PROXY_API_KEY)=(.+)$'){$settings[$Matches[1]]=$Matches[2].Trim()}
}
if(!$settings.NEUROSCRIPT_PROXY_API_KEY -or !$settings.GEMINI_API_KEY -or $settings.NEUROSCRIPT_PROXY_API_KEY -eq $settings.GEMINI_API_KEY){throw 'Separate keys required.'}
$url="https://${Address}:51795"
if($BuildApk){
    $ca64=[Convert]::ToBase64String([IO.File]::ReadAllBytes("$dir/ca.pem"))
    $defines=@{PROXY_CA_PEM_BASE64=$ca64;PROXY_URL=$url;API_KEY=$settings.NEUROSCRIPT_PROXY_API_KEY}
    $defines | ConvertTo-Json | Set-Content "$dir/phone.json"
    try {
        flutter --no-version-check build apk --release --build-name=0.4.2-gemini "--dart-define-from-file=$dir/phone.json"
        if($LASTEXITCODE){throw 'Build failed'}
        Copy-Item build/app/outputs/flutter-apk/app-release.apk apk/NeuroScript-Gemini-WiFi.apk
    } finally {Remove-Item -LiteralPath "$dir/phone.json"}
    return
}
$settings.LESSON_PROVIDER='gemini'
$settings.ASPNETCORE_ENVIRONMENT='Production'
$settings.Kestrel__Certificates__Default__Path="$dir/server.pfx"
$settings.Kestrel__Certificates__Default__Password=Get-Content "$dir/password" | ConvertTo-SecureString | ConvertFrom-SecureString -AsPlainText
$server=Start-Process -FilePath "$root/build/phone-proxy/NeuroScriptProxy.exe" -WorkingDirectory "$root/build/phone-proxy" -Environment $settings -ArgumentList "--urls $url" -WindowStyle Hidden -PassThru -RedirectStandardOutput "$root/build/phone-server.log" -RedirectStandardError "$root/build/phone-server.err"
"Phone proxy PID $($server.Id) at $url"
