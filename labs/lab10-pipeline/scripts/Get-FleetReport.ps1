#Requires -Version 7.0
# Lab 10: joins a messy staff list to machine inventory, writes a clean CSV and an HTML report.
$ErrorActionPreference = 'Stop'

# ---------- Paths (built from the script location, so it runs from any folder) ----------
$root      = Split-Path $PSScriptRoot -Parent
$staffPath = Join-Path $root 'input' 'staff.csv'
$invPath   = Join-Path $root 'input' 'inventory.csv'
$outDir    = Join-Path $root 'output'
$csvPath   = Join-Path $outDir 'fleet-clean.csv'
$htmlPath  = Join-Path $outDir 'fleet-report.html'
New-Item -ItemType Directory -Path $outDir -Force | Out-Null

# Every department spelling found in staff.csv -> official name (case does not matter)
$departmentMap = @{
    'it' = 'IT'; 'i.t.' = 'IT'; 'information technology' = 'IT'
    'finance' = 'Finance'; 'fin' = 'Finance'
    'hr' = 'HR'; 'h.r.' = 'HR'; 'human resources' = 'HR'
    'sales' = 'Sales'
    'logistics' = 'Logistics'; 'logistic' = 'Logistics'
}

# ---------- Functions ----------
function Get-LiveMachine {
    param([string[]]$Columns)

    if ($IsWindows) {
        $os       = Get-CimInstance Win32_OperatingSystem
        $cs       = Get-CimInstance Win32_ComputerSystem
        $disk     = Get-CimInstance Win32_LogicalDisk -Filter "DeviceID='$env:SystemDrive'"
        $hostName = $env:COMPUTERNAME
        $osName   = "$($os.Caption) $($os.Version)"
        $memory   = $cs.TotalPhysicalMemory
        $free     = $disk.FreeSpace
        $user     = $cs.UserName
    }
    else {
        $hostName = [Environment]::MachineName
        $osName   = [Environment]::OSVersion.VersionString
        $memory   = if ($IsMacOS) { [double](sysctl -n hw.memsize) }
                    else { [double](((free -b) -match '^Mem:')[0] -split '\s+')[1] }
        $free     = (Get-PSDrive -Name '/').Free
        $user     = [Environment]::UserName
    }
    if (-not $user) { $user = [Environment]::UserName }

    $memoryGB = [math]::Round($memory / 1GB, 1)
    $freeGB   = [math]::Round($free / 1GB, 1)
    $days     = [math]::Round((Get-Uptime).TotalDays, 1)

    # Possible column names in inventory.csv -> live value
    $facts = @{
        Hostname = $hostName; OS = $osName; OSVersion = $osName
        MemoryGB = $memoryGB; FreeDiskGB = $freeGB; UptimeDays = $days
        User = $user; UserName = $user; LoggedOnUser = $user; LastUser = ($user -split '\\')[-1]; ReportedAt = (Get-Date -Format 'yyyy-MM-dd HH:mm')
    }

    $record = [ordered]@{}
    foreach ($column in $Columns) {
        if (-not $facts.ContainsKey($column)) { Write-Warning "No live value for inventory column '$column'" }
        $record[$column] = "$($facts[$column])"
    }
    [PSCustomObject]$record
}

function ConvertTo-Number {
    param($Value)
    if ([string]::IsNullOrWhiteSpace($Value)) { return $null }
    $number = 0.0
    $ok = [double]::TryParse("$Value".Trim().Replace(',', '.'),
        [Globalization.NumberStyles]::Float, [cultureinfo]::InvariantCulture, [ref]$number)
    if ($ok) { $number } else { $null }
}

function New-Section {
    param([string]$Title, [object[]]$Rows, [string[]]$Columns)
    $heading = "<h2>$([System.Net.WebUtility]::HtmlEncode($Title)) ($($Rows.Count))</h2>"
    if ($Rows.Count -eq 0) { return "$heading<p>None.</p>" }
    $table = $Rows | Select-Object $Columns | ConvertTo-Html -Fragment | Out-String
    "$heading$table"
}

# ---------- Load ----------
$staff     = @(Import-Csv $staffPath)
$inventory = @(Import-Csv $invPath)

$required = 'EmployeeId', 'FullName', 'Department', 'Email', 'Hostname', 'HireDate'
$present  = $staff[0].PSObject.Properties.Name
$missing  = @($required | Where-Object { $_ -notin $present })
if ($missing) { throw "staff.csv has no column(s): $($missing -join ', ')" }

$invColumns = @($inventory[0].PSObject.Properties.Name)
$live       = Get-LiveMachine -Columns $invColumns

# Hostname -> machine. The live measurement replaces any inventory row for this computer.
$machines = @{}
foreach ($machine in $inventory) {
    $name = "$($machine.Hostname)".Trim()
    if (-not $name) { Write-Warning 'Inventory row without a hostname was skipped'; continue }
    if ($machines.ContainsKey($name)) { Write-Warning "Inventory lists $name twice; first row kept"; continue }
    $machines[$name] = $machine
}
$machines["$($live.Hostname)".Trim()] = $live

