# LLMNR Credential Harvesting: Detection Write-Up

**Author:** Feras D | **Environment:** isolated Windows AD test environment | **Date:** December 2026

## Summary

I ran an LLMNR and NBT-NS poisoning attack against a Windows Server, captured a user's password hash, detected the attempt in Splunk using Sysmon telemetry, and confirmed the fix that removes the attack entirely.

## What happened

With Responder running on a Kali machine, I made the Windows Server look up a share name that does not exist. DNS had no answer, so Windows broadcast the request to the whole network. Responder answered first, posed as that host, and the server authenticated to it, handing over the user's NTLMv2 password hash. That hash can be cracked offline or relayed to log in as the user.

## How it was detected

Sysmon on the server recorded the lookup for the fake name. A Splunk search surfaced that event, and I saved it as an alert that fires if the name appears again. Honest limitation: this search only matches a bait name I already knew. A durable version keys on the behavior of a host answering a name that should never resolve.

## AI error: where AI got it wrong

My Sysmon logs were not reaching Splunk, zero events. An AI gave me three permission fixes. All three failed. The real problem was not permissions, it was the account the Splunk service ran under. I changed the service identity and 18,618 events poured in. Lesson logged: AI kept fixing the wrong layer.

## Root cause

LLMNR and NBT-NS are legacy protocols enabled by default, which is what makes the attack possible at all. On the detection side, the default Sysmon config filtered the network event I wanted, so the alert had to fall back to matching a known name.

## Recommendation (priority order)

1. Disable LLMNR and NBT-NS by Group Policy. Zero cost, removes the attack.
2. Enforce SMB signing so any captured hash cannot be relayed.
3. Tune the Sysmon config so detection does not depend on knowing the attacker's bait.

## MITRE ATT&CK

T1557.001, Adversary-in-the-Middle: LLMNR/NBT-NS Poisoning and SMB Relay (Credential Access).
