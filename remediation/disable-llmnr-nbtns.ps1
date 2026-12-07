# Disable LLMNR and NBT-NS on Windows to remove the LLMNR poisoning attack surface.
# Run in an elevated PowerShell (Administrator).

# 1. Disable LLMNR (multicast name resolution)
$dnsClient = "HKLM:\Software\Policies\Microsoft\Windows NT\DNSClient"
New-Item -Path $dnsClient -Force | Out-Null
Set-ItemProperty -Path $dnsClient -Name "EnableMulticast" -Value 0 -Type DWord

# 2. Disable NBT-NS (NetBIOS over TCP/IP) on every network adapter
$interfaces = "HKLM:\SYSTEM\CurrentControlSet\Services\NetBT\Parameters\Interfaces"
Get-ChildItem $interfaces | ForEach-Object {
    Set-ItemProperty -Path $_.PSPath -Name "NetbiosOptions" -Value 2
}

Write-Host "LLMNR and NBT-NS disabled."
Write-Host "Re-run Responder and the fake name lookup to confirm nothing is captured."