# ---------- Normalise, remove duplicates, clean, join ----------
$seenIds    = @{}
$duplicates = 0
$people = @(foreach ($row in $staff) {
    # Trim everything first, so that duplicates are compared after normalising
    $clean = @{}
    foreach ($column in $required) { $clean[$column] = "$($row.$column)".Trim() }
    $clean.EmployeeId = $clean.EmployeeId.ToUpperInvariant()
    $clean.Email      = $clean.Email.ToLowerInvariant()

    if ($clean.EmployeeId) {
        if ($seenIds.ContainsKey($clean.EmployeeId)) { $duplicates++; continue }
        $seenIds[$clean.EmployeeId] = $true
    }

    $issues = [System.Collections.Generic.List[string]]::new()

    foreach ($column in 'EmployeeId', 'FullName', 'Department', 'HireDate', 'Hostname') {
        if (-not $clean[$column]) { $issues.Add("empty $column") }
    }

    if ($clean.Department) {
        $key = $clean.Department -replace '\s+', ' '
        if ($departmentMap.ContainsKey($key)) { $clean.Department = $departmentMap[$key] }
        else { $issues.Add("unknown department '$($clean.Department)'") }
    }

    if ($clean.HireDate) {
        $date = [datetime]::MinValue
        $ok = [datetime]::TryParseExact($clean.HireDate, [string[]]('yyyy-MM-dd', 'dd.MM.yyyy'),
            [cultureinfo]::InvariantCulture, [Globalization.DateTimeStyles]::None, [ref]$date)
        if ($ok) { $clean.HireDate = $date.ToString('yyyy-MM-dd', [cultureinfo]::InvariantCulture) }
        else { $issues.Add("invalid or ambiguous HireDate '$($clean.HireDate)'") }
    }

    $machine = $null
    if ($clean.Hostname) {
        $machine = $machines[$clean.Hostname]
        if (-not $machine) { $issues.Add('no machine report') }
    }

    [PSCustomObject]@{
        EmployeeId = $clean.EmployeeId
        FullName   = $clean.FullName
        Department = $clean.Department
        Email      = $clean.Email
        Hostname   = $clean.Hostname
        HireDate   = $clean.HireDate
        OS         = $machine.OS
        MemoryGB   = $machine.MemoryGB
        FreeDiskGB = $machine.FreeDiskGB
        UptimeDays = $machine.UptimeDays
        Status     = if ($issues.Count) { 'FLAGGED' } else { 'OK' }
        Issue      = $issues -join '; '
    }
})

$flagged = @($people | Where-Object Status -eq 'FLAGGED')
$ok      = @($people | Where-Object Status -eq 'OK')
if ($staff.Count -ne $ok.Count + $flagged.Count + $duplicates) { throw 'Row counts do not add up' }

# ---------- Machines: no owner, needs attention ----------
$owners = @{}
foreach ($person in $people) {
    if ($person.Hostname) { $owners[$person.Hostname] = $person.FullName }
}

$noOwner = @($machines.Keys | Where-Object { -not $owners.ContainsKey($_) } |
    Sort-Object | ForEach-Object { $machines[$_] })

$attention = @(foreach ($name in ($machines.Keys | Sort-Object)) {
    $machine = $machines[$name]
    $free    = ConvertTo-Number $machine.FreeDiskGB
    $uptime  = ConvertTo-Number $machine.UptimeDays
    if (($null -ne $free -and $free -lt 10) -or ($null -ne $uptime -and $uptime -gt 30)) {
        [PSCustomObject]@{
            Hostname   = $name
            Owner      = if ($owners.ContainsKey($name)) { $owners[$name] } else { '(no owner)' }
            FreeDiskGB = $machine.FreeDiskGB
            UptimeDays = $machine.UptimeDays
        }
    }
})

# ---------- Export ----------
$people | Export-Csv $csvPath -Encoding utf8BOM

$summary = [PSCustomObject]@{
    'Rows in'            = $staff.Count
    'Duplicates removed' = $duplicates
    'Rows flagged'       = $flagged.Count
    'Rows OK'            = $ok.Count
}

$body = @(
    '<h1>Fleet report</h1>'
    "<p>Generated $(Get-Date -Format 'yyyy-MM-dd HH:mm') on $([System.Net.WebUtility]::HtmlEncode($live.Hostname))</p>"
    '<h2>Summary</h2>'
    $summary | ConvertTo-Html -Fragment | Out-String

    $groups = $people | Group-Object {
        if ($_.Department -in $departmentMap.Values) { $_.Department } else { 'Unknown department' }
    } | Sort-Object Name
    foreach ($group in $groups) {
        New-Section -Title $group.Name -Rows @($group.Group | Sort-Object FullName) `
            -Columns EmployeeId, FullName, Email, Hostname, HireDate, OS, MemoryGB, FreeDiskGB, UptimeDays, Status
    }

    New-Section -Title 'Needs attention' -Rows $attention -Columns Hostname, Owner, FreeDiskGB, UptimeDays
    New-Section -Title 'Machines with no owner' -Rows $noOwner -Columns $invColumns
    New-Section -Title 'Flagged rows' -Rows $flagged -Columns EmployeeId, FullName, Department, Hostname, HireDate, Issue
)

$style = @'
<style>
body { font-family: Segoe UI, Arial, sans-serif; margin: 2em; }
table { border-collapse: collapse; margin-bottom: 1em; }
th, td { border: 1px solid #bbb; padding: 4px 8px; text-align: left; }
th { background: #eee; }
</style>
'@

"<!DOCTYPE html><html><head><meta charset=`"utf-8`"><title>Fleet report</title>$style</head><body>$($body -join "`n")</body></html>" |
    Set-Content $htmlPath -Encoding utf8

Write-Host "Rows in: $($staff.Count) = OK $($ok.Count) + flagged $($flagged.Count) + duplicates $duplicates"
Write-Host "Written: $csvPath"
Write-Host "Written: $htmlPath"
