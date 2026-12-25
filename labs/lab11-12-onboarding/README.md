# Labs 11 + 12 — One tool, two shells, one new employee

Driver first half: Azat Zhansaya
Machine: Ubuntu VM (lab01) and Windows VM, Windows PowerShell 5.1
Date: 25 December 2026

## How to run it

| # | Entry | bash | PowerShell |
|---|---|---|---|
| 1 | Disk usage | `./tool.sh disk` | `.\tool.ps1 -Action Disk` |
| 2 | Who is logged on | `./tool.sh users` | `.\tool.ps1 -Action Users` |
| 3 | Show one account | `./tool.sh check dabenova` | `.\tool.ps1 -Action Check -UserName dabenova` |
| 4 | Onboard an employee | `sudo ./tool.sh newuser dabenova` | `.\tool.ps1 -Action NewUser -UserName dabenova` (as Administrator) |

Run from `scripts/`. No argument shows the menu. Exit code 2 = bad input, 3 = account already exists.

In `tool.ps1` the entry is checked inside the script, not with `ValidateSet` in `param()`, because that prints a long PowerShell error and does not return exit code 2.

## End state

| Item | Linux | Windows | Why |
|---|---|---|---|
| Account | `dabenova` | `dabenova` | One personal account, so actions can be traced to a person. |
| Groups | own group + `staff` | `Users` + `staff` | Own group: owns her private files. `Users`: log on and run normal programs. `staff`: access to shared staff files. |
| Administrator rights | not in `sudo` | not in `Administrators` | Least privilege: her daily work does not need them. |
| Home directory | `/home/dabenova`, mode 750 | created at first logon | Other users cannot read her files. |
| Password | set by the admin, changed at first login | the same | After the first login only she knows it. |

## What I did

1. Checked the bash script with ShellCheck.

```
shellcheck scripts/tool.sh; echo "exit $?"
exit 0
```

2. Tested bad input in both shells. PowerShell:

```
.\tool.ps1 -Action Dsk; $LASTEXITCODE
tool.ps1: 'Dsk' is not an entry. Use Disk, Users, Check or NewUser.
2
.\tool.ps1 -Action Check -UserName 1x; $LASTEXITCODE
tool.ps1: user name must be 3-16 lowercase letters or digits, got '1x'
2
```

3. Onboarded the employee on Ubuntu: before, create, after, second run. Output is in `session-linux.txt`.

```
./tool.sh check dabenova
sudo ./tool.sh newuser dabenova
./tool.sh check dabenova
sudo ./tool.sh newuser dabenova
```

4. Did the same on Windows.

```
.\tool.ps1 -Action Check -UserName dabenova
account 'dabenova' does not exist
.\tool.ps1 -Action NewUser -UserName dabenova
account 'dabenova' created
.\tool.ps1 -Action Check -UserName dabenova
Local Group Memberships      *staff                *Users
.\tool.ps1 -Action NewUser -UserName dabenova
tool.ps1: account 'dabenova' already exists - nothing changed
```

5. Scheduled entry 1 with cron and with Task Scheduler, then removed both schedules.

```
crontab -l
* * * * * /home/zhansaya/lab11-12-onboarding/scripts/tool.sh disk >> /home/zhansaya/disk.log 2>&1
Get-ScheduledTaskInfo Lab11-Disk
LastTaskResult     : 0
```

## Result

All four entries work in both shells. Bad input gives a useful error and exit code 2. The new account matches the end state on both systems, has no administrator rights, and the second run changes nothing. Both schedules ran at least twice.

## Which shell was easier

1. **Disk usage: bash.** `df -h` already prints readable sizes. In PowerShell the values from `Get-PSDrive` had to be turned into GB.
2. **Who is logged on: PowerShell.** `quser` showed the name, state, idle time and logon time. On my Ubuntu, `who` showed 1000 (my UID) instead of my name.
3. **Check an account: bash.** `id` printed all groups on one line. In PowerShell I had to find them near the end of the `net user` output.
4. **Onboarding: bash.** One `useradd` made the account, home directory and `staff` membership. PowerShell needed a separate command for the account and for each group.

## What did not work the first time

- **Nested folder.** After `scp`, `ls -R` showed the lab folder inside itself. I moved it up with `mv`.
- **No transcript.** `Start-Transcript` failed with "Transcription cannot be started". I ran `Stop-Transcript`, started it again and repeated the session.
- **Errors after pasting.** I had pasted old output back into PowerShell, so it ran as commands. I now paste only the commands.

## Evidence

- [session-linux.txt](evidence/session-linux.txt) — menu, entries 1–3, help, bad input and onboarding work on Ubuntu
- [session-windows.txt](evidence/session-windows.txt) — the same on Windows, with `Get-Help` examples
- [shellcheck.txt](evidence/shellcheck.txt) — `tool.sh` has no ShellCheck warnings
- [scheduled.txt](evidence/scheduled.txt) — both schedules ran at least twice
