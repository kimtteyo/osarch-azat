# Ticket 4 — HR staff report script
Azat Zhansaya
 
## 1. What was asked
 
> From: Aliya B. (HR)
> Subject: staff list
>
> Attached is our staff list. I need it by department with totals, and
> some people are in there twice I think. Also the names look strange
> in some places. Could you just clean it up? We will need this every
> month from now on.
 
## 2. What was actually needed
 
**A tool, not a clean-up.** "Every month" is the most important part of the request. A file cleaned by hand would solve it once, so I wrote a script that takes the input and output paths as parameters.
 
**Where the request is wrong.** "Just clean it up" assumes that everything can be fixed. It cannot: a script cannot know a missing name, email or department, and should not guess. Such rows are flagged and go back to HR.
 
**What was left out, what I would have asked, and what I assumed:**
 
| Question for Aliya | My assumption |
|---|---|
| What makes two rows the same person? | The same email, ignoring case and spaces. Rows without an email are never merged. |
| What does "totals" mean? | Headcount and salary total for each department. |
| `4/12/2022`: 4 December or 12 April? | 12 April (month/day), because other slash dates such as `8/19/2024` can only be read that way. |
| Which department names are official? | IT, HR, Finance, Operations, Sales. Anything else goes to "Unassigned". |
| What is "strange" about the names? | Letter case and extra spaces. I did not change spelling or transliteration. |
| Should flagged rows count in the totals? | Yes, so that nobody disappears from the headcount. |
| Who will read the report? | HR only, because it contains salaries. |
| Which program opens the CSV? | Excel with Russian or Kazakh settings, so the default delimiter is `;`. |
 
## 3. What I did
 
1. Inspected the CSV and found three date formats, several spellings of the same departments, untidy names, repeated people, empty fields and a test record.
2. Used [Build-StaffReport.ps1](Build-StaffReport.ps1), drafted with Claude (an AI assistant).
3. Ran it in Windows PowerShell 5.1. To run it on another computer, put `Build-StaffReport.ps1` next to an `input` folder with `staff-raw.csv` inside:
 
```powershell
Set-ExecutionPolicy -Scope Process Bypass
.\Build-StaffReport.ps1 -InputPath .\input\staff-raw.csv -OutputDir .\output
```
 
4. Result: 47 rows in, 5 duplicates removed, 42 rows out, 4 of them flagged.
5. Saved the help text and the missing-file error as evidence.
 
Outputs: [staff-clean.csv](output/staff-clean.csv) and [staff-report.html](output/staff-report.html).
 
**Rows HR needs to check:**
 
| ID | Problem |
|---|---|
| 1039 | empty email |
| 1040 | empty department |
| 1041 | empty name |
| 1042 | date `31.02.2023` does not exist; looks like a test record |
 
**Decisions**
 
- **Duplicates by email, not by EmployeeID.** An ID can be mistyped or reused, while a work email should belong to one person. The cost: a row with no email cannot be matched. If two rows share an email but differ in other data, both are kept and flagged.
- **Flag, do not delete.** The alternative was to exclude bad rows from the report. The cost of keeping them: the test record adds 1 person and 400,000 to Finance until HR removes it.
- **`;` as the default delimiter, not `,`.** It suits Excel with local settings. Another program may need `-Delimiter ','`.
- **UTF-8 for input and output.** The CSV has no byte order mark, so the encoding is stated explicitly to protect Cyrillic and Kazakh letters. The outputs are written with a mark so Excel recognises them.
 
## 4. Evidence
 
- [get-help-output.txt](evidence/get-help-output.txt): `Get-Help` shows the description, parameters and example of the script.
- [missing-file-error.txt](evidence/missing-file-error.txt): a wrong path gives a clear message and exit code 1.
- [run-on-another-machine.txt](evidence/run-on-another-machine.txt): Ayaulym Amangeldi ran the script on her own laptop (Windows 11 Pro, PowerShell 5.1, Russian settings) and got the same numbers: 47 in, 5 duplicates, 4 flagged, 42 out, exit code 0.
- [peer-review-zhansaya.md](evidence/peer-review-zhansaya.md): her full review.

### Peer review by Ayaulym Amangeldi

The script worked the first time on her laptop without changes. She also tried to break it and found these limits. They are not fixed in the current version:

| What she found | What I would change |
|---|---|
| Two rows with one email but different salaries: both are kept and counted in the totals, but only the second is highlighted. | Flag both rows and count the person once. |
| An input file with `;` stops with "Missing columns", although only the separator is different. | Add "check the separator" to the message. |
| The report has no table with all departments together. | Add a summary at the top with the company salary total. |
| The effect of test record 1042 on Finance (400,000) is explained only in this README. | Write it in the report too, because Aliya will probably read only that. |
 
## 5. What I would do differently
 
I would move the list of department spellings out of the script into a separate CSV file. Now a new spelling sends people to "Unassigned" until somebody edits the code; with a separate file HR could add it themselves.

After the peer review, I would first fix the rows with one email and different data, because there one person is counted twice in the totals.