#Requires -RunAsAdministrator
<#
  Installs Sysinternals Sysmon with the SwiftOnSecurity community config.
  Run on DC01 and WS01. Re-running updates the config.
#>
param(
  [string]$ConfigUrl = 'https://raw.githubusercontent.com/SwiftOnSecurity/sysmon-config/master/sysmonconfig-export.xml'
)
$ErrorActionPreference = 'Stop'
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

$dir = 'C:\Tools\Sysmon'
New-Item -ItemType Directory -Force -Path $dir | Out-Null

Write-Host 'Downloading Sysmon...'
Invoke-WebRequest -Uri 'https://download.sysinternals.com/files/Sysmon.zip' -OutFile "$dir\Sysmon.zip" -UseBasicParsing
Expand-Archive -Path "$dir\Sysmon.zip" -DestinationPath $dir -Force

Write-Host 'Downloading config...'
Invoke-WebRequest -Uri $ConfigUrl -OutFile "$dir\sysmonconfig.xml" -UseBasicParsing

if (Get-Service -Name Sysmon64 -ErrorAction SilentlyContinue) {
  & "$dir\Sysmon64.exe" -c "$dir\sysmonconfig.xml"
  Write-Host 'Sysmon config updated.' -ForegroundColor Green
} else {
  & "$dir\Sysmon64.exe" -accepteula -i "$dir\sysmonconfig.xml"
  Write-Host 'Sysmon installed.' -ForegroundColor Green
}
Get-Service Sysmon64
