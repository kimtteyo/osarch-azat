# Ticket 3 — Network fault diagnosis
 
**Author:** Azat Zhansaya
**Folder:** `tickets/ticket3-network-fault/`
 
## 1. What was asked
 
> From: Madina S. (Accounts)
> Subject: internet not working on the new machines
>
> The intern cannot open the shared folder and says the internet is
> broken. I checked on my machine and everything is fine. Both new
> computers have the problem. It was working on Friday. Please fix
> today, we have reporting.
 
Task from the brief: find and fix a network fault on one Linux and one Windows virtual machine using the command line only (bash on Linux, CMD on Windows), and deliver a four-column transcript (command, expected, got, concluded) for each, with dead ends included.
 
## 2. What was actually needed
 
### Note on the test environment
 
Both virtual machines I used were healthy: they had no network fault when I started. In this course we break and fix our own machines, so **I introduced one fault on each machine myself**, after taking a VMware snapshot named `healthy` of each. I then diagnosed the faults layer by layer, as if I did not know the cause.
 
- **Linux (Ubuntu, `lab01`):** I replaced the DHCP netplan configuration with a static address and **no default route** (no gateway).
- **Windows:** I set a **non-existent DNS server** (`192.168.100.250`) on adapter `Ethernet0`.
 
The first rows of each transcript (before the fault) are a baseline of the healthy machine and are marked "before the fault". The Linux VM was accessed from the host over SSH; every command still ran in bash on the VM. The Windows commands were typed in CMD (run as administrator) inside the VM.
 
### Where the request is inaccurate
 
- **The subject and the body describe different problems.** The subject says "internet not working", but the body says the intern "cannot open the shared folder". A shared folder lives on a machine inside the office network and does not need the internet. These are two separate symptoms, so I test the local network and the internet separately.
- **"Everything is fine on my machine"** tells me the file server and the office network work. The fault is on the new machines, not on the server.
- **"Both new computers have the problem"** suggests a common cause, but the machines run different operating systems, so the faults may differ. I did not assume one fix works for both.
- **"It was working on Friday"** means something changed since then, so I looked at configuration files and the state of the machine for recent changes.
 
### What the request left out
 
- The exact path of the shared folder (name or IP address, e.g. `\\server\share`).
- The exact error message the intern sees.
- What changed on Friday (update, move, new settings).
- Whether anything else works (websites, email), and whether the problem is by name only or by IP address too.
 
### What I would have asked the requester
 
1. What is the exact path of the folder, and what error appears?
2. What was done to these computers on Friday?
3. Can the intern open any website?
 
### What I assumed instead of an answer
 
- The file server works, because the requester can open the folder.
- The fault is in the network settings of the two new machines, not in the office network.
- Each machine has its own independent fault, so I diagnosed them separately.
- "Fix today" means the fix must **survive a reboot**, not only work until the next restart.
- No shared folder was available in my lab network, so I could only test connectivity and name resolution (see section 5).
 
## 3. What I did
 
Method: go **bottom-up through the layers** — interface and address, then routes, then the gateway, then the internet by IP address, then DNS — and write a row in the transcript after every command. Full tables are in `transcript-linux.md` and `transcript-windows.md`.
 
### 3.1 Linux (bash)
 
**Baseline (healthy):** `ip addr` showed `ens33` UP with `192.168.100.130/24` (dynamic). `ip route` showed `default via 192.168.100.2 proto dhcp`. My first guess that the gateway was `.1` was wrong; it is `.2`.
 
**Introducing the fault.** Backup of the original config, then a static configuration without `routes`:
 
```bash
sudo cp /etc/netplan/00-installer-config.yaml ~/netplan-backup.yaml
sudo tee /etc/netplan/00-installer-config.yaml > /dev/null << 'EOF'
network:
  ethernets:
    ens33:
      dhcp4: false
      dhcp6: false
      addresses:
        - 192.168.100.130/24
      nameservers:
        addresses:
          - 8.8.8.8
      match:
        macaddress: 00:0c:29:e4:0a:4c
      set-name: ens33
  version: 2
EOF
sudo netplan apply
```
 
