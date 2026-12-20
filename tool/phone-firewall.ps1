#Requires -RunAsAdministrator
param([Parameter(Mandatory)][ipaddress]$PhoneAddress, [switch]$Remove)
$ErrorActionPreference = 'Stop'
if ($PhoneAddress.IPAddressToString -notmatch '^192\.168\.1\.\d+$') {
    throw 'Enter the Android phone Wi-Fi address on the 192.168.1.x network.'
}
$name = "NeuroScript-Phone-$PhoneAddress"
if ($Remove) {
    Remove-NetFirewallRule -Name $name
    return
}
$proxy = (Resolve-Path "$PSScriptRoot/../build/phone-proxy/NeuroScriptProxy.exe").Path
New-NetFirewallRule -Name $name -DisplayName $name -Program $proxy -Direction Inbound -Action Allow -Protocol TCP -LocalAddress 192.168.1.21 -LocalPort 51795 -RemoteAddress $PhoneAddress -InterfaceType Wireless
