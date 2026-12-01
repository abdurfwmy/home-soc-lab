# Build guide

Host: Windows laptop, 16 GB RAM, VMware Workstation. Total RAM while everything runs: about 12 GB.

## 0. Downloads (free)

| What | Where | Notes |
|---|---|---|
| Windows Server 2022 (180-day evaluation) | https://www.microsoft.com/en-us/evalcenter/download-windows-server-2022 | ISO, English (United States), about 4.7 GB |
| Windows 11 Enterprise LTSC 2024 (90-day evaluation) | https://www.microsoft.com/en-us/evalcenter/download-windows-11-enterprise | Choose **ISO – Enterprise LTSC download**, English (United States) |
| Ubuntu Server 24.04 LTS | https://ubuntu.com/download/server | For the Wazuh server |
| Kali Linux | already installed | |

Delete the ISOs after installing to free disk space.

## 1. Lab network (once)

VMware Workstation > **Edit > Virtual Network Editor > Change Settings** > select **VMnet8 (NAT)**:
- Subnet IP `10.10.10.0`, mask `255.255.255.0` > Apply.
- NAT Settings shows the gateway as `10.10.10.2`.

Put **every** lab VM, including Kali, on **NAT (VMnet8)**.

| VM | Hostname | IP | RAM | CPU | Disk |
|---|---|---|---|---|---|
| Wazuh SIEM (Ubuntu 24.04) | wazuh | 10.10.10.10 | 5 GB | 2 | 50 GB |
| Domain controller (Server 2022) | DC01 | 10.10.10.20 | 2 GB | 2 | 40 GB |
| Workstation (Windows 11 LTSC) | WS01 | 10.10.10.30 | 3 GB | 2 | 64 GB |
| Attacker (Kali) | kali | DHCP (10.10.10.128+) | 2 GB | 2 | existing |

Leave "Allocate all disk space now" **unticked** (thin disks).

## 2. Wazuh server

1. New VM from the Ubuntu Server ISO. Accept defaults, tick **Install OpenSSH server**, create a user.
2. Log in and run:
   ```bash
   sudo apt update && sudo apt install -y git
   git clone https://github.com/abdurfwmy/home-soc-lab.git
   cd home-soc-lab
   sudo bash scripts/wazuh/install-wazuh.sh
   ```
3. At the end it prints the dashboard address and the admin password. Save the password.
4. On your laptop's browser, open https://10.10.10.10 and log in. Note the version under the menu > **About** (for example 4.14.11).

## 3. Domain controller DC01

1. New VM from the Server 2022 ISO. Choose **Windows Server 2022 Standard Evaluation (Desktop Experience)**. Set the Administrator password.
2. Open **PowerShell as Administrator** and get the scripts:
   ```powershell
   Set-ExecutionPolicy -Scope Process Bypass -Force
   iwr https://github.com/abdurfwmy/home-soc-lab/archive/refs/heads/main.zip -OutFile C:\lab.zip
   Expand-Archive C:\lab.zip C:\ -Force; cd C:\home-soc-lab-main\scripts
   .\dc\01-setup-dc.ps1
   ```
3. It restarts. Log in, open PowerShell as Administrator again and run the same script a second time. It creates `soclab.local` and restarts.
4. Log in as **SOCLAB\Administrator**, then:
   ```powershell
   Set-ExecutionPolicy -Scope Process Bypass -Force
   cd C:\home-soc-lab-main\scripts
   .\dc\02-populate-ad.ps1
   .\common\enable-logging.ps1
   .\common\install-sysmon.ps1
   .\common\install-wazuh-agent.ps1 -Version 4.14.11   # use your Wazuh version
   ```

## 4. Workstation WS01

1. New VM from the Windows 11 LTSC ISO (VMware type: Windows 11 x64; VMware adds the TPM it needs). At the account screen choose **Sign-in options > Domain join instead** to create a local account.
2. PowerShell as Administrator:
   ```powershell
   Set-ExecutionPolicy -Scope Process Bypass -Force
   iwr https://github.com/abdurfwmy/home-soc-lab/archive/refs/heads/main.zip -OutFile C:\lab.zip
   Expand-Archive C:\lab.zip C:\ -Force; cd C:\home-soc-lab-main\scripts
   .\client\01-setup-client.ps1
   ```
3. Run the same script after each restart (three runs in total). The second run asks for the SOCLAB\Administrator password to join the domain.
4. Log in as **SOCLAB\Administrator**, then:
   ```powershell
   Set-ExecutionPolicy -Scope Process Bypass -Force
   cd C:\home-soc-lab-main\scripts
   .\common\enable-logging.ps1
   .\common\install-sysmon.ps1
   .\common\install-wazuh-agent.ps1 -Version 4.14.11   # use your Wazuh version
   ```

## 5. Check

In the Wazuh dashboard, **Agents** should list **DC01** and **WS01** as **Active**. Then follow [attacks/attack-playbook.md](../attacks/attack-playbook.md).

## Troubleshooting

| Problem | Fix |
|---|---|
| Wazuh installer stops on a health check | The script already passes `-i`. Give the VM 5 GB RAM and 2 CPUs |
| WS01 cannot join the domain | On WS01, `Resolve-DnsName soclab.local` must return 10.10.10.20. Check DC01 is on and both VMs are on VMnet8 |
| Agent not Active | On the Windows VM: `Get-Service WazuhSvc`. On Wazuh: `sudo systemctl status wazuh-manager` |
| Server shuts down after 10 days | Evaluation editions need internet to activate; VMnet8 NAT provides it |
| Laptop slow | Shut Kali down until the attack stage. Close other apps |
