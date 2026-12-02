# Home SOC Lab: Wazuh SIEM, Active Directory and Sysmon

A small company network built in VMware to practise the work of a SOC analyst: attack it, detect the attack in a SIEM, map it to MITRE ATT&CK and write the incident report.

> **Status: detections validated (December 2026).** The lab is built and all five attacks have been run and checked in Wazuh: five of six custom rules fire as designed. The encoded-PowerShell rule (100120) is being tuned — tracked openly in the table below.

## What this lab shows

- Building a SIEM from scratch: Wazuh server, indexer and dashboard
- Windows logging that a SOC actually needs: advanced audit policy, command-line process logging, PowerShell script block logging and Sysmon
- A real Active Directory domain with realistic users and two deliberate misconfigurations
- Five attacks from Kali, each mapped to MITRE ATT&CK
- Custom Wazuh detection rules for attacks the default ruleset does not flag strongly enough
- Incident reports written the way a SOC would hand them over

## Architecture

```mermaid
flowchart LR
  subgraph NAT["VMware NAT network 10.10.10.0/24"]
    K["Kali Linux<br/>attacker<br/>DHCP"]
    DC["DC01<br/>Windows Server 2022<br/>AD DS + DNS<br/>10.10.10.20"]
    WS["WS01<br/>Windows 11 Enterprise<br/>domain member<br/>10.10.10.30"]
    W["Wazuh SIEM<br/>Ubuntu 26.04<br/>10.10.10.10"]
  end
  K -- "attacks" --> DC
  K -- "attacks" --> WS
  DC -- "Security, Sysmon, PowerShell logs" --> W
  WS -- "Security, Sysmon, PowerShell logs" --> W
```

| Host | Role | Logging |
|---|---|---|
| DC01 | Domain controller for `soclab.local` | Wazuh agent, Sysmon, advanced audit policy |
| WS01 | Domain workstation | Wazuh agent, Sysmon, advanced audit policy, PowerShell logging |
| wazuh | SIEM (all-in-one) | Custom rules in [`local_rules.xml`](scripts/wazuh/local_rules.xml) |
| kali | Attacker | |

## Detection coverage

| # | Attack | MITRE ATT&CK | Log source | Detection | Result |
|---|---|---|---|---|---|
| 1 | Network scan (Nmap) | T1046 | none on host | No host-log signature | ⚠️ Visibility gap (documented) |
| 2 | Password guessing (SMB) | T1110.001 | Security 4625 | Custom 100102 + built-in 60122 | ✅ Detected |
| 3 | Password spraying | T1110.003 | Security 4625, 4624 | Custom 100101 | ✅ Detected |
| 4 | Kerberoasting | T1558.003 | Security 4769 (RC4 0x17) | Custom 100110 | ✅ Detected |
| 5a | Encoded PowerShell | T1059.001 | Sysmon 1, PowerShell 4104 | Custom 100120 | ⚠️ Rule didn't fire — tuning |
| 5b | New admin account | T1136.001, T1098 | Sysmon 1, Security 4720/4732 | Custom 100140 | ✅ Detected |
| 5c | Scheduled task persistence | T1053.005 | Sysmon 1, Security 4698 | Custom 100130 | ✅ Detected |

**Validation (2 Dec 2026).** All five attacks were run and checked against `/var/ossec/logs/alerts/alerts.json` on the Wazuh manager. **Five of six custom rules fired:** password spraying (100101 ×1), brute force (100102 ×2), Kerberoasting (100110 ×1), scheduled-task persistence (100130 ×1) and new-admin-account (100140 ×6), alongside **32** base Windows failed-logon alerts (built-in rule 60122). Evidence: [screenshots/06-wazuh-all-detections.jpg](screenshots/06-wazuh-all-detections.jpg) (and [05](screenshots/05-wazuh-detections.jpg) for attacks 2–4).

**Three findings from testing.** (1) The Nmap scan generated no Windows host-log signature — a real-world blind spot that would need network-level telemetry (NIDS or firewall logs) to close. (2) The SMB password-guessing run against the Windows 11 24H2 workstation was throttled by Windows' built-in SMB authentication rate limiter, which slowed the attack before the custom rule's threshold — a host control and a detection rule reinforcing each other. (3) The encoded-PowerShell rule (100120) did not raise an alert, even though the scheduled-task and new-account rules on the *same host and log source* did — so the gap is isolated to that rule or to the Sysmon capture of that specific process. Next step is to confirm the Sysmon process-creation event for the encoded command and tune rule 100120. This is exactly the kind of iterative rule-tuning a SOC does; it is tracked openly rather than hidden.

The full commands and expected evidence for each attack are in [attacks/attack-playbook.md](attacks/attack-playbook.md).

## Deliberate weaknesses (lab only)

| Weakness | Why it matters |
|---|---|
| `n.silva` uses a seasonal password (`Spring2026!`) | Seasonal passwords are a classic password-spray win |
| `svc_sql` has an SPN, a weak password and RC4 allowed | Lets any domain user request a ticket and crack it offline (Kerberoasting) |
| No account lockout policy | Windows default, which makes guessing and spraying cheap |

## Repository layout

```
scripts/
  wazuh/    install-wazuh.sh, deploy-rules.sh, local_rules.xml, agent.conf
  dc/       01-setup-dc.ps1 (IP, rename, AD forest), 02-populate-ad.ps1 (users and weaknesses)
  client/   01-setup-client.ps1 (IP, rename, domain join)
  common/   enable-logging.ps1, install-sysmon.ps1, install-wazuh-agent.ps1
attacks/    attack-playbook.md
reports/    incident reports (IR-001 to IR-003) and the template
docs/       build-guide.md
screenshots/
```

## Build it yourself

Step-by-step instructions: [docs/build-guide.md](docs/build-guide.md). Everything uses free software and evaluation editions, and runs on a 16 GB RAM laptop.

## Skills demonstrated

SIEM deployment and tuning (Wazuh) · Windows event log analysis (4624, 4625, 4720, 4732, 4698, 4769) · Sysmon · Active Directory · Kerberos attacks · detection engineering · MITRE ATT&CK mapping · PowerShell and Bash automation · incident reporting

---

Built by [Abdurrahman Fawmy](https://abdurfwmy.github.io) · [LinkedIn](https://www.linkedin.com/in/abdurfwmy)
