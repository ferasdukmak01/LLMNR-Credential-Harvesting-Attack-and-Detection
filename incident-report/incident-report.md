# Incident Report: LLMNR Poisoning and Credential Theft

**Environment:** Isolated home SOC, a controlled lab. This is a simulated incident run against systems I own. No production systems or real user data were involved.
**Analyst:** Feras Dukmak
**Date:** November 29, 2026
**Severity:** High
**Status:** Closed

## Executive summary

An attacker on the internal network captured the NTLMv2 password hash of a privileged account by poisoning name resolution. When a Windows Server tried to reach a file share that did not exist, the attacker answered the broadcast, impersonated the host, and the server authenticated to it. Sysmon recorded the suspicious lookup and a Splunk alert surfaced it. The root cause was two legacy protocols, LLMNR and NBT-NS, enabled by default. Both were disabled, which removes the attack entirely, and the exposed account was reset. No evidence of further compromise was found.

## Timeline

| Time (local) | Event |
|------|-------|
| 23:34:10 | WIN-KMM4B5BAU1F (192.168.21.134) looks up a share that does not exist, fileshare01 |
| 23:34:10 | 192.168.21.131 answers the LLMNR/NBT-NS broadcast, claiming to be fileshare01 |
| 23:34:10 | The server authenticates to it; the NTLMv2 hash for SERVER\admin is captured |
| 23:34 | Sysmon logs the DNS query event (Event ID 22) for fileshare01 |
| 23:36 | Splunk alert fires on the lookup for a name that should never resolve |
| 23:40 | Investigation begins; source host and attacker IP identified |
| 23:55 | Attacker host contained; scope confirmed to one server and one account |
| 00:20 | LLMNR and NBT-NS disabled; attack re-run and confirmed dead |

## Detection and analysis

The alert fired on a Sysmon DNS query event (Event ID 22) for fileshare01, a name that does not exist in DNS and should never be resolved. Pivoting in Splunk showed the lookup came from the Windows Server and that the name resolved over LLMNR rather than DNS, the signature of a poisoning attempt. The server then opened an SMB session to 192.168.21.131, a host it had no reason to contact, consistent with the server authenticating to the attacker and leaking its hash.

## Scope and impact

- Hosts affected: one, the Windows Server (192.168.21.134).
- Accounts exposed: SERVER\admin, whose NTLMv2 hash was captured. The Administrator account was also targeted.
- Impact: a captured NTLMv2 hash can be cracked offline or relayed to authenticate as the user, which could lead to full server compromise. No evidence the hash was cracked or relayed within the incident window.

## Containment

- Isolated the attacker host (192.168.21.131) from the segment.
- Verified no other host was answering name-resolution broadcasts.

## Eradication

- Disabled LLMNR through Group Policy (Turn off multicast name resolution).
- Disabled NBT-NS on all adapters.
- With both protocols off, there is no broadcast left for an attacker to answer, so the attack surface is gone.

## Recovery

- Reset the password for the exposed account (SERVER\admin) in case the hash was captured and later cracked.
- Re-ran the attack to verify the fix. With LLMNR and NBT-NS disabled, Responder captured nothing.

## Lessons learned and recommendations

- Prevention beats detection here. LLMNR and NBT-NS are legacy and almost nothing uses them. Disabling them should be baseline hardening, not a reaction to an incident.
- Enforce SMB signing so that even a captured hash cannot be relayed to authenticate.
- Key the detection on behavior, not a name. This alert matched a specific bait name. A durable rule should fire on any host answering a name that should never resolve.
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