My first attempt at editing the file in `nano` over SSH failed with `Invalid YAML: inconsistent indentation` (line 21, `match:`). `netplan apply` refused the file, so the network stayed up. Writing the whole file with `tee` fixed it.
 
**Diagnosis** (commands and results are in the transcript):
 
```bash
ip addr          # address now static (no "dynamic"), interface still UP
ip route         # only 192.168.100.0/24 — the default route is gone
ping -c 3 192.168.100.2   # Destination Host Unreachable
ping -c 3 8.8.8.8         # Network is unreachable
ping -c 3 google.com      # Temporary failure in name resolution
ip neigh                  # 192.168.100.2 FAILED, 192.168.100.1 REACHABLE
cat /etc/resolv.conf      # 127.0.0.53 (systemd-resolved stub, normal)
resolvectl status         # DNS server 8.8.8.8 configured correctly
```
 
Reading: `Network is unreachable` on `8.8.8.8` means the kernel has no route, which matches the missing default route. The DNS error on `google.com` is a consequence, not the cause.
 
**Temporary fix, and a dead end:**
 
```bash
sudo ip route add default via 192.168.100.2
ping -c 3 8.8.8.8
```
 
I expected this to restore connectivity. It did not: the error changed from `Network is unreachable` to `Destination Host Unreachable`. The route now existed, but the gateway `192.168.100.2` did not answer ARP at all. That was a **second problem**, outside the VM. I checked on the host:
 
- VMware **NAT Service** in `services.msc`: status Running.
- Virtual Network Editor, VMnet8, NAT Settings: Gateway IP `192.168.100.2` — correct, so "wrong gateway" was ruled out.
- VM settings, Network Adapter: type NAT — correct.
- **What I did to bring the gateway back:** `[FILL IN: e.g. restarted VMware NAT Service / reconnected the adapter — write exactly what you did, or "I do not remember exactly"]`
 
After that the gateway answered (`3/3`, 0.4–0.9 ms, `192.168.100.2 lladdr 00:50:56:f4:6b:63 REACHABLE`). I conclude the unreachable gateway was a transient failure of the VMware NAT on the host, not a configuration fault inside the VM; I could not determine its exact trigger.
 
**Permanent fix.** The final state of `/etc/netplan/00-installer-config.yaml` is the original (`dhcp4: true`, `dhcp6: true`), restored from the backup. `ip route` shows `default via 192.168.100.2 proto dhcp` (learned from DHCP, not my manual `ip route add`), and `ip addr` shows the address as `dynamic` again. Because this lives in the netplan file and not in kernel memory, it survives a reboot.
 
```bash
sudo reboot
# after reboot:
ip route
ping -c 3 8.8.8.8
ping -c 3 google.com
```
 
All three succeeded after the reboot (8.8.8.8: 3/3, 122–126 ms; google.com resolved and answered 3/3).
 
### 3.2 Windows (CMD)
 
**Baseline (healthy):**
 
```cmd
ipconfig /all
route print
ping 8.8.8.8
ping google.com
```
 
Adapter `Ethernet0`, `192.168.100.142/24`, DHCP enabled, gateway and DNS server `192.168.100.2`, default route `0.0.0.0 0.0.0.0 192.168.100.2`, no persistent routes, both pings 4/4.
 
**Introducing the fault:**
 
```cmd
netsh interface ip set dns name="Ethernet0" static 192.168.100.250
```
 
Windows replied "The configured DNS server is incorrect or does not exist" but applied the setting. `ipconfig /all` then showed `DNS Servers : 192.168.100.250` while address, gateway and `DHCP Enabled : Yes` were unchanged.
 
**Diagnosis:**
 
