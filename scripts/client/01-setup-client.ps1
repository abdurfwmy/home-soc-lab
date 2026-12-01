#Requires -RunAsAdministrator
<#
  Prepares the Windows 11 VM as workstation WS01 and joins it to soclab.local.
  Run it THREE times (it knows which stage it is on):
    1st run: static IP 10.10.10.30, DNS pointing to DC01, rename to WS01, restart.
    2nd run: joins soclab.local (asks for SOCLAB\Administrator password), restart.
    3rd run: opens SMB in the firewall so the lab attacks can reach WS01.
  DC01 must be finished first.
#>
param(
  [string]$IP = '10.10.10.30',
  [string]$Gateway = '10.10.10.2',
  [string]$DnsServer = '10.10.10.20',
  [string]$DomainName = 'soclab.local'
)
$ErrorActionPreference = 'Stop'
$nic = Get-NetAdapter | Where-Object Status -eq 'Up' | Select-Object -First 1

if ($env:COMPUTERNAME -ne 'WS01') {
  Write-Host "Stage 1: static IP $IP and rename to WS01"
  Set-NetIPInterface -InterfaceIndex $nic.ifIndex -Dhcp Disabled
  Get-NetIPAddress -InterfaceIndex $nic.ifIndex -AddressFamily IPv4 -ErrorAction SilentlyContinue | Remove-NetIPAddress -Confirm:$false
  Get-NetRoute -InterfaceIndex $nic.ifIndex -DestinationPrefix '0.0.0.0/0' -ErrorAction SilentlyContinue | Remove-NetRoute -Confirm:$false
  New-NetIPAddress -InterfaceIndex $nic.ifIndex -IPAddress $IP -PrefixLength 24 -DefaultGateway $Gateway | Out-Null
  Set-DnsClientServerAddress -InterfaceIndex $nic.ifIndex -ServerAddresses $DnsServer
  Write-Host 'Restarting. Log back in and run this script again.' -ForegroundColor Yellow
  Rename-Computer -NewName 'WS01' -Restart
  return
}

if ((Get-WmiObject Win32_ComputerSystem).PartOfDomain) {
  # Already joined: open SMB in the firewall so the lab attacks can reach WS01.
  Enable-NetFirewallRule -DisplayGroup 'File and Printer Sharing'
  Write-Host 'WS01 is ready. Next: enable-logging.ps1, install-sysmon.ps1, install-wazuh-agent.ps1' -ForegroundColor Green
  return
}

Write-Host "Stage 2: joining $DomainName"
if (-not (Resolve-DnsName $DomainName -ErrorAction SilentlyContinue)) {
  throw "Cannot resolve $DomainName. Check DC01 is running and this VM's DNS is $DnsServer."
}
$cred = Get-Credential -Message 'Enter SOCLAB\Administrator and its password' -UserName 'SOCLAB\Administrator'
Add-Computer -DomainName $DomainName -Credential $cred -Restart
# After the restart, log in as SOCLAB\Administrator and run this script a THIRD time.
