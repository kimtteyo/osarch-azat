# Review of Ticket 3 README — reviewer: Ayaulym Amangeldi

**Scope:** I followed section 3 of Azat Zhansaya's README on my own virtual machines to check that her fixes work on a machine that is not hers. **Overall: both fixes worked.**

- **Reviewer:** Ayaulym Amangeldi, CYB26-1
- **Date:** 14.12.2026
- **My machines:** Windows 11 (`DESKTOP-SGCK69I`) and Ubuntu 26.04 Server (`lab01`), VMware NAT, network 192.168.245.0/24 — a different machine and network from the author's (192.168.100.0/24)
- Before starting I took a snapshot of both VMs. On Linux I connected over SSH from PowerShell, as the author did; every command ran in bash on the VM and the session was recorded with `script`.

## What I did

### Windows (CMD as administrator)

1. **Fault** — the README's command: `netsh interface ip set dns name="Ethernet0" static 192.168.100.250`. Windows answered "The configured DNS server is incorrect or does not exist", exactly as described in the README.
2. **Checked it was broken** — `ping google.com` → `could not find host`.
3. **Fix** — the README's two commands: `netsh interface ip set dns name="Ethernet0" dhcp` and `ipconfig /flushdns`.
4. **Checked** — DNS back to `192.168.245.2`, `ping google.com` 4/4, `nslookup` answered with no timeouts.
5. **Rebooted** — booted at 13:26 (after the fix at 13:20); DNS still `192.168.245.2`, ping 4/4.

**Result:** worked exactly as written. I didn't have to guess anything.

### Linux (bash)

1. **Backup first** — I copied my netplan file (`00-installer-config.yaml`, the same name as in the README) before touching it.
2. **Fault** — the README's `sudo tee … << 'EOT'` static config without `routes`, with my own address and MAC, then `sudo netplan apply`. The SSH session stayed connected.
3. **Checked it was broken** — `ip route` had no `default` line, `ping 8.8.8.8` → `Network is unreachable`, `ping google.com` → `Temporary failure in name resolution`. The same symptoms as in the README.
4. **Temporary step** — `sudo ip route add default via 192.168.245.2` (my gateway). The internet came back straight away, 3/3.
5. **Permanent fix** — the README does not show the command for this step, so I restored my backup: `sudo cp ~/netplan-backup.yaml /etc/netplan/00-installer-config.yaml` and `sudo netplan apply`. After that: `dhcp4: true`, the address was `dynamic`, the route was `proto dhcp`, google.com 3/3.
6. **Rebooted** — booted at 08:17 (after the fix at 08:16); route still `proto dhcp`, 8.8.8.8 and google.com 3/3.

**Result:** the fault and the temporary step worked exactly as written, and the permanent fix worked too, but only because I had my own backup.

Worth noting: my gateway answered right away, so I did not get the author's "gateway unreachable" dead end. This supports her conclusion that it was a VMware NAT problem on her host, not part of the fault.

## What I liked

- **Section 2 is strong.** It notices that the subject and the body of Madina's email describe different problems, and explains why a shared folder needs name lookup but not the internet.
- **It is honest** about breaking the machines herself and about the steps she did not write down, which makes the report easy to trust.
- **Decisions are explained, not just listed** — why not 8.8.8.8, why not a hard-coded gateway, why `ip route add` is only a test.
- **The NAT dead end is a real one**, and the README shows how she worked through it on the host.
- **A baseline before the fault** made the before/after very easy to follow.

## Suggestion

In section 3.1, add the backup and restore commands, so another person can finish the Linux part from the README alone:

```bash
sudo cp /etc/netplan/00-installer-config.yaml ~/netplan-backup.yaml     # before the fault
sudo cp ~/netplan-backup.yaml /etc/netplan/00-installer-config.yaml     # to restore
sudo netplan apply
```

Also a short note that the address, gateway and MAC in the YAML need to be changed to the reader's own.

## Small improvements

1. **The comments in the Windows diagnosis block use `&`** (`ping 8.8.8.8   & 4/4: …`). In CMD `&` runs the next command, so if someone copies that line, CMD will try to run "4/4: …" and show an error. Putting the result on a separate line or after `REM` would avoid this.
2. **The Linux YAML has the author's own MAC and address** (`00:0c:29:e4:0a:4c`, `192.168.100.130`). A note next to it saying "replace with your own" would save the next reader a step.
3. **Evidence file names are not fully consistent:** most files are numbered (`linux-01-…`, `windows-02-…`), but `linux-after-reboot.txt`, `windows-after-reboot.txt` and `netplan-original.yaml` are not. Numbering them too would keep the order clear.
4. **Evidence was copied from the terminal by hand.** Saving output directly with `| tee file` or recording the session with `script` would show more clearly that nothing was edited afterwards.
5. **The host-side fix for the NAT problem is not recorded.** The README is honest about it, but writing down the time of each host check (VMware NAT service, Virtual Network Editor) would make the dead end easier to follow.

## Evidence
 
**Windows** (VM clock, UTC+6)
- [win-00-my-machine.txt](../../evidence/review-evidence/win-00-my-machine.txt) - the test ran on my machine: `DESKTOP-SGCK69I`, 192.168.245.130
- [win-01-broken.txt](../../evidence/review-evidence/win-01-broken.txt) - after the README's fault command, names do not resolve
- [win-02-fixed.txt](../../evidence/review-evidence/win-02-fixed.txt) - after the README's fix: DNS 192.168.245.2, ping and nslookup work
- [win-03-history.txt](../../evidence/review-evidence/win-03-history.txt) - every command I typed before the reboot
- [win-04-after-reboot.txt](../../evidence/review-evidence/win-04-after-reboot.txt) - rebooted at 13:26, after the fix, and it still works
- [win-05-console.txt](../../evidence/review-evidence/win-05-console.txt) - the full CMD window with timestamps
 
**Linux** (VM clock, UTC)
- [session.log](../evidence/review-evidence/session.log) - the full recorded session, before and after the reboot
- [linux-00-my-machine.txt](../evidence/review-evidence/linux-00-my-machine.txt) - the test ran on my machine: `lab01`, 192.168.245.129
- [linux-01-netplan-original.txt](../evidence/review-evidence/linux-01-netplan-original.txt) - my netplan file before the fault
- [linux-02-broken.txt](../evidence/review-evidence/linux-02-broken.txt) - after the README's fault: no default route, `Network is unreachable`
- [linux-03-temporary-fix.txt](../evidence/review-evidence/linux-03-temporary-fix.txt) - the README's `ip route add` brings the internet back
- [linux-04-fixed.txt](../evidence/review-evidence/linux-04-fixed.txt) - after restoring netplan: DHCP address and route, google.com works
- [linux-05-after-reboot.txt](../evidence/review-evidence/linux-05-after-reboot.txt) - rebooted at 08:17, after the fix, and it still works
