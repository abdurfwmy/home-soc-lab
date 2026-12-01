#Requires -RunAsAdministrator
<#
  Turns on the Windows logging a SOC analyst needs. Run on DC01 and WS01.
  - Advanced audit policy (logons, Kerberos, account and group changes, process creation, scheduled tasks)
  - Command line in process creation events (4688)
  - PowerShell script block logging (event 4104)
#>
$ErrorActionPreference = 'Stop'

$subcategories = @(
  'Logon', 'Logoff', 'Special Logon', 'Credential Validation',
  'Kerberos Authentication Service', 'Kerberos Service Ticket Operations',
  'User Account Management', 'Security Group Management',
  'Process Creation', 'Other Object Access Events'
)
foreach ($s in $subcategories) {
  auditpol /set /subcategory:"$s" /success:enable /failure:enable | Out-Null
  Write-Host "Audit enabled: $s"
}

$audit = 'HKLM:\Software\Microsoft\Windows\CurrentVersion\Policies\System\Audit'
New-Item -Path $audit -Force | Out-Null
Set-ItemProperty -Path $audit -Name ProcessCreationIncludeCmdLine_Enabled -Value 1 -Type DWord

$sbl = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\PowerShell\ScriptBlockLogging'
New-Item -Path $sbl -Force | Out-Null
Set-ItemProperty -Path $sbl -Name EnableScriptBlockLogging -Value 1 -Type DWord

# Bigger Security log so a busy lab does not overwrite evidence.
wevtutil sl Security /ms:268435456

Write-Host "`nLogging enabled. Check with: auditpol /get /category:*" -ForegroundColor Green
