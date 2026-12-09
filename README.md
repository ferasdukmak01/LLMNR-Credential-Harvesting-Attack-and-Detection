# 🛡️ LLMNR Credential Harvesting: Attack and Detection

> All activity was performed in an isolated, controlled environment with no connection to production or external networks.

## Overview

A full purple team exercise against a Windows Active Directory environment. I run an LLMNR and NBT-NS poisoning attack with Responder, capture a Windows password hash, detect it from the defender side with Sysmon and Splunk, and remediate it at the source.

LLMNR and NBT-NS are legacy name resolution protocols that Windows still enables by default. When DNS cannot resolve a name, a host broadcasts the request to the whole network, and any machine can answer. An attacker on the same segment answers first, impersonates the host, and collects the victim's NTLMv2 hash. It is one of the most common findings on real internal network assessments, which makes detecting and shutting it down a core blue team skill.

The whole stack runs on deliberately lean hardware, which forces the same telemetry tradeoffs a real team makes under budget.

## Results

| Stage | Outcome |
|-------|---------|
| Attack | Captured an NTLMv2 password hash from the Windows Server using protocol abuse alone, no exploit or malware |
| Impact | The hash can be cracked offline or relayed to authenticate as the user |
| Detection | Sysmon logged the attack and a saved Splunk alert fired on it |
| Detection gap | The default Sysmon config filtered the event I wanted, so the alert fell back to a known bait name |
| Technique | MITRE ATT&CK T1557.001, LLMNR/NBT-NS Poisoning |

**Top fix:** disable LLMNR and NBT-NS. It removes the attack at the source, costs nothing, and needs no new tooling.

## Architecture

```mermaid
flowchart LR
    KALI["Kali + Responder<br/>192.168.21.131"]
    WS["Windows Server 2022<br/>192.168.21.134"]
    CAST{{"LLMNR / NBT-NS broadcast"}}
    LOOT[("Harvested NTLMv2 hash")]
    SYS["Sysmon telemetry"]
    SPL["Splunk SIEM"]
    ANALYST(("SOC analyst"))

    WS -->|"1. looks up a name that does not exist"| CAST
    CAST -->|"2. Responder hears the broadcast"| KALI
    KALI -->|"3. answers: that host is me"| WS
    WS -->|"4. authenticates to the attacker"| KALI
    KALI -->|"5. captures the hash"| LOOT

    WS -.->|"Sysmon logs the fake lookup"| SYS
    SYS -.-> SPL
    SPL -.->|"detection alert"| ANALYST
```

Solid arrows are the attack path. Dotted arrows are the detection path. The entire exercise runs inside an isolated network segment, 192.168.21.0/24.

## Project structure

| File | What it shows |
|------|---------------|
| `README.md` | This overview |
| [docs/write-up.md](docs/write-up.md) | One-page walkthrough of the attack and the detection |
| [detections/llmnr_poisoning.spl](detections/llmnr_poisoning.spl) | The Splunk search behind the alert, with its known limitation documented |
| [remediation/disable-llmnr-nbtns.ps1](remediation/disable-llmnr-nbtns.ps1) | PowerShell that disables LLMNR and NBT-NS, the real fix |
| `Attack.png`and `SplunkCatch.png` | Evidence: the captured hash, the Splunk hit, the event volume after the pipeline fix |
| [incident-report/incident-report.md](incident-report/incident-report.md) | Incident report for the LLMNR attack: detection, analysis, and response plan |

## MITRE ATT&CK

T1557.001, Adversary-in-the-Middle: LLMNR/NBT-NS Poisoning and SMB Relay (Credential Access).

## AI error: where AI got it wrong

My Sysmon logs were not reaching Splunk, zero events. An AI gave me three permission fixes. All three failed. The real problem was not permissions, it was the account the Splunk service ran under. I changed the service identity and 18,618 events poured in. Lesson logged: AI kept fixing the wrong layer.

## Key takeaways

- **You can only detect what you log.** My first detection searched for the network connection event and returned nothing, because the Sysmon config had filtered that event out. The telemetry you collect decides what is even possible to catch.
- **Attacking first sharpens the detection.** Running the Responder attack showed exactly which artifact to hunt for in Splunk. You detect best what you have already executed.
- **Catching it is not fixing it.** The durable answer to LLMNR poisoning is turning the protocol off, not writing a better search. Detection tells you it happened; prevention means it cannot.

## What I'd improve

- Tune the Sysmon config to log the network connection event, so the detection keys on attacker behavior instead of a bait name I already know
- Disable LLMNR and NBT-NS, enforce SMB signing, then re-run the attack to prove it yields nothing (script included in `remediation/`)
- Add an LLMNR canary that probes for a name that should never resolve and alerts if anything answers, a detection that needs no prior knowledge of the attacker's bait
- Extend the chain to SMB relay with ntlmrelayx and build the matching detection

## Tools

Kali Linux · Responder · Windows Server 2022 · Sysmon · Splunk Enterprise · VMware · MITRE ATT&CK
