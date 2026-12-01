#Requires -RunAsAdministrator
<#
  Installs the Wazuh agent and enrols it with the lab's Wazuh server.
  -Version must match your Wazuh server (Dashboard > menu > About), for example 4.14.11
  Example: .\install-wazuh-agent.ps1 -Version 4.14.11
#>
param(
  [Parameter(Mandatory = $true)][string]$Version,
  [string]$Manager = '10.10.10.10'
)
$ErrorActionPreference = 'Stop'
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

$msi = Join-Path $env:TEMP "wazuh-agent-$Version-1.msi"
Write-Host "Downloading Wazuh agent $Version..."
Invoke-WebRequest -Uri "https://packages.wazuh.com/4.x/windows/wazuh-agent-$Version-1.msi" -OutFile $msi -UseBasicParsing

$msiArgs = "/i `"$msi`" /q WAZUH_MANAGER=`"$Manager`" WAZUH_AGENT_NAME=`"$env:COMPUTERNAME`""
Start-Process -FilePath msiexec.exe -ArgumentList $msiArgs -Wait
Start-Service -Name WazuhSvc
Get-Service -Name WazuhSvc
Write-Host "Agent installed. In the dashboard, open Agents: $env:COMPUTERNAME should show as Active within a minute." -ForegroundColor Green
