# Lab 9 — The help-system scavenger hunt

Pair: <fill in or delete>
Machine: Windows 11, PowerShell 7.7.1 (pwsh), cmd.exe
Date: 11 December 2026

## What I did

I answered the fifteen questions using only the built-in help (`Get-Command`, `Get-Help`, `Get-Member`, `Get-Alias`, `about_*`). Each answer has the path of commands I ran, dead ends included. Then I redid three of them in CMD with `help` and `/?`.

## Q1
**Answer:** `Stop-Service`; the parameter that stops a service even when other services depend on it is `-Force`.
**Path:** `Get-Command *service*` (Stop-Service is in the list) → `Get-Help Stop-Service -Examples` → `Get-Help Stop-Service -Parameter *` (-Force: forces the cmdlet to stop a service even if that service has dependent services)

## Q2
**Answer:** `Get-Command -Noun Process` (lists Debug-, Get-, Start-, Stop-, Wait-Process)
**Path:** `Get-Command *command*` → `Get-Help Get-Command -Examples` (no example for this) → `Get-Help Get-Command -Parameter *noun*` (-Noun found) → `Get-Help Get-Command -Parameter *Process*` (dead end: Process is a value, not a parameter name) → `Get-Command -Noun Process`

## Q3
**Answer:** `-Recurse` goes into subfolders; `-Depth` limits how many levels deep it goes.
**Path:** `Get-Help Get-ChildItem -Parameter *` (-Recurse: items in the location and all child items; -Depth: number of subdirectory levels in the recursion) → `Get-ChildItem C:\Windows\System32\drivers -Directory` → `Get-ChildItem C:\Windows\System32\drivers -Directory -Recurse -Depth 0` → `Get-ChildItem C:\Windows\System32\drivers -Directory -Recurse -Depth 1` (also lists the children of DriverData and UMDF) → `Get-ChildItem C:\Windows\System32\drivers -Directory -Depth 1` (<what I saw without -Recurse>)

## Q4
**Answer:** `Get-ChildItem -Hidden` shows only hidden items; for hidden files only: `Get-ChildItem -Hidden -File`.
**Path:** `Get-Help Get-ChildItem -Parameter *` (-Hidden: only hidden items; -Force: hidden items together with normal ones) → `Get-ChildItem ~` (no hidden items) → `Get-ChildItem ~ -Force` (normal and hidden together) → `Get-ChildItem ~ -Hidden` → `Get-ChildItem ~ -Attributes Hidden` (same result as -Hidden) → `Get-ChildItem ~ -Hidden -File` (<result: are the junction links gone?>)

## Q5
**Answer:** `?` → `Where-Object`, `%` → `ForEach-Object`, `sort` → `Sort-Object`
**Path:** `Get-Help Get-Alias -Examples` (shows the `alias -> definition` format) → `Get-Alias sort` → `Get-Alias %` → `Get-Alias ?` (returned four rows, because `?` is a single-character wildcard and also matched `%`, `h` and `r`; the row where the name is exactly `?` is the answer)

## Q6
**Answer:** `Get-Content` with `-Tail` (alias `-Last`), e.g. `Get-Content file.txt -Tail 10`
**Path:** `Get-Alias cat` (-> Get-Content) → `Get-Command -Noun Content` → `Get-Help Get-Content -Examples` (Example 2 is -TotalCount, the first lines, the opposite; Example 4 shows -Tail) → `Get-Help Get-Content -Parameter *` (-Tail: lines from the end, alias Last) → `Get-Content ~\README.md -Tail 10` → `Get-Content ~\README.md -Tail 3` → `(Get-Content ~\README.md -Tail 10) | Measure-Object` (Count: 10)

## Q7
**Answer:** `about_Comparison_Operators`; the case-sensitive equality operator is `-ceq`.
**Path:** `Get-Help about_*` (found about_Comparison_Operators) → `Get-Help *comparison*` (opened the topic; "Common features" says a `c` after the `-` makes an operator case-sensitive) → `'abc' -eq 'ABC'` (True) → `'abc' -ceq 'ABC'` (False) → `'abc' -ieq 'ABC'` (True)

