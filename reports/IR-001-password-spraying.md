# Incident report IR-001: Password spraying leads to domain account compromise

| Field | Value |
|---|---|
| Date and time (UTC) | 2026-12-02, 10:44 |
| Analyst | Abdurrahman Fawmy |
| Severity | High |
| Status | Closed (lab exercise) |
| Affected assets | DC01 (10.10.10.20, `soclab.local`); domain user `n.silva` |
| MITRE ATT&CK | T1110.003 Password Spraying → T1078.002 Valid Accounts (Domain) |
| Wazuh rule(s) | 100101 (custom, level 12); 60122 (built-in, Windows logon failure) |

## 1. Summary
An attacker on 10.10.10.132 sprayed a single common password (`Spring2026!`) across every domain account on DC01. Most attempts failed and were logged as Windows event 4625, but the account `n.silva` was using that exact password, so one attempt succeeded (event 4624). Wazuh correlated the burst of failures from one source against many usernames and raised custom rule 100101. The result is one compromised domain account with no special privileges, but a valid foothold in the domain.

## 2. Detection
- Alert: **Possible password spraying — many accounts failing from one source** (rule **100101**, level 12).
- Underlying events: **32** Windows logon-failure alerts (built-in rule **60122**, event 4625) in the same window.
- First seen / last seen: 2026-12-02 10:44:00–10:44:05 UTC.
- Source IP and host: **10.10.10.132** (Kali) → DC01.
- Successful logon: event **4624** for `n.silva`.
- Screenshots: `screenshots/03-password-spray.jpg` (attack), `screenshots/05-wazuh-detections.jpg` (detection).

## 3. Investigation

| Time (UTC) | Host | Event ID / source | What it shows |
|---|---|---|---|
| 10:44:00 | DC01 | Security 4625 (×8) | Failed logons for administrator, j.perera, s.fernando, a.kumar, m.jayasinghe, svc_sql, backup, it.admin — all from 10.10.10.132 |
| 10:44:00 | DC01 | Security 4624 | Successful logon for `n.silva` from 10.10.10.132 |
| 10:44:01 | wazuh | Rule 100101 | Correlation: one source IP, many target usernames, short window |

All failures share one source address and one password pattern, and cycle through the account list once each — the signature of spraying rather than brute force against a single user.

## 4. Root cause
`n.silva` used a seasonal password (`Spring2026!`) that matches a predictable pattern, and the domain has no account lockout policy, so spraying costs the attacker nothing.

## 5. Containment and remediation
- **Immediate:** reset `n.silva`'s password to a long random value and review its recent activity for lateral movement.
- **Short term:** enable an account lockout policy (e.g. 10 bad attempts / 15-minute window) and ban seasonal and other weak passwords (Azure AD Password Protection or an on-prem banned-password list).
- **Long term:** enforce MFA for remote and privileged access; monitor for authentication from unexpected source hosts.

## 6. Detection improvements
Rule 100101 already fires on the spray. A companion rule that alerts specifically when a **successful** 4624 follows a spray burst from the same source IP would flag the actual compromise, not just the attempt.

## 7. Lessons learned
Password spraying defeats single-account lockout thinking because each account is only tried once or twice. The reliable signals are **one source touching many accounts** and **predictable passwords** — both of which the SIEM can correlate when host authentication logging is forwarded.
