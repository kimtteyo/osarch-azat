# Lab 10 — The fleet report

-Pair: no
-Driver first half: Azat Zhansaya
-Machine: DESKTOP-95N90DT (Windows, PowerShell 7)
-Date: 17.12.2026

## How to run it

    pwsh -File .\scripts\Get-FleetReport.ps1

Needs PowerShell 7. Run and tested on Windows. It can be started from any folder.

## What was wrong with the input

`$s = Import-Csv .\input\staff.csv`

| Problem | How I found it | Rows | What the script does |
|---|---|---|---|
| Same EmployeeId twice | `Group-Object` on trimmed, upper-case EmployeeId, Count > 1 | 2 extra rows: E1007, E1015 | Keeps the first |
| Department spelled several ways | `Group-Object Department -CaseSensitive` | E1002 `it`, E1003 `I.T.`, E1004 `Information Technology`, E1006 ` finance `, E1007 `FIN`, E1009 `Human Resources`, E1011 `sales ` | Maps with a lookup table |
| Spaces around values | `-match '^\s\|\s$'` on all values | E1006, E1011 (Department), second E1015 row (FullName) | Trims |
| Capitals in e-mail | `Where-Object Email -cmatch '[A-Z]'` | E1009 | Lower case |
| Empty required field | Filter on empty trimmed value, per field | Arman Dzhaksybekov (EmployeeId), E1017 (Department), E1014 (Hostname) | Flags |
| Date as dd.MM.yyyy | `HireDate -notmatch '^\d{4}-\d{2}-\d{2}$'` | E1003, E1009, E1020 | Converts to yyyy-MM-dd |
| Ambiguous date | Same filter | E1011 `03/04/2023` | Flags |
| Impossible date | `TryParseExact` fails | E1018 `2023-02-30` | Flags |
| No machine report | Hostname not in inventory.csv | E1018, E1019, Arman Dzhaksybekov | Flags |

E1001 had the placeholder CHANGE-ME, replaced with this computer's hostname.

## Rows

| Rows in | Duplicates removed | Rows flagged | Rows OK |
|---|---|---|---|
| 25 | 2 | 6 | 17 |

Check: 25 = 17 + 6 + 2.

## What I did

Listed the input problems (output in evidence/diagnosis.txt), then ran the script from the home folder.

```powershell
$s = Import-Csv .\input\staff.csv
$s | Group-Object { $_.EmployeeId.Trim().ToUpper() } | Where-Object Count -gt 1
$s | Group-Object Department -CaseSensitive
$s | Where-Object Email -cmatch '[A-Z]'
cd $HOME
& 'C:\Users\User\osarch-azat\labs\lab10-pipeline\scripts\Get-FleetReport.ps1'
```

## Result

output/fleet-clean.csv and output/fleet-report.html. Machines with no owner: ALM-OLD-07, ALM-MTG-01.

## What did not work the first time

- I typed the `PS>` prompt as part of a command and was in C:\Windows\System32, so `cd` failed. I moved to the repository folder.
- The script warned "No live value for inventory column 'LastUser'" and 'ReportedAt'. I added both fields to the live object.
- E1001 was flagged "no machine report" because CHANGE-ME was still in staff.csv. I replaced it with the hostname.

## Evidence

- [evidence/run.txt](evidence/run.txt) — the script runs from another folder and the row counts add up
- [evidence/diagnosis.txt](evidence/diagnosis.txt) — the input problems, found without changing the file
