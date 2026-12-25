# Labs 11 + 12: one tool, two shells, one new employee

## How to run it

| # | Entry | bash | PowerShell |
|---|---|---|---|
| 1 | Disk usage | `./tool.sh disk` | `.\tool.ps1 -Action Disk` |
| 2 | Who is logged on | `./tool.sh users` | `.\tool.ps1 -Action Users` |
| 3 | Account and groups | `./tool.sh check dabenova` | `.\tool.ps1 -Action Check -UserName dabenova` |
| 4 | Onboarding | `sudo ./tool.sh newuser dabenova` | `.\tool.ps1 -Action NewUser -UserName dabenova` (Administrator) |

## End state

| Item | Linux | Windows | Why |
|---|---|---|---|
| Account | dabenova | dabenova | A personal account, so actions can be traced to one person |
| Groups | dabenova + staff | Users + staff | Own group / Users: normal sign-in and own files. staff: access to resources shared by employees |
| Administrator rights | not in sudo | not in Administrators | Daily work does not need them (least privilege) |
| Home directory | /home/dabenova, mode 750 | created at first logon | Other users cannot read the employee's files |
| Password | set at onboarding, changed at first login | the same | Only the employee knows the final password |

## Which shell was easier

- **Disk:** bash. `df -h` is already readable; in PowerShell I had to convert bytes to GB myself.
- **Users:** about the same. `who` and `quser` are one command each, but `quser` is missing on some Windows editions.
- **Check:** bash. `id` prints the groups on one line; in PowerShell I had to read them out of `net user`.
- **Onboarding:** bash. `useradd -G staff` creates the account and adds the group at once; PowerShell needed separate cmdlets and an Administrator check written by hand.

## What did not work the first time

- TODO: write what really failed on your machines.

Note: ValidateSet is applied inside tool.ps1 rather than in param(), because a failure in param() cannot return exit code 2 or a one-line message.