## Q8
**Answer:** `WorkingSet64` (also `WorkingSet`; `WS` is its short name): the physical memory the process currently occupies, in bytes.
**Path:** `Get-Process | Get-Member -MemberType Property` (candidates: WorkingSet, WorkingSet64, PrivateMemorySize64, PagedMemorySize64, VirtualMemorySize64, Peak* variants) → `Get-Process | Select-Object Name, WS, PM, VM, WorkingSet64 -First 5` (WS and WorkingSet64 are identical; PM is smaller; VM is in the terabytes, so it is address space, not used memory) → `Get-Help Get-Process -Full` (NOTES: WS(M) is the working set, pages recently referenced by the process; values are in bytes) → `Get-Process -Id $PID | Select-Object Name, WorkingSet64` (163676160 bytes for the current pwsh)

## Q9
**Answer:** `Get-Process | Sort-Object -Property CPU -Descending | Select-Object -Property Name, CPU -First 5`
**Path:** `Get-Process | Get-Member -Name CPU` (CPU is a ScriptProperty = TotalProcessorTime.TotalSeconds) → `Get-Help Sort-Object -Parameter *` (-InputObject does not fit: a collection has to go down the pipeline) → `Get-Help Sort-Object -Parameter *desc*` (-Descending) → `Get-Help Sort-Object -Parameter *prop*` (-Property) → the pipeline above (5 rows, 2 columns, CPU descending)

## Q10
**Answer:** `Test-NetConnection` (alias `TNC`); the port parameter is `-Port` (alias `RemotePort`).
**Path:** `Get-Command *tcp*` (found Get-NetTCPConnection) → `Get-Command *net*` (very long list; Test-NetConnection is in it) → `Get-Help Get-NetTCPConnection -Examples` (dead end: lists TCP connections of this machine, does not test a remote port) → `Get-Help Test-NetConnection -Examples` (no help files for this cmdlet; still nothing after `Update-Help`) → `Get-Help Test-NetConnection -Parameter *port*` (-Port, alias RemotePort; -CommonTCPPort takes a service name, not a number) → `Test-NetConnection example.com -Port 443` (TcpTestSucceeded: True) → `Test-NetConnection example.com -Port 81` (TcpTestSucceeded: False; PingSucceeded: True, so the host is reachable and only the port is closed)

## Q11
**Answer:** `Import-Csv` (alias `ipcsv`), parameter `-Delimiter`, e.g. `Import-Csv file.csv -Delimiter ';'`
**Path:** `Get-Command *csv*` (Import-Csv reads a file into objects; ConvertFrom-Csv works on strings, not files; Export-Csv and ConvertTo-Csv go the other way) → `Get-Help Import-Csv -Examples` (Example 2 uses -Delimiter, Example 3 uses -UseCulture) → `Get-Help Import-Csv -Parameter *delim*` (default is a comma; a semicolon goes in single quotes) → `Set-Content $env:TEMP\t.csv "name;age","anna;30","boris;25"` → `Import-Csv $env:TEMP\t.csv` (one column, `name;age`) → `Import-Csv $env:TEMP\t.csv -Delimiter ';'` (two columns, `name` and `age`). `-UseCulture` was rejected: it takes the separator from the Windows regional settings instead of naming it.

## Q12
**Answer:** `Get-ExecutionPolicy -List`. On my machine: MachinePolicy = Undefined, UserPolicy = Undefined, Process = Undefined, CurrentUser = Undefined, LocalMachine = RemoteSigned (effective policy: RemoteSigned). Topic: `about_Execution_Policies`.
**Path:** `Get-Command *execution*` (Get-ExecutionPolicy reads; Set-ExecutionPolicy changes, so rejected) → `Get-Help Get-ExecutionPolicy -Parameter *` (-List shows all scopes, -Scope selects one) → `Get-ExecutionPolicy -List` → `Get-Help about_Execution_Policies` (scope and precedence section; it puts CurrentUser above LocalMachine, while the -Scope description lists them the other way round)

