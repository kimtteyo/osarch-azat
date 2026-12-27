# Peer review: Ticket 4, Zhansaya Azat

Reviewer: Ayaulym Amangeldi

I ran your script on my own laptop (KOMPUTER, Windows 11 Pro, Windows PowerShell 5.1.22621, Russian settings ru-RU) with the command from section 3 of your README. The output is in run-on-another-machine.txt.

## What I got

47 rows in, 5 duplicates removed, 4 flagged, 42 rows out, exit code 0. These are the same numbers as in your README.

## What I liked

- It worked the first time, also on Windows in Russian, and I did not have to change anything in the script.
- The flagged rows are yellow in the report, so I saw them at once. The reason is in the last column.
- Before cleaning, the script checks that all columns are there. My script does not do this, and I want to add it.
- The question about Excel settings and `;` in section 2 is a good one. I did not think about it.

## What I tried to break

1. **Two rows with one email, but different salaries.** I changed the salary in the second row of Динара Сапарова (1011) to 600000. The script kept both rows and flagged them for HR, which is good. But only the second row is yellow, the first one looks normal. Both are also in the totals, so Sales has 9 people and one person is counted twice. I would flag both rows and count the person once.
2. **A file with `;` and not `,`.** The script stopped with "Missing columns" and listed all 7 columns. It is good that it did not continue, but the columns are there, only the separator is different. Your clean CSV uses `;` for Excel, so HR can easily send a file like this next month. I would add a hint to the message, for example "check the separator".

## Small things

- There is no table with all departments together. To compare them I had to scroll through the whole report. A short summary at the top would help, with the total salary for the company.
- The README does not say how to prepare the folder on another computer. One line is enough: `Build-StaffReport.ps1` next to the `input` folder, and `staff-raw.csv` inside it.
- The test record 1042 adds 400,000 to Finance. You explain it in the README, but Aliya will probably read only the report, so I would write it there too.

Overall the script does what Aliya asked for, and I would trust the result for this file.