<#
.SYNOPSIS
Small admin tool: disk usage, logged on users, account check, onboarding.
.DESCRIPTION
With no -Action the tool shows a menu and asks. NewUser needs Administrator rights.
.PARAMETER Action
Disk, Users, Check or NewUser.
.PARAMETER UserName
3-16 lowercase letters or digits, starting with a letter.
.EXAMPLE
.\tool.ps1 -Action Disk
Shows disk usage.
.EXAMPLE
.\tool.ps1 -Action Check -UserName dabenova
Shows one account and its groups.
.EXAMPLE
.\tool.ps1 -Action NewUser -UserName dabenova
Onboards a new employee (run as Administrator).
#>
param(
    [Parameter(Position = 0)][string]$Action,
    [Parameter(Position = 1)][string]$UserName,
    [Parameter(ValueFromRemainingArguments = $true)][string[]]$Rest
)

$ErrorActionPreference = 'Stop'

function Stop-Tool([string]$Message, [int]$Code) {
    Write-Host "tool.ps1: $Message" -ForegroundColor Red
    exit $Code
}

function Test-Name([string]$Entry, [string]$Name) {
    if (-not $Name) {
        Stop-Tool "give a user name, for example: tool.ps1 -Action $Entry -UserName dabenova" 2
    }
    if ($Name -cnotmatch '^[a-z][a-z0-9]{2,15}$') {
        Stop-Tool "user name must be 3-16 lowercase letters or digits, got '$Name'" 2
    }
}

function Show-Disk {
    Get-Date | Out-String
    Get-PSDrive -PSProvider FileSystem |
        Format-Table Name,
            @{ Label = 'UsedGB'; Expression = { [math]::Round($_.Used / 1GB, 1) } },
            @{ Label = 'FreeGB'; Expression = { [math]::Round($_.Free / 1GB, 1) } },
            Root -AutoSize |
        Out-String
}

function Show-Users {
    if (-not (Get-Command quser -ErrorAction SilentlyContinue)) {
        Stop-Tool 'quser is not available on this Windows edition, use the Windows guest' 1
    }
    quser | Out-Host
}

function Show-Account([string]$Name) {
    if (Get-LocalUser -Name $Name -ErrorAction SilentlyContinue) {
        net user $Name | Out-Host
    } else {
        Write-Host "account '$Name' does not exist"
    }
}

function New-Employee([string]$Name) {
    $id = [Security.Principal.WindowsIdentity]::GetCurrent()
    $admin = [Security.Principal.WindowsBuiltInRole]::Administrator
    if (-not ([Security.Principal.WindowsPrincipal]$id).IsInRole($admin)) {
        Stop-Tool 'NewUser needs Administrator rights, open PowerShell as Administrator' 4
    }
    if (Get-LocalUser -Name $Name -ErrorAction SilentlyContinue) {
        Stop-Tool "account '$Name' already exists - nothing changed" 3
    }
    if (-not (Get-LocalGroup staff -ErrorAction SilentlyContinue)) {
        New-LocalGroup staff | Out-Null
    }
    $pw = Read-Host -AsSecureString 'Password'
    New-LocalUser -Name $Name -Password $pw | Out-Null
    # S-1-5-32-545 is the built-in Users group in any Windows language
    Add-LocalGroupMember -SID 'S-1-5-32-545' -Member $Name
    Add-LocalGroupMember -Group staff -Member $Name
    net user $Name /logonpasswordchg:yes | Out-Null
    if ($LASTEXITCODE -ne 0) { Stop-Tool 'could not force a password change' 1 }
    Write-Host "account '$Name' created"
}

if ($Rest) { $UserName = (@($UserName) + $Rest) -join ' ' }

if (-not $Action) {
    Write-Host "1) Disk`n2) Users`n3) Check`n4) NewUser"
    $Action = Read-Host 'Choose an entry'
    $map = @{ '1' = 'Disk'; '2' = 'Users'; '3' = 'Check'; '4' = 'NewUser' }
    if ($map.ContainsKey($Action)) { $Action = $map[$Action] }
    if ($Action -in 'Check', 'NewUser') { $UserName = Read-Host 'User name' }
}

# ValidateSet is applied here, not in param(), so a wrong entry gives one line and exit code 2
try {
    [ValidateSet('Disk', 'Users', 'Check', 'NewUser')][string]$Entry = $Action
} catch {
    Stop-Tool "'$Action' is not an entry. Use Disk, Users, Check or NewUser." 2
}

try {
    switch ($Entry) {
        'Disk'    { Show-Disk }
        'Users'   { Show-Users }
        'Check'   { Test-Name Check $UserName; Show-Account $UserName }
        'NewUser' { Test-Name NewUser $UserName; New-Employee $UserName }
    }
} catch {
    Stop-Tool $_.Exception.Message 1
}
