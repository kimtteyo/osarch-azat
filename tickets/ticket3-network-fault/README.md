# Ticket 3 — The intern cannot see the shared folder
 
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
 
Task from the brief: find and fix a network fault on one Linux and one Windows virtual machine using the command line only (bash on Linux, CMD on Windows), and deliver a four-column transcript (command, expected, got, concluded) for each machine, with dead ends included.
 
## 2. What was actually needed
 
### Note on the test environment
 
Both virtual machines I used were healthy at the start: no network fault was handed to me. On this course students break and fix their own machines, so **I introduced one fault on each machine myself**, after taking a VMware snapshot named `healthy` of each, and then diagnosed it layer by layer as if I did not know the cause. This means I knew what I had broken; the transcripts record what I actually typed and what the machines actually returned, not a shortcut to the answer.
 
- **Linux (Ubuntu, `lab01`):** I replaced the DHCP netplan configuration with a static address and **no default route** (no gateway).
- **Windows:** I set a **non-existent DNS server** (`192.168.100.250`) on adapter `Ethernet0`.
 
The first rows of each transcript are a baseline of the healthy machine and are marked "before the fault". The Linux VM was accessed from the host over SSH; every command still ran in bash on the VM. The Windows commands were typed in CMD (run as administrator) inside the VM.
 
### Where the request is inaccurate
 
- **The subject and the body describe different problems.** The subject says "internet not working", but the body says the intern "cannot open the shared folder". A shared folder lives on a machine inside the office network and does not need the internet, but it does need the machine to find the server by name. So these are separate symptoms and I test the local network, the internet by IP address, and name resolution separately.
- **"Everything is fine on my machine"** tells me the file server and the office network work. The fault is on the new machines, not on the server.
- **"Both new computers have the problem"** suggests one shared cause, but the machines run different operating systems, so the faults may differ. I did not assume one fix works for both.
- **"It was working on Friday"** means something changed since then: a setting, not hardware. So I looked at configuration and at where it is stored.
 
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
- There was no shared folder in my lab network, so I used connectivity by IP address and name resolution (`google.com`) as stand-ins for "the network works" and "names resolve". The shared folder itself was not tested (see section 5).
 
## 3. What I did
 
Method: go **bottom-up through the layers**: interface and address, then routes, then the gateway, then the internet by IP address, then DNS. After every command I wrote a row in the transcript with what I expected, what I got and what I concluded. Full tables: [transcript-linux.md](transcript-linux.md) and [transcript-windows.md](transcript-windows.md).
 
### 3.1 Linux (bash)
 
**Baseline (healthy):** `ip addr` showed `ens33` UP with `192.168.100.130/24` (dynamic). `ip route` showed `default via 192.168.100.2 proto dhcp`. My first guess that the gateway was `.1` was wrong; it is `.2`.
 
**Introducing the fault.** Backup of the original config, then a static configuration without `routes`:
 
```bash
sudo cp /etc/netplan/00-installer-config.yaml ~/netplan-backup.yaml
sudo tee /etc/netplan/00-installer-config.yaml > /dev/null << 'EOT'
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
EOT
sudo netplan apply
```
 
My first attempt, editing the file in `nano` over SSH, failed with `Invalid YAML: inconsistent indentation` (line 21, `match:`). Netplan refused the file, so the network stayed up. Writing the whole file with `tee` fixed it.
 
**Use your own values.** The file name, interface (`ens33`), address (`192.168.100.130/24`) and MAC address in the YAML above are from my machine. Replace them with yours (`ls /etc/netplan/`, `ip addr`, `ip route`) before running anything.
 
**Backup and restore.** Make the copy *before* the fault, and use it to restore the original configuration afterwards:
 
```bash
sudo cp /etc/netplan/00-installer-config.yaml ~/netplan-backup.yaml     # before the fault
sudo cp ~/netplan-backup.yaml /etc/netplan/00-installer-config.yaml     # to restore
sudo netplan apply
```
 
**Diagnosis** (rows 6-16 of the transcript):
 
```bash
ip addr                   # address now static (no "dynamic"), interface still UP
ip route                  # only 192.168.100.0/24: the default route is gone
ping -c 3 192.168.100.2   # Destination Host Unreachable
ping -c 3 8.8.8.8         # Network is unreachable
ping -c 3 google.com      # Temporary failure in name resolution
ip neigh                  # 192.168.100.2 FAILED, 192.168.100.1 REACHABLE
cat /etc/resolv.conf      # 127.0.0.53 (systemd-resolved stub, normal)
resolvectl status         # DNS server 8.8.8.8 configured correctly
```
 
Reading: `Network is unreachable` on `8.8.8.8` means the kernel has no route, which matches the missing default route. The DNS error on `google.com` is a consequence of that, not the cause.
 
**Temporary fix and a dead end:**
 
```bash
sudo ip route add default via 192.168.100.2
ping -c 3 8.8.8.8
```
 
