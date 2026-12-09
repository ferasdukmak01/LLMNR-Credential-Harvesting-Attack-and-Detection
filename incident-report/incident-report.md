# Incident Report: LLMNR Poisoning and Credential Theft

**Environment:** Isolated home SOC, a controlled lab. This is a simulated incident run against systems I own. No production systems or real user data were involved.

- **Analyst:** Feras Dukmak
- **Date:** November 29, 2026
- **Severity:** High
- **Status:** Detected and analyzed; remediation planned

## Executive summary

An attacker on the internal network captured the NTLMv2 password hash of a privileged account by poisoning name resolution. When a Windows Server tried to reach a file share that did not exist, the attacker answered the broadcast, impersonated the host, and the server authenticated to it. I detected the attempt through Sysmon telemetry in Splunk and traced it back to the source. The root cause is two legacy protocols, LLMNR and NBT-NS, enabled by default. This report covers the detection, the analysis, and the plan to contain and remove the attack.

## Timeline

| Time (local) | Event |
|------|-------|
| 23:34:10 | WIN-KMM4B5BAU1F (192.168.21.134) looks up fileshare01, a share that does not exist |
| 23:34:10 | 192.168.21.131 answers the LLMNR/NBT-NS broadcast; the server authenticates to it and the NTLMv2 hash for SERVER\admin is captured |
| 23:34:10 | Sysmon records the DNS query (Event ID 22) for fileshare01 |
| On review | A saved Splunk search surfaces the lookup for a name that should never resolve |

## Detection and analysis

I detected the attempt on a Sysmon DNS query event (Event ID 22) for fileshare01, a name that does not exist in DNS and should never be resolved. Pivoting in Splunk showed the lookup came from the Windows Server and that the name resolved over LLMNR rather than DNS, the signature of a poisoning attempt. The server then authenticated over SMB to 192.168.21.131, a host it had no reason to contact, consistent with it handing its hash to the attacker.

## Scope and impact

- Hosts affected: one, the Windows Server (192.168.21.134).
- Accounts exposed: SERVER\admin, whose NTLMv2 hash was captured. The Administrator account was also targeted.
- Impact: a captured NTLMv2 hash can be cracked offline or relayed to authenticate as the user, which could lead to full server compromise.

## Response plan

These are the actions I would take to contain and remove this incident.

**Contain**
- Isolate the host answering name-resolution broadcasts (192.168.21.131) from the segment.
- Confirm no other host is poisoning name resolution.

**Eradicate**
- Disable LLMNR through Group Policy (Turn off multicast name resolution).
- Disable NBT-NS on all adapters.
- With both protocols off, there is no broadcast left for an attacker to answer, so the attack surface is removed.

**Recover**
- Reset the password for the exposed account (SERVER\admin), since the captured hash could be cracked.
- Re-run the attack to verify. With LLMNR and NBT-NS disabled, Responder should capture nothing.

## Lessons learned and recommendations

- Prevention beats detection here. LLMNR and NBT-NS are legacy and almost nothing uses them. Disabling them should be baseline hardening, not a reaction to an incident.
- Enforce SMB signing so that even a captured hash cannot be relayed to authenticate.
- Key the detection on behavior, not a name. This detection matched a specific bait name. A durable rule should fire on any host answering a name that should never resolve.
- Verify telemetry, do not assume it. During setup, Sysmon events were not reaching Splunk until a service-account issue was fixed. A SIEM with no data looks exactly like a quiet network, so detection coverage has to be confirmed.

## Indicators of compromise (IOCs)

| Type | Value |
|------|-------|
| Attacker IP | 192.168.21.131 |
| Target host | WIN-KMM4B5BAU1F (192.168.21.134) |
| Bait name | fileshare01 |
| Exposed account | SERVER\admin |
| Detection source | Sysmon Event ID 22 (DNS query), surfaced in Splunk |
| Technique | MITRE ATT&CK T1557.001, LLMNR/NBT-NS Poisoning and SMB Relay |
