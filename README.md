# 🛡️ LLMNR Credential Harvesting: Attack and Detection

> **Portfolio project.** Built and tested in an isolated home SOC running on 8GB of RAM. Every attack runs against virtual machines I own, on a segmented network that never touches production or a home network.

## Overview

A full purple team exercise against a Windows environment. I run an LLMNR and NBT-NS poisoning attack with Responder, capture a Windows password hash, then detect it from the defender side with Sysmon and Splunk and remediate it at the source.

LLMNR and NBT-NS are legacy name resolution protocols that Windows still enables by default. When DNS cannot resolve a name, a host broadcasts the request to the whole network, and any machine can answer. An attacker on the same segment answers first, impersonates the host, and collects the victim's NTLMv2 hash. It is one of the most common findings on real internal network assessments, which makes detecting and shutting it down a core blue team skill.

**Why I built this:** detection engineering, SIEM experience, and endpoint telemetry appear in almost every SOC analyst job description I reviewed. I wanted proof that I can run an attack and build the detection for it end to end, on hardware most people would say is too small to try.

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
    CAST -->|"2. Responder answers: that host is me"| KALI
    WS -->|"3. authenticates to the attacker"| KALI
    KALI -->|"4. captures the hash"| LOOT

    WS -.->|"Sysmon logs the fake lookup"| SYS
    SYS -.-> SPL
    SPL -.->|"detection alert"| ANALYST
```

Solid arrows are the attack path. Dotted arrows are the detection path. Everything runs inside one isolated VMware NAT network, 192.168.21.0/24.

## Project structure

| File | What it shows |
|------|---------------|
| `README.md` | This overview |
| [detections/llmnr_poisoning.spl](detections/llmnr_poisoning.spl) | The Splunk search behind the alert, with its known limitation documented |
| [remediation/disable-llmnr-nbtns.ps1](remediation/disable-llmnr-nbtns.ps1) | PowerShell that disables LLMNR and NBT-NS, the real fix |
| `screenshots/` | Evidence: the captured hash, the Splunk hit, the event volume after the pipeline fix |

## MITRE ATT&CK

T1557.001, Adversary-in-the-Middle, LLMNR/NBT-NS Poisoning and SMB Relay (Credential Access).

## AI error: where AI got it wrong

My Sysmon logs were not reaching Splunk, zero events. An AI gave me three permission fixes. All three failed. The real problem was not permissions, it was the account the Splunk service ran under. I changed the service identity and 18,618 events poured in. Lesson logged: AI kept fixing the wrong layer.

## What I learned

- **You can only detect what you log.** My first detection searched for the network connection event and returned nothing, because the Sysmon config had filtered that event out. The telemetry you collect decides what is even possible to catch.
- **Running the attack taught the detection.** Doing the Responder attack myself showed exactly which artifact to hunt for in Splunk. You detect best what you have already broken.
- **Catching it is not fixing it.** The durable answer to LLMNR poisoning is turning the protocol off, not writing a better search. Detection tells you it happened; prevention means it cannot.

## What I'd improve

- Tune the Sysmon config to log the network connection event, so the detection keys on attacker behavior instead of a bait name I already know
- Disable LLMNR and NBT-NS and enforce SMB signing, then re-run the attack to prove it yields nothing (script included in `remediation/`)
- Add an LLMNR canary that probes for a name that should never resolve and alerts if anything answers, a detection that needs no prior knowledge of the attacker's bait
- Extend the chain to SMB relay with ntlmrelayx and build the matching detection

## Tools

Kali Linux · Responder · Windows Server 2022 · Sysmon · Splunk Enterprise · VMware · MITRE ATT&CK