I expected this to restore connectivity. It did not: the error changed from `Network is unreachable` to `Destination Host Unreachable`. The route now existed, but the gateway `192.168.100.2` did not answer ARP at all. That was a **second problem**, outside the VM. I checked on the host:
 
- VMware **NAT Service** in `services.msc`: status Running.
- Virtual Network Editor, VMnet8, NAT Settings: Gateway IP `192.168.100.2`, correct, so "wrong gateway" was ruled out.
- VM settings, Network Adapter: type NAT, correct.
 
After these checks the gateway answered (3/3, 0.434-0.878 ms, `192.168.100.2 lladdr 00:50:56:f4:6b:63 REACHABLE`). I did not note which of the checks cleared it, so I cannot name the exact trigger. My conclusion is that the unreachable gateway was a transient failure of the VMware NAT on the host, not a configuration fault inside the VM.
 
**Permanent state.** When I checked afterwards, the route was `default via 192.168.100.2 proto dhcp` (learned from DHCP, not my manual `ip route add`), the address was `dynamic` again, and `/etc/netplan/00-installer-config.yaml` was identical to the original (`dhcp4: true`, `dhcp6: true`). Because the configuration lives in the netplan file and not in kernel memory, it survives a reboot, and I proved it:
 
```bash
sudo reboot
# after the reboot:
ip route
ping -c 3 8.8.8.8
ping -c 3 google.com
```
 
All three succeeded after the reboot (8.8.8.8: 3/3, 122-126 ms; google.com resolved and answered 3/3).
 
**Decisions and alternatives (Linux):**
 
- *Permanent state = original DHCP configuration, not a hand-written `routes:` block.* Alternative: keep the static address and add `routes: - to: default via: 192.168.100.2`. That also survives a reboot, but it hard-codes the gateway and address, and breaks again if the network changes. DHCP keeps the machine configured the same way as the rest of the office.
- *`ip route add` was used only as a test.* It proves the missing route is a cause, but it lives in kernel memory and is lost on reboot, so it is not a fix.
- *Used `netplan apply`, not a reboot, to test configuration changes.* Alternative: `netplan try`, which rolls back automatically if connectivity is lost. With a working console on the VM, `apply` was acceptable, but `try` is safer on a remote machine.
- *Wrote the YAML with `tee` instead of editing in `nano`.* Pasting into nano over SSH broke the indentation; `tee` writes the file exactly as given.
 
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
 
**Diagnosis** (rows 6-12 of the transcript):
 
```cmd
REM gateway reachable (4/4, <1 ms)
ping 192.168.100.2
REM routing and internet by IP work (4/4)
ping 8.8.8.8
REM names do not resolve: "could not find host"
ping google.com
REM timeouts against 192.168.100.250
nslookup google.com
REM answers: gateway DNS works
nslookup google.com 192.168.100.2
REM answers: public DNS works
nslookup google.com 8.8.8.8
```
 
Reading: layers 1-4 are fine; only the configured DNS server `192.168.100.250` is dead. Note: `Server: UnKnown` appeared for the working server `.2` as well (no reverse record), so it is not evidence of a fault by itself; the series of `DNS request timed out` is. One `nslookup` command was typed twice by mistake and ran as `google.comnslookup google.com`; it still executed. The Windows search was direct and had no real dead end; the dead ends of this ticket are on Linux.
 
**Fix:**
 
```cmd
netsh interface ip set dns name="Ethernet0" dhcp
ipconfig /flushdns
ipconfig /all
ping google.com
nslookup google.com
```
 
DNS returned to `192.168.100.2` and `google.com` answered 4/4. Then I rebooted (`shutdown /r /t 0`) and checked again: `DNS Servers` was still `192.168.100.2` and `ping google.com` answered 4/4. The address changed from `.142` to `.141` because DHCP issued a new lease; this does not affect the fix.
 
**Decisions and alternatives (Windows):**
 
- *Returned DNS to DHCP instead of typing a server by hand.* Alternative 1: a manual `8.8.8.8` works but does not know internal names such as the file server. Alternative 2: a manual `192.168.100.2` works today but breaks again if the network or DHCP settings change. DHCP keeps the machine identical to the others in the office.
- *Used `netsh`, which writes to the system configuration,* instead of changing the setting in a graphical window, because the task requires CMD and because it is repeatable as a command.
- *Tested each DNS server separately with `nslookup google.com <server>`* before changing anything, so the fix was based on proof that only `192.168.100.250` was bad, not on a guess.
 
### 3.3 Which shell made the search easier
 
For the **routing/link** part, bash was easier: `ip neigh` showed immediately that the gateway failed at the ARP level (`FAILED`) while another neighbour was `REACHABLE`, and `resolvectl status` showed the DNS configuration clearly; I found nothing as direct in CMD. For the **DNS** part, CMD was just as good: `ipconfig /all` put address, gateway and DNS server on one screen, and `nslookup google.com <server>` let me test each DNS server separately. On Linux the same information is spread over `ip route`, `/etc/resolv.conf` and `resolvectl status`. Bash also made saving output easy with `| tee file`. The hardest part in both shells was reading long outputs and avoiding typing mistakes.
 
