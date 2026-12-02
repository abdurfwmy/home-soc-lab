# Incident report IR-002: Kerberoasting of a service account

| Field | Value |
|---|---|
| Date and time (UTC) | 2026-12-02, 10:44 |
| Analyst | Abdurrahman Fawmy |
| Severity | High |
| Status | Closed (lab exercise) |
| Affected assets | DC01 (10.10.10.20, `soclab.local`); service account `svc_sql` (SPN `MSSQLSvc/ws01.soclab.local:1433`) |
| MITRE ATT&CK | T1558.003 Kerberoasting |
| Wazuh rule(s) | 100110 (custom, level 12) |

## 1. Summary
Using the already-compromised domain account `n.silva`, the attacker requested a Kerberos service ticket (TGS) for the SPN of `svc_sql`. The ticket was issued with RC4 encryption (type 0x17), which can be cracked offline. Wazuh raised custom rule 100110 on the RC4 TGS request. The attacker then cracked the ticket offline and recovered the `svc_sql` password (`SqlServer2026!`).

## 2. Detection
- Alert: **Kerberoasting — RC4 service ticket requested** (rule **100110**, level 12).
- Underlying event: Windows **4769** (Kerberos service ticket requested) with `TicketEncryptionType = 0x17` (RC4-HMAC) for service `svc_sql`, excluding machine accounts and `krbtgt`.
- First seen: 2026-12-02 10:44:40 UTC.
- Source: domain user `n.silva` (compromised in IR-001) from 10.10.10.132.
- Screenshots: `screenshots/04-kerberoasting.jpg` (attack and offline crack), `screenshots/05-wazuh-detections.jpg` (detection).

## 3. Investigation

| Time (UTC) | Host | Event ID / source | What it shows |
|---|---|---|---|
| 10:44:40 | DC01 | Security 4769 | TGS requested for `svc_sql`, encryption type 0x17 (RC4), by `n.silva` |
| 10:44:40 | wazuh | Rule 100110 | RC4 TGS for a user SPN — Kerberoasting signature |
| (offline) | Kali | john / hashcat | TGS hash cracked to `SqlServer2026!` |

The request is normal Kerberos traffic in isolation; what makes it suspicious is the **RC4** encryption type for a **user** service account (not a computer account and not `krbtgt`), which is exactly what Kerberoasting tools request so the ticket can be cracked.

## 4. Root cause
`svc_sql` has three compounding weaknesses: a registered SPN (so any domain user can request its ticket), a weak and guessable password (`SqlServer2026!`), and `msDS-SupportedEncryptionTypes = 4` (RC4 allowed), which makes offline cracking fast.

## 5. Containment and remediation
- **Immediate:** reset `svc_sql` to a long random password (25+ characters) and rotate the SQL service credential.
- **Short term:** remove RC4 for the account (require AES: set `msDS-SupportedEncryptionTypes` to AES-only) and audit all accounts that still allow RC4.
- **Long term:** migrate service accounts to **Group Managed Service Accounts (gMSA)**, which use 120-character machine-managed passwords that cannot realistically be cracked.

## 6. Detection improvements
Rule 100110 fires on the RC4 request. Two additions would strengthen it: alert when a **single account requests many different SPNs** in a short window (bulk Kerberoasting), and flag any 4769 with RC4 after AES has been enforced domain-wide (which should then never occur legitimately).

## 7. Lessons learned
A low-privilege foothold (IR-001) was enough to attack a service account, because Kerberoasting only needs a valid domain user. SPNs plus weak passwords plus RC4 is the dangerous combination; gMSAs and AES remove the offline-cracking path entirely.
