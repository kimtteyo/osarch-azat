# Windows transcript (CMD, run as administrator)
 
Rows 1-4 are the baseline of the healthy machine. Row 5 is where I introduced the fault myself (after a VMware snapshot `healthy`). From row 6 I diagnosed as if the cause were unknown.
 
| # | Command | Expected | Got | Concluded |
|---|---------|----------|-----|-----------|
| 1 | `ipconfig /all` | address 192.168.100.x, gateway, DNS | `Ethernet0`, `192.168.100.142/24`, DHCP Yes, gateway and DNS server `192.168.100.2` | **before the fault:** adapter and DHCP fine; DNS is supplied by the NAT gateway |
| 2 | `route print` | default route | `0.0.0.0 0.0.0.0 192.168.100.2`; persistent routes: None | **before the fault:** routing fine |
| 3 | `ping 8.8.8.8` | replies | 4/4, 134-169 ms | **before the fault:** internet by IP works |
| 4 | `ping google.com` | replies | 4/4, 123-141 ms | **before the fault:** DNS works |
| 5 | `netsh interface ip set dns name="Ethernet0" static 192.168.100.250` | silent success | "The configured DNS server is incorrect or does not exist." | **fault introduced:** Windows warned but applied the setting |
| 6 | `ipconfig /all` (run twice) | same as row 1 | DHCP Yes, gateway .2 unchanged, but `DNS Servers : 192.168.100.250` (was .2) | DNS changed; address and gateway untouched |
| 7 | `ping 192.168.100.2` | gateway answers | 4/4, <1 ms | layers 1-2 fine |
| 8 | `ping 8.8.8.8` | replies | 4/4, 131-380 ms | routing and internet by IP work: the network itself is not the problem |
| 9 | `ping google.com` | replies | "Ping request could not find host google.com" | works by IP, fails by name: a name-resolution (DNS) problem |
| 10 | `nslookup google.com` (typed by mistake as `nslookup google.comnslookup google.com`; it still ran) | an IP address | `Server: UnKnown`, `Address: 192.168.100.250`, repeated "DNS request timed out" | Windows asks .250 and gets no answer: **suspect found.** Note: `Server: UnKnown` alone is not evidence (it appears for the working server .2 too, no reverse record); the series of timeouts is |
| 11 | `nslookup google.com 192.168.100.2` | an IP address | 142.251.14.138 (name shown as `google.com.localdomain`) | the gateway DNS works, so the problem is only the configured server |
| 12 | `nslookup google.com 8.8.8.8` | an IP address | `dns.google`, list of IPv4/IPv6 addresses | public DNS works too; only .250 is broken |
| 13 | `netsh interface ip set dns name="Ethernet0" dhcp` | DNS goes back to DHCP | no output | **fix:** written to the system configuration, so it is persistent |
| 14 | `ipconfig /flushdns` | cache cleared | "Successfully flushed the DNS Resolver Cache." | removed stale entries so the check is honest |
| 15 | `ipconfig /all` | `DNS Servers : 192.168.100.2` | `DNS Servers : 192.168.100.2`, DHCP Yes | DNS is from DHCP again, as in row 1 |
| 16 | `ping google.com` | replies | 4/4, 125-199 ms (142.251.14.100) | name resolution works |
| 17 | `nslookup google.com` | an IP address | `Server: UnKnown`, `Address: 192.168.100.2`, 142.251.14.100 | queries go to the correct server |
| 18 | `shutdown /r /t 0`, then `ipconfig /all` and `ping google.com` | DNS .2 kept, name resolves | `DNS Servers : 192.168.100.2`, DHCP Yes, ping 4/4 (117-132 ms); address changed to `192.168.100.141` by a new DHCP lease | **the fix survived a reboot.** The new address is normal with DHCP. Evidence: [evidence/windows-06-after-reboot.txt](evidence/windows-06-after-reboot.txt) |
 
## Summary
 
- Fault I introduced: a non-existent DNS server (`192.168.100.250`) set on `Ethernet0`.
- Symptom: ping by IP works, ping by name fails.
- Fix: `netsh interface ip set dns name="Ethernet0" dhcp`, verified after a reboot.
 
## Evidence files for the rows
 
| Rows | File |
|---|---|
| 1-4 | [evidence/windows-01-baseline.txt](evidence/windows-01-baseline.txt) |
| 5-6 | [evidence/windows-02-fault-applied.txt](evidence/windows-02-fault-applied.txt) |
| 7-9 | [evidence/windows-03-ping-diagnosis.txt](evidence/windows-03-ping-diagnosis.txt) |
| 10-12 | [evidence/windows-04-nslookup.txt](evidence/windows-04-nslookup.txt) |
| 13-17 | [evidence/windows-05-fix-and-verify.txt](evidence/windows-05-fix-and-verify.txt) |
| 18 | [evidence/windows-06-after-reboot.txt](evidence/windows-06-after-reboot.txt) |
 