## Q13
**Answer:** `Get-WinEvent -LogName System -MaxEvents 20`
**Path:** `Get-Command *event*` (Get-WinEvent reads event logs; Get-Event and Wait-Event work with PowerShell's own event queue, so rejected) → `Get-Command *log*` (dead end; there is no Get-EventLog in PowerShell 7) → `Get-Help Get-WinEvent -Examples` (-ListLog only describes the logs; Example 13 uses -MaxEvents and says events come newest first) → `Get-Help Get-WinEvent -Parameter *` (-LogName, -MaxEvents; -Oldest would reverse the order) → `Get-WinEvent -LogName System -MaxEvents 20` (newest first, 12:36:35 down to 12:21:32) → `... | Measure-Object` (Count: 20)

## Q14
**Answer:** `Get-Date` returns `System.DateTime`; the method for the date 30 days from now is `AddDays`: `(Get-Date).AddDays(30)`.
**Path:** `Get-Date | Get-Member` (TypeName: System.DateTime) → `Get-Date | Get-Member -MemberType Method` (AddDays(double value) returns a datetime; AddHours, AddMonths add other units; Add takes a timespan) → `Get-Date` (11 December 2026) → `(Get-Date).AddDays(30)` (10 January 2027)

## Q15
**Answer:** `-WhatIf` (alias `-wi`); documented in `about_CommonParameters`, section "Risk management parameters".
**Path:** `Get-Help about_CommonParameters` (the list of common parameters has no WhatIf; "Risk management parameters" describes -WhatIf (wi), which shows the effect of the command instead of running it; -Confirm (cf) asks for confirmation instead, so rejected; both exist only on cmdlets that change things) → `New-Item $env:TEMP\x.txt -WhatIf` (printed what it would do) → `Test-Path $env:TEMP\x.txt` (False: the file was not created)

## CMD comparison

### Q3: subfolders and depth
**CMD command:** `dir /s` lists subfolders. I found no way to limit the depth.
**Path:** `help` (DIR and TREE as candidates) → `dir /?` (/S: all subdirectories; nothing about depth) → `tree /?` (only /F and /A, no depth switch). The help cannot prove that CMD has no depth limit; it simply does not mention one.

### Q4: hidden files only
**CMD command:** `dir /a:h-d` (hidden, not directories). `dir /a:h` also shows hidden directories and junctions.
**Path:** `help` → `dir /?` (/A with H = hidden, `-` = not, D = directories) → `dir /a:h C:\Users\User` (7 files, 11 directories) → `dir /a:h-d C:\Users\User` (the same 7 files)

### Q6: last 10 lines of a file
**CMD command:** no direct equivalent in the help. Workaround found by running it: `more /e +N file`.
**Path:** `help` (TYPE, MORE, FINDSTR, FIND, SORT as candidates) → `type /?` (one syntax line, no switches) → `more /?` (+n starts at line n, counted from the start) → `findstr /?` (searches by pattern, no position) → `find /?` → `find /c /v "" C:\Users\User\README.md` (210 lines) → `more /e +200 C:\Users\User\README.md` (a blank line and then the last 9 lines). The line-count trick is not in the help; I only knew it from outside.

## Closing paragraph

For Q3, `Get-Help Get-ChildItem -Parameter *` gave me `-Recurse` and `-Depth`, each with its own description. `dir /?` is one screen of one-letter switches with no examples: `/S` is there, nothing mentions depth, and `tree /?` has only `/F` and `/A`, so from the help alone I could not prove that CMD has no equivalent. It got hardest in Q6. `type /?` is a single syntax line, `more /?` only knows `+n` from the start of the file, and I had to read four help screens before I was fairly sure there is no `-Tail` in CMD. The workaround needed `find /c /v ""`, which I only knew from outside the help. In PowerShell the same question took one command, `Get-Help Get-Content -Parameter *`, where `-Tail` has its own description and the alias `Last`.

## What did not work the first time

- Q2: I searched the parameters of `Get-Command` for `*Process*` and found nothing, because Process is a value, not a parameter name. The right parameter was `-Noun`.
- Q5: `Get-Alias ?` returned four rows instead of one, because `?` is also a wildcard.
- Q10: `Get-Help Test-NetConnection -Examples` showed no help, even after `Update-Help`, so I used `-Parameter` instead. I also pasted old output together with the prompts into the window once, and PowerShell tried to run it as commands.
- CMD part: I first ran `dir /?` and `more /?` in PowerShell, where they are aliases of PowerShell commands, so the evidence file held the wrong help. I recreated it in a real `cmd.exe`.
- Git: my lab folder was outside the repository, and the first push was rejected because the remote had new commits. I copied the evidence into the repository, ran `git pull --no-rebase` and pushed again.

## Evidence

- [evidence/cmd-equivalents.txt](evidence/cmd-equivalents.txt) — the CMD help output I used: `dir /?` (Q3, Q4), `help`, `more /?`, `type /?`, `findstr /?`, `tree /?` and `find /?` (Q3, Q6).
