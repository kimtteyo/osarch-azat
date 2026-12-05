# Lab 8 — Bandit 0–12, and your first bash script

Pair: none (worked alone)      Driver first half: Zhansaya Azat
Machine: Ubuntu VM in VMware, reached by ssh from Windows PowerShell
Date: 2026-12-05

## What I did

| Level | Command | Reasoning |
|-------|---------|-----------|
| 0 | `ssh bandit0@bandit.labs.overthewire.org -p 2220`, then `ls`, `cat readme` | The server listens on port 2220, not the default 22, so the port has to be given with -p; the next password is plain text in the file readme. |
| 1 | `cat ./-` | A bare `-` is read by cat as standard input, so I gave it a path, ./-, which can only mean a file in the current directory. |
| 2 | `cat "./--spaces in this filename--"` | The quotes keep the spaces from splitting the name into several arguments, and the leading ./ stops cat from treating the leading -- as an option. |
| 3 | `cd inhere`, `ls -a`, `cat ...Hiding-From-You` | Names starting with a dot are hidden from plain ls, and -a lists them too. |
| 4 | `file ./*`, then `cat` on the one file reported as ASCII text | file inspects the content rather than the name, and ./* expands to paths, so names starting with - are not mistaken for options. |
| 5 | `find . -type f -size 1033c ! -executable` | find selects files by properties (regular file, exactly 1033 bytes, not executable), not by name; the suffix c means bytes. |
| 6 | `find / -type f -user bandit7 -group bandit6 -size 33c 2>/dev/null` | Owner, group and size together identify one file on the whole server, and 2>/dev/null discards the Permission denied errors (stderr). |
| 7 | `grep millionth data.txt` | grep prints only the lines containing the word, so one line is picked out of a huge file. |
| 8 | `sort data.txt \| uniq -u` | uniq -u prints lines that occur once, but only compares neighbouring lines, so sort first puts identical lines next to each other. |
| 9 | `strings data.txt \| grep "=="` | The file is mostly binary; strings extracts readable text and grep keeps the lines with ==. |
| 10 | `base64 -d data.txt` | Base64 is an encoding, not encryption, so -d just converts it back to the original text. |
| 11 | `tr 'A-Za-z' 'N-ZA-Mn-za-m' < data.txt` | The text is ROT13; tr maps each letter to the one 13 places further, and since 13 is half the alphabet the same mapping decodes it. |
| 12 | `cd "$(mktemp -d)"`, `cp ~/data.txt .`, `xxd -r data.txt > data.bin`, then a loop of `file`, `mv` to the matching suffix, `gzip -d` / `bzip2 -d` / `tar xf` | The home directory is read-only, so I worked in a private temp directory; xxd -r turns the hex dump back into binary. Layers have no extensions, so file told me the format each time. 8 repetitions: gzip, bzip2, gzip, tar, tar, bzip2, tar, gzip, then ASCII text. |

The script that replaces the ssh command I typed for every level:

```
$ chmod +x scripts/bandit.sh
$ ./scripts/bandit.sh
usage: ./scripts/bandit.sh <level>
$ ./scripts/bandit.sh 5x
error: level must be a number, got '5x'
$ shellcheck scripts/bandit.sh; echo $?
0
```

## Result

Levels 0–12 solved. scripts/bandit.sh takes the level from $1, refuses a missing or non-numeric argument with a message on stderr and exit code 1, never contains a password, and ShellCheck reports no findings.

## What did not work the first time

- Level 1: `cat -` just sat there. cat treats `-` as standard input and waits for the keyboard. Ctrl+C, then `cat ./-`.
- Level 2: `cat --spaces in this filename--` failed with "unexpected argument". Two problems at once: the spaces split the name, and the leading -- looked like an option. Fixed with quotes and ./.
- Level 7: `grep data.txt` hung. With one argument grep takes it as the pattern and reads stdin. The order is pattern first, then file.
- Level 11: my first tr only mapped capitals to lowercase, which is not a shift. The second set has to start 13 letters later: N-ZA-M.
- Level 12: I ran file and gzip -d without a file name, and renamed a tar archive to .gz. Fix: always read the last word of the file output and use that suffix.
- Logging in from inside a Bandit session failed ("connecting from/to localhost is blocked"). I had to exit first and connect from my own machine.

## Evidence

- [evidence/](evidence/)
- [script-run-no-argument.txt](script-run-no-argument.txt)(: the refusal on stderr plus exit code 1.
- [script-run-level-5.txt](script-run-level-5.txt): a real session started by the script (whoami, pwd, ls -la, exit); no password appears in it.
- [shellcheck-clean.txt](shellcheck-clean.txt): only "exit code: 0", so ShellCheck found nothing.
