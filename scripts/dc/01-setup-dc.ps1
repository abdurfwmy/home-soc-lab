#Requires -RunAsAdministrator
<#
  Turns a fresh Windows Server 2022 VM into the lab domain controller DC01 (soclab.local).
  Run it TWICE:
    1st run: sets static IP 10.10.10.20 and renames the server to DC01, then restarts.
    2nd run: installs Active Directory and creates the soclab.local domain, then restarts.
#>
param(
  [string]$IP = '10.10.10.20',
  [string]$Gateway = '10.10.10.2',
  [string]$DomainName = 'soclab.local',
  [string]$NetBIOS = 'SOCLAB'
)
$ErrorActionPreference = 'Stop'
$nic = Get-NetAdapter | Where-Object Status -eq 'Up' | Select-Object -First 1

if ($env:COMPUTERNAME -ne 'DC01') {
  Write-Host "Stage 1: static IP $IP and rename to DC01"
  Set-NetIPInterface -InterfaceIndex $nic.ifIndex -Dhcp Disabled
  Get-NetIPAddress -InterfaceIndex $nic.ifIndex -AddressFamily IPv4 -ErrorAction SilentlyContinue | Remove-NetIPAddress -Confirm:$false
  Get-NetRoute -InterfaceIndex $nic.ifIndex -DestinationPrefix '0.0.0.0/0' -ErrorAction SilentlyContinue | Remove-NetRoute -Confirm:$false
  New-NetIPAddress -InterfaceIndex $nic.ifIndex -IPAddress $IP -PrefixLength 24 -DefaultGateway $Gateway | Out-Null
  Set-DnsClientServerAddress -InterfaceIndex $nic.ifIndex -ServerAddresses $Gateway
  Write-Host 'Restarting. Log back in and run this script again.' -ForegroundColor Yellow
  Rename-Computer -NewName 'DC01' -Restart
  return
}

if ((Get-WmiObject Win32_ComputerSystem).PartOfDomain) {
  Write-Host 'DC01 is already a domain controller. Next: run 02-populate-ad.ps1' -ForegroundColor Green
  return
}

Write-Host "Stage 2: installing Active Directory and creating $DomainName"
$dsrm = Read-Host -AsSecureString 'Choose a Directory Services Restore Mode (DSRM) password'
Install-WindowsFeature -Name AD-Domain-Services -IncludeManagementTools | Out-Null
Install-ADDSForest -DomainName $DomainName -DomainNetbiosName $NetBIOS -InstallDns `
  -SafeModeAdministratorPassword $dsrm -Force
# The server restarts automatically. Log in as SOCLAB\Administrator and run 02-populate-ad.ps1
