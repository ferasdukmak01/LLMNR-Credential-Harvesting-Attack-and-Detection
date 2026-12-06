# LLMNR-Credential-Harvesting-Attack-and-Detection
LLMNR poisoning attack and detection with Responder, Sysmon, and Splunk.

# LLMNR Credential Harvesting: Attack and Detection

A self-contained purple team project. I poison name resolution with Responder, steal a Windows password hash, then detect it with Sysmon and Splunk. Built and tested in a home SOC running on 8GB of RAM.

## The attack in one line

When DNS cannot answer, Windows asks the whole network "who is this host?" Responder lies, says "me," and walks away with the password hash.

## Environment

Everything runs in an isolated VMware NAT network. Nothing touches the home network.

| Role | System | Address |
|------|--------|---------|
| Attacker | Kali Linux | 192.168.21.131 |
| Target | Windows Server 2022 | 192.168.21.134 |
| Telemetry | Sysmon (SwiftOnSecurity config) | on the target |
| SIEM | Splunk Enterprise | local |
| Network | VMware NAT, isolated | 192.168.21.0/24 |

Host machine: 8GB of RAM.

## The attack

1. Start Responder on Kali to listen for and poison name resolution:
```
   sudo responder -I eth0
```
2. On the Windows Server, trigger a lookup for a name that does not exist, for example browsing to a share that was never created:
```
   \\fileshare01
```
3. DNS has no record, so Windows broadcasts over LLMNR and NBT-NS asking who owns that name.
4. Responder answers, claims to be that host, and the server authenticates to it. Responder captures the NTLMv2 hash:
```
   [SMB] NTLMv2-SSP Hash : ...
```

The hash can be cracked offline or relayed. The victim saw nothing but a folder that failed to open.

## The detection

Sysmon recorded the server reaching for the fake name. The search that surfaced it, saved as an alert:

```
index=main source="WinEventLog:Microsoft-Windows-Sysmon/Operational" (wpad OR fileshare01)
| stats count by Computer, _time
```

Honest limitation: matching on a known bait name only catches names I already know. A durable version keys on the behavior, a host answering name queries it should not, rather than a string I picked.

## AI error worth logging

While wiring Sysmon into Splunk, no events arrived at all. Zero.

I used an AI to work the access error in the Splunk logs. It gave me three fixes: two ways to add the Splunk service account to a group, and one to grant the event channel access by hand. All three failed.

The real cause was not permissions on the account. It was which account the Splunk service ran under. The service identity could not read the Sysmon channel. Switching the service to run as LocalSystem fixed it:

```
sc.exe config Splunkd obj= LocalSystem
```

After a restart, 18,618 Sysmon events landed. The lesson: the AI kept patching the permission layer when the answer was the service identity. Verify what you actually collect before you trust any query.

## Remediation

Remove the protocols the attack depends on. Run in an elevated PowerShell:

```powershell
# Disable LLMNR
$dnsClient = "HKLM:\Software\Policies\Microsoft\Windows NT\DNSClient"
New-Item -Path $dnsClient -Force | Out-Null
Set-ItemProperty -Path $dnsClient -Name "EnableMulticast" -Value 0 -Type DWord

# Disable NBT-NS on every adapter
$interfaces = "HKLM:\SYSTEM\CurrentControlSet\Services\NetBT\Parameters\Interfaces"
Get-ChildItem $interfaces | ForEach-Object {
    Set-ItemProperty -Path $_.PSPath -Name "NetbiosOptions" -Value 2
}
```

Also enforce SMB signing so captured hashes cannot be relayed. With both protocols off, there is no broadcast for an attacker to answer.

## What I would change next

Catching it is good, preventing it is better. Disabling LLMNR is the real fix and costs nothing. I would also tune the Sysmon config, which had filtered out the network connection event I wanted, so the detection would not depend on knowing the bait name in advance. Both fit the 8GB budget.

## Skills demonstrated

- Purple teaming: running the attack and the detection end to end
- LLMNR and NBT-NS poisoning with Responder
- NTLMv2 and the mechanics of hash capture
- Sysmon telemetry and endpoint logging
- Splunk search and alert creation
- Root cause troubleshooting of a logging pipeline
- Building and detecting inside an 8GB constraint

## Key takeaway

You can only detect what you log.
