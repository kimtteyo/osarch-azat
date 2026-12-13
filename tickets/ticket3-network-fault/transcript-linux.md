# Linux transcript (Ubuntu `lab01`, bash)
 
Machine accessed from the host over SSH; every command ran in bash on the VM.
Rows 1-2 are the baseline of the healthy machine. Rows 3-5 are where I introduced the fault myself (after a VMware snapshot `healthy`). From row 6 I diagnosed as if the cause were unknown.
 
| # | Command | Expected | Got | Concluded |
|---|---------|----------|-----|-----------|
| 1 | `ip addr` | interface UP with an address like 192.168.x.x | `ens33` UP, `192.168.100.130/24`, dynamic | **before the fault:** interface and DHCP fine; the `/24` suggests a gateway at .1 (a guess, checked next) |
| 2 | `ip route` | `default via <gateway>` | `default via 192.168.100.2 dev ens33 proto dhcp` | **before the fault:** default route exists. My guess of .1 was wrong; the gateway is **.2** |
| 3 | `ls /etc/netplan/` then `sudo cat /etc/netplan/*.yaml` | the network config (sudo asked for the password; first two attempts failed, typed it again) | `00-installer-config.yaml`: `dhcp4: true`, `dhcp6: true`, match on MAC `00:0c:29:e4:0a:4c` | everything comes from DHCP; this is the original config. Backed it up with `sudo cp ... ~/netplan-backup.yaml` |
| 4 | edited the file in nano over SSH, then `sudo netplan apply` | config applied | `Invalid YAML: inconsistent indentation` at line 21 (`match:`) | **my own mistake while introducing the fault:** bad indentation from pasting into nano. Netplan refused the file, so nothing changed and the network stayed up |
| 5 | rewrote the file with `sudo tee ... << 'EOF'` (static `192.168.100.130/24`, DNS 8.8.8.8, **no routes**), then `sudo netplan apply` | config applied | no error | **fault introduced:** static address, no default route |
| 6 | `ip addr` | same as row 1 | `ens33` UP, `192.168.100.130/24` but no `dynamic` | address kept but now static: the configuration was changed |
| 7 | `ip route` | `default via ...` | only `192.168.100.0/24 dev ens33 proto kernel scope link` | **the default route is gone;** the machine knows only its own subnet |
| 8 | `ping -c 3 192.168.100.2` | replies from the gateway | `Destination Host Unreachable`, 100% loss | gateway does not answer; cause not clear yet, check ARP |
| 9 | `ping -c 3 8.8.8.8` | replies | `ping: connect: Network is unreachable` | kernel has no route out; consistent with row 7 (different error from packet loss: nothing is even sent) |
| 10 | `ping -c 3 google.com` | replies | `Temporary failure in name resolution` | looks like a DNS problem but DNS (8.8.8.8) is unreachable because there is no route: a consequence, not the cause |
| 11 | `ip neigh` | gateway entry REACHABLE | `192.168.100.2 FAILED`, `8.8.8.8 FAILED`, `192.168.100.1 lladdr 00:50:56:c0:00:08 REACHABLE` | gateway .2 does not answer ARP, which explains row 8. The `8.8.8.8` entry is probably from the DNS resolver (not sure) |
| 12 | `cat /etc/resolv.conf` | DNS server address | `nameserver 127.0.0.53` | local systemd-resolved stub, normal; real servers are shown by `resolvectl` |
| 13 | `sudo ip route add default via 192.168.100.2` then `ip route` | default route appears | `default via 192.168.100.2 dev ens33` added | temporary fix (kernel memory only, will not survive a reboot) |
| 14 | `ping -c 3 8.8.8.8` | replies | `Destination Host Unreachable`, 100% loss | **dead end:** I thought the missing default route was the only problem. The error changed from "Network is unreachable" to "Host Unreachable": the route exists now, but the gateway still does not answer ARP. A second problem |
| 15 | `resolvectl status` | DNS servers | `Current DNS Server: 8.8.8.8`, default route yes | DNS is configured correctly; it is only unreachable |
| 16 | `ping -c 3 192.168.100.2` and `ip neigh` | gateway answers | `Destination Host Unreachable`; `192.168.100.2 FAILED` | nothing more to fix inside the VM; the cause is outside, check the host |
| 17 | host: VMware Virtual Network Editor, VMnet8, NAT Settings | gateway IP 192.168.100.2 | Gateway IP `192.168.100.2` | VMware network settings are correct; hypothesis "wrong gateway" ruled out |
| 18 | host: `services.msc`, VMware NAT Service | Running | Running | service is running; checked the adapter and restarted/reconnected next |
| 19 | host: VM Settings, Network Adapter | type NAT | NAT | adapter type correct; hypothesis "wrong adapter type" ruled out |
| 20 | action on the host to bring the gateway back | gateway answers | **[FILL IN: exactly what you did, e.g. restarted VMware NAT Service / reconnected the adapter / "do not remember"]** | |
| 21 | `ping -c 3 192.168.100.2` and `ip neigh` | gateway answers, REACHABLE | 3/3 replies, 0.434-0.878 ms; `192.168.100.2 lladdr 00:50:56:f4:6b:63 REACHABLE` | gateway is reachable; layers 1-2 fine. The earlier ARP failure was a fault of the VMware NAT on the host, not of the VM configuration (exact trigger unknown) |
| 22 | restoring the DHCP config from the backup | `dhcp4: true` back in netplan | **[FILL IN: the command(s) you ran, e.g. `sudo cp ~/netplan-backup.yaml /etc/netplan/00-installer-config.yaml` and `sudo netplan apply`]** | |
| 23 | `ip route`, `ping -c 3 8.8.8.8`, `ping -c 3 google.com` | default route and replies | `default via 192.168.100.2 dev ens33 proto dhcp src 192.168.100.130 metric 100`; 8.8.8.8 3/3 (114-207 ms); google.com resolved to 142.251.20.113, 3/3 | internet and DNS work. The route is now `proto dhcp`, so it comes from DHCP and not from my manual `ip route add`: the config is back to DHCP |
| 24 | `sudo cat /etc/netplan/00-installer-config.yaml` and `ip addr show ens33` | `dhcp4: true`, address `dynamic` | `dhcp4: true`, `dhcp6: true`; `192.168.100.130/24 ... dynamic`, lease 1726 s | **root cause fixed permanently:** the persistent configuration is the original, correct one; it lives in the netplan file, so it survives a reboot |
| 25 | `sudo reboot`, then `ip route`, `ping -c 3 8.8.8.8`, `ping -c 3 google.com` (saved with `tee` to `~/after-reboot.txt`) | everything still works | default via 192.168.100.2 proto dhcp; 8.8.8.8 3/3 (122-126 ms); google.com 3/3 (135-156 ms) | **the fix survived a reboot.** Evidence: `evidence/linux-after-reboot.txt` |
 
## Summary
 
- Fault I introduced: static IP configuration in netplan without a default route (no gateway).
- Separate, unplanned problem: the gateway 192.168.100.2 did not answer ARP; caused by the VMware NAT on the host, cleared by the host-side action in row 20.
- Permanent state: original DHCP netplan configuration.