```cmd
ping 192.168.100.2        & 4/4, <1 ms: gateway reachable
ping 8.8.8.8              & 4/4: routing and internet by IP work
ping google.com           & "could not find host": name resolution fails
nslookup google.com       & timeouts against 192.168.100.250
nslookup google.com 192.168.100.2   & answers: gateway DNS works
nslookup google.com 8.8.8.8         & answers: public DNS works
```
 
Reading: layers 1–4 are fine; only the configured DNS server `192.168.100.250` is dead. Note: `Server: UnKnown` appeared for the working server `.2` as well (no reverse record), so it is **not** evidence of a fault by itself; the series of `DNS request timed out` is. Also, one `nslookup` command was typed twice by mistake and ran as `google.comnslookup google.com` (typo; it still executed).
 
**Fix (persistent, written to the system configuration):**
 
```cmd
netsh interface ip set dns name="Ethernet0" dhcp
ipconfig /flushdns
ipconfig /all
ping google.com
nslookup google.com
```
 
DNS returned to `192.168.100.2` and `google.com` answered 4/4.
 
**Reboot check:**
 
```cmd
shutdown /r /t 0
ipconfig /all > %USERPROFILE%\after-reboot.txt
ping google.com >> %USERPROFILE%\after-reboot.txt
type %USERPROFILE%\after-reboot.txt
```
 
After the reboot `DNS Servers` was still `192.168.100.2` and `ping google.com` answered 4/4. The address changed from `.142` to `.141` because DHCP issued a new lease; this does not affect the fix.
 
### 3.3 Which shell made the search easier
 
`[FILL IN in your own words — one short paragraph.]` Material from my work: in bash, `ip neigh` showed immediately that the gateway failed at the ARP level (`FAILED`) while another neighbour was `REACHABLE`, and `resolvectl status` showed the DNS configuration clearly. In CMD, `nslookup google.com <server>` let me test each DNS server separately, which proved that only `192.168.100.250` was bad. On Windows I found nothing as direct as `ip neigh` for the ARP level, so for a routing or link fault I found bash faster; for a DNS fault the two were equal.
 
### 3.4 Plain explanation for the requester
 
See `explanation.md` (three sentences, non-technical).
 
## 4. Evidence
 
| File | What it proves |
|---|---|
| `transcript-linux.md` | Full layer-by-layer diagnosis of the Linux machine, with dead ends |
| `transcript-windows.md` | Full diagnosis of the Windows machine |
| `explanation.md` | Three-sentence explanation of the fault for a non-technical reader |
| `evidence/linux-after-reboot.txt` | Linux: default route and internet/DNS work after a reboot, so the fix is permanent |
| `evidence/netplan-original.yaml` | The original DHCP netplan configuration that was restored |
| `evidence/windows-after-reboot.txt` | Windows: DNS server is `192.168.100.2` and `ping google.com` works after a reboot |
 
## 5. What I would do differently
 
- Check the **host** (VMware NAT service and virtual network settings) before suspecting the VM configuration. I lost time on the Linux machine because the gateway did not answer for a reason outside the VM, and my first temporary fix (`ip route add`) was incomplete because I assumed the missing route was the only problem.
- Edit YAML over SSH with `tee` from the start instead of pasting into `nano`; the indentation error cost me a retry.
- Check which machine a terminal belongs to before running `scp`. I ran it inside the VM instead of on the host, and used a Windows path (`.\evidence\...`) on Linux, which created a wrongly named file. I also had to fix file ownership because I made the backup with `sudo`.
- Take clean, un-typo'd transcripts as I go. One `nslookup` command ran as `google.comnslookup google.com`, and I wrote down my reading of `Server: UnKnown` too early.
- **Limitation:** there was no shared folder in my lab network, so I could not test the original symptom ("cannot open the shared folder") directly. I only verified connectivity and name resolution. With a real SMB share I would also test `smbclient -L //<server> -N` on Linux and `net view \\<server>` on Windows.
