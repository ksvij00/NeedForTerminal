[CmdletBinding()]
param(
    # Also install the optional compatibility package required by the curses game.
    [switch] $InstallWindowsCurses
)

$ErrorActionPreference = 'Stop'
$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$projectRoot = (Resolve-Path (Join-Path $scriptDir '..\..')).Path
$installRoot = Join-Path $env:LOCALAPPDATA 'Programs\NeedForTerminal'
$appRoot = Join-Path $installRoot 'app'
$binDir = Join-Path $installRoot 'bin'
$startMenuDir = Join-Path $env:APPDATA 'Microsoft\Windows\Start Menu\Programs\NeedForTerminal'

foreach ($relativePath in @('bin\main.py', 'bin\Terminal\main.py', 'bin\UI\main.py')) {
    if (-not (Test-Path (Join-Path $projectRoot $relativePath) -PathType Leaf)) {
        throw "Installer could not find $relativePath. Run this script from a complete project checkout."
    }
}

# Prefer the Python launcher, but also support a plain python.exe installation.
$pythonCommand = $null
$pythonArgs = @()
$pythonPath = $null
if (Get-Command py.exe -ErrorAction SilentlyContinue) {
    $pythonCommand = (Get-Command py.exe).Source
    $pythonArgs = @('-3')
    $pythonPath = & $pythonCommand -3 -c 'import sys; print(sys.executable)' 2>$null | Select-Object -First 1
}
elseif (Get-Command python.exe -ErrorAction SilentlyContinue) {
    $pythonCommand = (Get-Command python.exe).Source
    $pythonPath = & $pythonCommand -c 'import sys; print(sys.executable)' 2>$null | Select-Object -First 1
}

if (-not $pythonCommand -or -not $pythonPath) {
    throw 'NeedForTerminal requires Python 3.8 or newer. Install Python, then run this installer again.'
}
$version = & $pythonCommand @pythonArgs -c 'import sys; print("%d.%d" % sys.version_info[:2])' 2>$null | Select-Object -First 1
$versionParts = $version -split '\.'
if ($versionParts.Count -lt 2 -or [int]$versionParts[0] -lt 3 -or ([int]$versionParts[0] -eq 3 -and [int]$versionParts[1] -lt 8)) {
    throw "Python 3.8 or newer is required; found $version."
}

$hasTk = $true
& $pythonCommand @pythonArgs -c 'import tkinter' 2>$null
if ($LASTEXITCODE -ne 0) {
    $hasTk = $false
    Write-Warning 'Tkinter is unavailable. The graphical edition will not launch until Python with Tk support is installed.'
}

New-Item -ItemType Directory -Path $installRoot -Force | Out-Null
if (Test-Path $appRoot) { Remove-Item $appRoot -Recurse -Force }
New-Item -ItemType Directory -Path $appRoot, $binDir -Force | Out-Null
Copy-Item (Join-Path $projectRoot 'bin\main.py') (Join-Path $appRoot 'main.py') -Force
Copy-Item (Join-Path $projectRoot 'bin\Terminal') (Join-Path $appRoot 'Terminal') -Recurse -Force
Copy-Item (Join-Path $projectRoot 'bin\UI') (Join-Path $appRoot 'UI') -Recurse -Force

# Quote paths in the generated command files; %~dp0 anchors them to this installation.
$pythonCommandForCmd = $pythonCommand.Replace('%', '%%')
$pythonArgsForCmd = $pythonArgs -join ' '
$terminalLauncher = @"
@echo off
setlocal
"$pythonCommandForCmd" $pythonArgsForCmd "%~dp0..\app\Terminal\main.py" %*
"@
$terminalLauncher = $terminalLauncher.Trim()
Set-Content -Path (Join-Path $binDir 'needforterminal-terminal.cmd') -Value $terminalLauncher -Encoding ASCII

$pythonw = Join-Path (Split-Path -Parent $pythonPath) 'pythonw.exe'
if (-not (Test-Path $pythonw)) { $pythonw = $pythonPath }
$guiCommand = @"
@echo off
setlocal
start "" "$pythonw" "%~dp0..\app\UI\main.py" %*
"@
$guiCommand = $guiCommand.Trim()
Set-Content -Path (Join-Path $binDir 'needforterminal.cmd') -Value $guiCommand -Encoding ASCII

# Add only this per-user command folder to PATH; the existing PATH is preserved.
$userPath = [Environment]::GetEnvironmentVariable('Path', 'User')
$pathEntries = @($userPath -split ';' | Where-Object { $_ })
if (-not ($pathEntries | Where-Object { $_.TrimEnd('\') -ieq $binDir.TrimEnd('\') })) {
    $newUserPath = (@($pathEntries) + $binDir) -join ';'
    [Environment]::SetEnvironmentVariable('Path', $newUserPath, 'User')
}

# Create convenient per-user Start Menu shortcuts.
New-Item -ItemType Directory -Path $startMenuDir -Force | Out-Null
$wsh = New-Object -ComObject WScript.Shell
$guiShortcut = $wsh.CreateShortcut((Join-Path $startMenuDir 'NeedForTerminal.lnk'))
$guiShortcut.TargetPath = Join-Path $binDir 'needforterminal.cmd'
$guiShortcut.WorkingDirectory = $appRoot
$guiShortcut.Description = 'Play NeedForTerminal — pixel-art windowed edition'
$guiShortcut.Save()
$terminalShortcut = $wsh.CreateShortcut((Join-Path $startMenuDir 'NeedForTerminal Terminal.lnk'))
$terminalShortcut.TargetPath = Join-Path $binDir 'needforterminal-terminal.cmd'
$terminalShortcut.WorkingDirectory = $appRoot
$terminalShortcut.Description = 'Play NeedForTerminal in the console'
$terminalShortcut.Save()

if ($InstallWindowsCurses) {
    Write-Host 'Installing the optional windows-curses package...'
    & $pythonCommand @pythonArgs -m pip install windows-curses
    if ($LASTEXITCODE -ne 0) { throw 'Installing windows-curses failed.' }
}

Write-Host ''
Write-Host 'NeedForTerminal installed successfully.' -ForegroundColor Green
Write-Host "Install folder: $installRoot"
Write-Host "Start Menu: $startMenuDir"
Write-Host 'Commands: needforterminal (windowed), needforterminal-terminal (console)'
if (-not $hasTk) { Write-Host 'Note: install Python with Tkinter to use the windowed edition.' -ForegroundColor Yellow }
if (-not $InstallWindowsCurses) { Write-Host 'Optional console support: py -3 -m pip install windows-curses' }
Write-Host 'Open a new terminal window for the PATH change to take effect.'
