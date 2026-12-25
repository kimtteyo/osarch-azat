<#
.SYNOPSIS
 Cleans the HR staff export and builds a report by department.
.DESCRIPTION
 Removes duplicates by email, normalises names, department names and dates,
 flags records that cannot be repaired. Flagged rows are kept, never dropped.
.PARAMETER InputPath
 Path to the source CSV (UTF-8).
.PARAMETER OutputDir
 Directory for staff-clean.csv and staff-report.html.
.PARAMETER Delimiter
 Delimiter of the clean CSV. Default ';' so that Excel with Russian or Kazakh
 regional settings opens it in columns.
.EXAMPLE
 .\Build-StaffReport.ps1 -InputPath .\input\staff-raw.csv -OutputDir .\output
#>
param(
    [Parameter(Mandatory)][string]$InputPath,
    [Parameter(Mandatory)][string]$OutputDir,
    [string]$Delimiter = ';'
)
$ErrorActionPreference = 'Stop'

function Stop-WithMessage([string]$Message) {
    [Console]::Error.WriteLine("ERROR: $Message")
    exit 1
}

if (-not (Test-Path -LiteralPath $InputPath -PathType Leaf)) {
    Stop-WithMessage "Input file not found: $InputPath"
}
$rows = @(Import-Csv -LiteralPath $InputPath -Encoding UTF8)
if ($rows.Count -eq 0) { Stop-WithMessage "Input file has no data rows: $InputPath" }

$required = 'EmployeeID','FullName','Email','Department','Position','HireDate','Salary'
$present = $rows[0].PSObject.Properties.Name
$missing = @($required | Where-Object { $present -notcontains $_ })
if ($missing.Count -gt 0) { Stop-WithMessage "Missing columns: $($missing -join ', ')" }

# Keys are lower case; PowerShell hashtables ignore case anyway.
$departments = @{
    'it' = 'IT'; 'i.t.' = 'IT'; 'information technology' = 'IT'
    'hr' = 'HR'; 'human resources' = 'HR'
    'fin' = 'Finance'; 'finance' = 'Finance'
    'ops' = 'Operations'; 'operations' = 'Operations'
    'sales' = 'Sales'
}
$formats = [string[]]@('yyyy-MM-dd', 'dd.MM.yyyy', 'M/d/yyyy')
$culture = [Globalization.CultureInfo]::InvariantCulture

$seen = @{}
$clean = New-Object System.Collections.Generic.List[object]
$duplicates = 0
$line = 1   # line 1 of the file is the header

foreach ($row in $rows) {
    $line++
    $v = @{}
    foreach ($column in $required) {
        $v[$column] = ([string]$row.$column -replace '\s+', ' ').Trim()
    }
    $issues = @()

    $name = $culture.TextInfo.ToTitleCase($v.FullName.ToLowerInvariant())
    if (-not $name) { $issues += 'empty name' }

    $email = $v.Email.ToLowerInvariant()
    if (-not $email) { $issues += 'empty email' }

    $department = $departments[$v.Department]
    if (-not $v.Department) { $department = 'Unassigned'; $issues += 'empty department' }
    elseif (-not $department) { $department = 'Unassigned'; $issues += "unknown department '$($v.Department)'" }

    $date = [datetime]::MinValue
    if ([datetime]::TryParseExact($v.HireDate, $formats, $culture, [Globalization.DateTimeStyles]::None, [ref]$date)) {
        $hireDate = $date.ToString('yyyy-MM-dd', $culture)
    } else {
        $hireDate = $v.HireDate
        $issues += "invalid date '$($v.HireDate)'"
    }

    $salary = 0
    if (-not [int]::TryParse($v.Salary, [ref]$salary) -or $salary -le 0) { $issues += 'invalid salary' }

    if ($email -like 'test@*') { $issues += 'looks like a test record' }

    $record = [pscustomobject]@{
        EmployeeID = $v.EmployeeID; FullName = $name; Email = $email
        Department = $department; Position = $v.Position; HireDate = $hireDate
        Salary = $v.Salary; Issues = $issues -join '; '
    }

    # Rows without an email cannot be matched, so they are never treated as duplicates.
    if ($email -and $seen.ContainsKey($email)) {
        $first = $seen[$email]
        $different = @('EmployeeID','FullName','Department','Position','HireDate','Salary' |
            Where-Object { $first.$_ -ne $record.$_ })
        if ($different.Count -eq 0) { $duplicates++; continue }
        # Same email but different data: keep both and ask HR.
        $record.Issues = (@($issues) + "conflicts with another row: $($different -join ', ')") -join '; '
    } elseif ($email) {
        $seen[$email] = $record
    }
    $clean.Add($record)
}

$flagged = @($clean | Where-Object { $_.Issues })

$OutputDir = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($OutputDir)
$null = New-Item -ItemType Directory -Path $OutputDir -Force
$utf8Bom = New-Object System.Text.UTF8Encoding($true)

$sorted = @($clean | Sort-Object Department, FullName)
$csvLines = [string[]]@($sorted | ConvertTo-Csv -NoTypeInformation -Delimiter $Delimiter)
[IO.File]::WriteAllLines((Join-Path $OutputDir 'staff-clean.csv'), $csvLines, $utf8Bom)

function ConvertTo-HtmlText($Text) { [Net.WebUtility]::HtmlEncode([string]$Text) }

$html = New-Object System.Collections.Generic.List[string]
$html.Add('<!DOCTYPE html><html><head><meta charset="utf-8"><title>Staff report</title>')
$html.Add('<style>body{font-family:sans-serif}table{border-collapse:collapse;margin-bottom:1em}td,th{border:1px solid #999;padding:4px 8px}.flag{background:#fff3b0}</style></head><body>')
$html.Add('<h1>Staff report by department</h1>')
$html.Add("<p>Rows in: $($rows.Count). Duplicates removed: $duplicates. Flagged for HR: $($flagged.Count). Flagged rows are highlighted and included in totals.</p>")

foreach ($group in ($sorted | Group-Object Department)) {
    $total = 0
    foreach ($person in $group.Group) {
        $n = 0
        if ([int]::TryParse($person.Salary, [ref]$n)) { $total += $n }
    }
    $html.Add("<h2>$(ConvertTo-HtmlText $group.Name)</h2>")
    $html.Add("<p>Headcount: $($group.Count). Salary total: $total</p>")
    $html.Add('<table><tr><th>ID</th><th>Name</th><th>Email</th><th>Position</th><th>Hired</th><th>Salary</th><th>Issues</th></tr>')
    foreach ($p in $group.Group) {
        $class = if ($p.Issues) { ' class="flag"' } else { '' }
        $cells = foreach ($value in $p.EmployeeID, $p.FullName, $p.Email, $p.Position, $p.HireDate, $p.Salary, $p.Issues) {
            "<td>$(ConvertTo-HtmlText $value)</td>"
        }
        $html.Add("<tr$class>$($cells -join '')</tr>")
    }
    $html.Add('</table>')
}
$html.Add("<p>Total headcount: $($clean.Count)</p></body></html>")
[IO.File]::WriteAllLines((Join-Path $OutputDir 'staff-report.html'), $html.ToArray(), $utf8Bom)

Write-Host "Rows in:             $($rows.Count)"
Write-Host "Duplicates removed:  $duplicates"
Write-Host "Flagged for HR:      $($flagged.Count)"
Write-Host "Rows out:            $($clean.Count)"
Write-Host "Output:              $OutputDir"