### 3.4 Plain explanation for the requester
 
See [explanation.md](explanation.md) (three sentences, non-technical).
 
### 3.5 Reproduction by another person
 
Ayaulym Amangeldi (CYB26-1) followed section 3 of this README on her own virtual machines on 14.12.2026: Windows 11 and Ubuntu 26.04 Server, VMware NAT, network 192.168.245.0/24 (mine is 192.168.100.0/24). On both machines the fault appeared as described and the fix survived a reboot. Her review and her command outputs are in [review/feedback-from-amangeldi.md](review/feedback-from-amangeldi.md).
 
Her review found gaps that I corrected in this README:
 
- The Linux permanent fix had no command, so she had to use her own backup. I added the backup and restore commands (section 3.1).
- My address, MAC address and file name in the YAML are mine; I added a note to replace them with the reader's own values (section 3.1).
- The `&` in the Windows diagnosis comments would make CMD run the comment text as a command. I replaced them with `REM` lines (section 3.2).
- Evidence file names were numbered inconsistently. I renamed them (`linux-00-netplan-original.yaml`, `linux-10-after-reboot.txt`, `windows-06-after-reboot.txt`).
 
Two of her suggestions I did **not** apply: saving all outputs with `tee` or `script` (my outputs were copied from the terminal by hand, which I now state openly), and recording the time of each host check for the VMware problem (I did not note the times while working and will not reconstruct them from memory).
 
## 4. Evidence
 
Independent reproduction by another student: see [tickets/ticket3-network-fault/feedback-by-ayaulym.md](tickets/ticket3-network-fault/feedback-by-ayaulym.md).
 
Outputs were copied from the terminals as I worked. All files are in `evidence/`.
 
**Linux**
 
| File | What it proves |
|---|---|
| `linux-01-baseline-route.txt` | Healthy machine: default route via 192.168.100.2 from DHCP |
| `linux-00-netplan-original.yaml` | The original DHCP configuration (as shown by `sudo cat` before the change) |
| `linux-02-netplan-yaml-error.txt` | My indentation mistake while introducing the fault; netplan refused the file |
| `linux-03-after-fault-diagnosis.txt` | After the fault: no default route, `Network is unreachable`, DNS error as a consequence |
| `linux-04-neighbours-and-resolver.txt` | Gateway FAILED at ARP level; resolver is the normal local stub |
| `linux-05-temporary-route-dead-end.txt` | The dead end: manual route added, gateway still unreachable; DNS configured correctly |
| `linux-06-gateway-still-unreachable.txt` | Confirms the cause was outside the VM configuration |
| `linux-07-gateway-reachable-again.txt` | Gateway answers and is REACHABLE after the host-side checks |
| `linux-08-internet-and-dns-working.txt` | Default route from DHCP; internet by IP and by name work |
| `linux-09-netplan-restored.txt` | The persistent configuration is the original; address is dynamic again |
| `linux-10-after-reboot.txt` | The fix survived a reboot |
 
**Windows**
 
| File | What it proves |
|---|---|
| `windows-01-baseline.txt` | Healthy machine: DHCP, gateway and DNS `192.168.100.2`, internet and names work |
| `windows-02-fault-applied.txt` | The fault: DNS set to 192.168.100.250, everything else unchanged |
| `windows-03-ping-diagnosis.txt` | Gateway and internet by IP work; names do not resolve |
| `windows-04-nslookup.txt` | The configured DNS server times out; other DNS servers answer: only the setting is wrong |
| `windows-05-fix-and-verify.txt` | After `netsh ... dhcp` DNS is `192.168.100.2` and names resolve |
| `windows-06-after-reboot.txt` | The fix survived a reboot |
 
## 5. What I would do differently
 
- **Check the host first** (VMware NAT service and virtual network settings) before suspecting the VM configuration. On Linux I assumed the missing default route was the only problem, and my first temporary fix (`ip route add`) was incomplete because the gateway was failing for a reason outside the VM.
- **Write down every action, including those on the host.** I did not record which host-side check made the gateway answer again, nor the command that put the original netplan file back, so I can show the resulting state (rows 20-22 of the Linux transcript) but not the exact trigger. Next time I would copy each command into the transcript the moment I run it.
- **Edit YAML over SSH with `tee` from the start** instead of pasting into `nano`; the indentation error cost me a retry.
- **Check which machine a terminal belongs to before running `scp`.** I ran it inside the VM instead of on the host and used a Windows path (`.\evidence\...`) on Linux, which created a wrongly named file; I also had to fix file ownership because I made the backup with `sudo`.
- **Type commands more carefully.** One `nslookup` ran as `google.comnslookup google.com`, and I read `Server: UnKnown` as a sign of a fault before noticing that it also appears for the working server.
- **Test the original symptom.** There was no shared folder in my lab, so I verified connectivity and name resolution only. With a real SMB share I would also run `smbclient -L //<server> -N` on Linux and `net view \\<server>` on Windows to confirm the intern's actual problem is gone.
