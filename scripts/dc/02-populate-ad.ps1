#Requires -RunAsAdministrator
<#
  Fills soclab.local with realistic users and two DELIBERATE weaknesses to attack:
    - n.silva uses a weak seasonal password (target of the password spray)
    - svc_sql is a service account with an SPN, a weak password and RC4 allowed (target of Kerberoasting)
  Run on DC01 as SOCLAB\Administrator after 01-setup-dc.ps1 has finished.
  LAB ONLY. Never configure a real domain like this.
#>
$ErrorActionPreference = 'Stop'
Import-Module ActiveDirectory

# Let DC01 resolve internet names through the VMware NAT gateway.
try { Add-DnsServerForwarder -IPAddress 10.10.10.2 -ErrorAction Stop } catch { Write-Host 'DNS forwarder already set' }

$domainDN = (Get-ADDomain).DistinguishedName
$ou = "OU=Lab Users,$domainDN"
if (-not (Get-ADOrganizationalUnit -Filter "Name -eq 'Lab Users'" -ErrorAction SilentlyContinue)) {
  New-ADOrganizationalUnit -Name 'Lab Users' -Path $domainDN
}

function New-LabUser($sam, $first, $last, $title, $password) {
  if (Get-ADUser -Filter "SamAccountName -eq '$sam'" -ErrorAction SilentlyContinue) { Write-Host "Exists: $sam"; return }
  New-ADUser -SamAccountName $sam -UserPrincipalName "$sam@soclab.local" -Name "$first $last" `
    -GivenName $first -Surname $last -Title $title -Path $ou -Enabled $true `
    -AccountPassword (ConvertTo-SecureString $password -AsPlainText -Force) -PasswordNeverExpires $true
  Write-Host "Created: $sam ($title)"
}

# Normal staff with strong random passwords
$rand = { -join ((48..57) + (65..90) + (97..122) | Get-Random -Count 14 | ForEach-Object { [char]$_ }) + '!9a' }
New-LabUser 'j.perera'     'Janith'  'Perera'     'Finance Officer'   (& $rand)
New-LabUser 's.fernando'   'Sachini' 'Fernando'   'HR Executive'      (& $rand)
New-LabUser 'a.kumar'      'Arun'    'Kumar'      'Sales Executive'   (& $rand)
New-LabUser 'm.jayasinghe' 'Malith'  'Jayasinghe' 'IT Support'        (& $rand)

# Weakness 1: weak seasonal password
New-LabUser 'n.silva' 'Nadeesha' 'Silva' 'Marketing Assistant' 'Spring2026!'

# Weakness 2: Kerberoastable service account
New-LabUser 'svc_sql' 'SQL' 'Service' 'Service Account' 'SqlServer2026!'
Set-ADUser -Identity 'svc_sql' -ServicePrincipalNames @{ Add = 'MSSQLSvc/ws01.soclab.local:1433' }
Set-ADUser -Identity 'svc_sql' -Replace @{ 'msDS-SupportedEncryptionTypes' = 4 }   # RC4 only (legacy app setting)

Write-Host "`nDone. Users are in OU 'Lab Users'." -ForegroundColor Green
Write-Host 'Next on DC01: enable-logging.ps1, install-sysmon.ps1, install-wazuh-agent.ps1'
