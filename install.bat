@echo off
:: ============================================================
::  ACC Automation - Modbus Bridge Installer
::  Double-click this file to install.
::  accautomation.ca
:: ============================================================

:: ── STEP 0 — Self-relaunch in a persistent window ──────────
:: cmd /c (used when running from a zip) closes the window the
:: instant the script ends. Relaunch with cmd /k so the window
:: stays open no matter what happens next.
if "%~1"=="--keep-open" goto :main
start "ACC Automation - Modbus Bridge Installer" cmd /k "%~f0" --keep-open
exit /b

:main

:: ── ZIP detection ──────────────────────────────────────────
:: Zip folders are read-only. Try writing a temp file here —
:: if it fails we are inside a zip.
set "TMPTEST=%~dp0~acc_test~%RANDOM%.tmp"
echo test>"%TMPTEST%" 2>nul
if not exist "%TMPTEST%" goto :zip_warning
del "%TMPTEST%" 2>nul

:: ── Normal run — extract and execute embedded PowerShell ────
set "PS1=%TEMP%\acc_mb_install_%RANDOM%.ps1"

powershell -NoProfile -ExecutionPolicy Bypass -Command ^
  "$enc=[System.Text.Encoding]::UTF8;" ^
  "$lines=[System.IO.File]::ReadAllLines('%~f0',$enc);" ^
  "$capture=$false; $out=@();" ^
  "foreach($l in $lines){" ^
  "  if($l.TrimEnd() -eq ':PS1_START'){$capture=$true;continue};" ^
  "  if($l.TrimEnd() -eq ':PS1_END'){break};" ^
  "  if($capture){$out+=$l}" ^
  "};" ^
  "[System.IO.File]::WriteAllLines('%PS1%',$out,$enc)"

:: Strip trailing backslash from %%~dp0 to avoid quote injection
set "IDIR=%~dp0"
if "%IDIR:~-1%"=="\" set "IDIR=%IDIR:~0,-1%"
powershell -NoProfile -ExecutionPolicy Bypass -File "%PS1%" -InstallerDir "%IDIR%"
set PSEXIT=%errorlevel%
del "%PS1%" 2>nul
exit

:: ── Zip warning ─────────────────────────────────────────────
:: Write a tiny VBScript to %%TEMP%% and run with wscript.
:: wscript is built into all Windows versions and more reliable
:: than mshta on Windows 11.
:zip_warning
set "VBS=%TEMP%\acc_zip_msg_%RANDOM%.vbs"
(
  echo MsgBox "Please extract the zip file before running the installer." & vbCrLf & vbCrLf & "How to extract:" & vbCrLf & vbCrLf & "  1. Close this window" & vbCrLf & "  2. Find the zip file in Windows Explorer" & vbCrLf & "  3. Right-click the zip file" & vbCrLf & "  4. Click  Extract All..." & vbCrLf & "  5. Open the extracted folder" & vbCrLf & "  6. Double-click install.bat again", 48, "ACC Automation - Modbus Bridge Installer"
) > "%VBS%"
wscript //nologo "%VBS%"
del "%VBS%" 2>nul
exit

:PS1_START
param([string]$InstallerDir)

# ============================================================
#  ACC Automation  -  Modbus Bridge Installer  v1.0
#  accautomation.ca
# ============================================================

$Host.UI.RawUI.WindowTitle = "ACC Automation  -  Modbus Bridge Installer"

# -- Ensure the window stays open on any unexpected early exit -
$null = Register-EngineEvent -SourceIdentifier PowerShell.Exiting -Action {
    Write-Host ""
    Write-Host "  Press any key to close..." -ForegroundColor DarkGray
    $null = $Host.UI.RawUI.ReadKey("NoEcho,IncludeKeyDown")
}

function Write-Header {
    Clear-Host
    Write-Host ""
    Write-Host "  +==============================================+" -ForegroundColor DarkYellow
    Write-Host "  |   ACC Automation  -  Modbus Bridge             |" -ForegroundColor Yellow
    Write-Host "  |   Installer  v1.0                            |" -ForegroundColor Yellow
    Write-Host "  |   accautomation.ca                           |" -ForegroundColor DarkYellow
    Write-Host "  +==============================================+" -ForegroundColor DarkYellow
    Write-Host ""
}

function Write-Step([int]$n, [int]$total, [string]$msg) {
    Write-Host "  [$n/$total] " -ForegroundColor DarkCyan -NoNewline
    Write-Host $msg -ForegroundColor Cyan
    Write-Host ""
}

function Write-OK([string]$msg)   { Write-Host "  [OK]  $msg" -ForegroundColor Green }
function Write-Warn([string]$msg) { Write-Host "  [!]  $msg" -ForegroundColor Yellow }
function Write-Err([string]$msg)  { Write-Host "  [X]  $msg" -ForegroundColor Red }
function Write-Info([string]$msg) { Write-Host "     $msg" -ForegroundColor Gray }
function Write-Divider            { Write-Host "  --------------------------------------------" -ForegroundColor DarkGray }

# -- STEP 1  -  Check Node.js -----------------------------------
Write-Header
Write-Step 1 5 "Checking for Node.js..."

$nodeVersion = $null
try {
    $nodeVersion = & node --version 2>$null
} catch {}

if (-not $nodeVersion) {
    Write-Err "Node.js is not installed on this computer."
    Write-Host ""
    Write-Host "  Node.js is required to run the ACC Modbus Bridge." -ForegroundColor White
    Write-Host ""
    Write-Host "  Please download and install the LTS version from:" -ForegroundColor White
    Write-Host ""
    Write-Host "      https://nodejs.org" -ForegroundColor Cyan
    Write-Host ""
    Write-Host "  Installation steps:" -ForegroundColor White
    Write-Info "1. Click the link above (or type it into your browser)"
    Write-Info "2. Click the large green LTS button to download"
    Write-Info "3. Run the downloaded installer and accept all defaults"
    Write-Info "4. Re-run this installer once Node.js is installed"
    Write-Host ""
    Write-Divider
    Write-Host ""
    Write-Host "  Press any key to open the Node.js website now..." -ForegroundColor DarkGray
    $null = $Host.UI.RawUI.ReadKey("NoEcho,IncludeKeyDown")
    Start-Process "https://nodejs.org"
    Write-Host ""
    Write-Host "  Press any key to exit..." -ForegroundColor DarkGray
    $null = $Host.UI.RawUI.ReadKey("NoEcho,IncludeKeyDown")
    exit 1
}

Write-OK "Node.js $nodeVersion is installed."
Write-Host ""
Start-Sleep -Milliseconds 800

# -- STEP 2  -  Choose install folder --------------------------
Write-Header
Write-Step 2 5 "Choose install folder"

$defaultFolder = "C:\ACC\modbus-bridge"
Write-Host "  Where would you like to install the Modbus Bridge?" -ForegroundColor White
Write-Host ""
Write-Info "Default location:  $defaultFolder"
Write-Host ""
Write-Host "  Press Enter to accept the default, or type a new path:" -ForegroundColor DarkGray
Write-Host "  > " -ForegroundColor Yellow -NoNewline
$userFolder = Read-Host

if ([string]::IsNullOrWhiteSpace($userFolder)) {
    $installFolder = $defaultFolder
} else {
    $installFolder = $userFolder.Trim().TrimEnd('\')
}

Write-Host ""
Write-Info "Install folder:  $installFolder"
Write-Host ""

# Create folder if it doesn't exist
if (-not (Test-Path $installFolder)) {
    try {
        New-Item -ItemType Directory -Path $installFolder -Force | Out-Null
        Write-OK "Folder created."
    } catch {
        Write-Err "Could not create folder: $installFolder"
        Write-Info "Please check the path and try again."
        Write-Host ""
        Write-Host "  Press any key to exit..." -ForegroundColor DarkGray
        $null = $Host.UI.RawUI.ReadKey("NoEcho,IncludeKeyDown")
        exit 1
    }
} else {
    Write-OK "Folder already exists  -  will install into it."
}

Start-Sleep -Milliseconds 600

# -- STEP 3  -  Copy files --------------------------------------
Write-Header
Write-Step 3 5 "Copying files..."

$sourceDir = $InstallerDir.TrimEnd('\')
$filesToCopy = @("acc-modbus-bridge.js", "package.json")
$allCopied = $true

foreach ($file in $filesToCopy) {
    $src = Join-Path $sourceDir $file
    $dst = Join-Path $installFolder $file
    if (Test-Path $src) {
        try {
            Copy-Item -Path $src -Destination $dst -Force
            Write-OK "Copied:  $file"
        } catch {
            Write-Err "Failed to copy: $file"
            $allCopied = $false
        }
    } else {
        Write-Warn "Not found in installer folder: $file"
        Write-Info "Make sure install.bat is in the same folder as the bridge files."
        $allCopied = $false
    }
}

if (-not $allCopied) {
    Write-Host ""
    Write-Err "Some files could not be copied. Please check the above and try again."
    Write-Host ""
    Write-Host "  Press any key to exit..." -ForegroundColor DarkGray
    $null = $Host.UI.RawUI.ReadKey("NoEcho,IncludeKeyDown")
    exit 1
}

Write-Host ""
Start-Sleep -Milliseconds 600

# -- STEP 4  -  npm install -------------------------------------
Write-Header
Write-Step 4 5 "Installing Node.js packages (ws, serialport)..."
Write-Info "This may take 30-60 seconds on first install..."
Write-Host ""

Push-Location $installFolder
try {
    $npmResult = & npm install 2>&1
    $npmExit = $LASTEXITCODE
    Pop-Location
} catch {
    Pop-Location
    Write-Err "npm install failed: $_"
    Write-Host ""
    Write-Host "  Press any key to exit..." -ForegroundColor DarkGray
    $null = $Host.UI.RawUI.ReadKey("NoEcho,IncludeKeyDown")
    exit 1
}

if ($npmExit -eq 0) {
    Write-OK "Packages installed successfully."
} else {
    Write-Warn "npm install reported warnings (this is usually OK)."
    Write-Info ($npmResult | Select-Object -Last 3 | Out-String).Trim()
}

Write-Host ""
Start-Sleep -Milliseconds 600

# -- STEP 5  -  Configure startup batch file -------------------
Write-Header
Write-Step 5 5 "Create startup shortcut"

Write-Host "  How will you be connecting your Modbus master?" -ForegroundColor White
Write-Host ""
Write-Host "    [1]  Ethernet only   (Modbus TCP)" -ForegroundColor Cyan
Write-Host "    [2]  Serial only     (Modbus RTU via RS-485 / RS-232)" -ForegroundColor Cyan
Write-Host "    [3]  Both            (Modbus TCP + RTU simultaneously)" -ForegroundColor Cyan
Write-Host ""
Write-Host "  Enter 1, 2, or 3: " -ForegroundColor DarkGray -NoNewline
$modeChoice = Read-Host

# -- TCP port -------------------------------------------------
$tcpPort = "5020"
if ($modeChoice -eq "1" -or $modeChoice -eq "3") {
    Write-Host ""
    Write-Host "  Modbus TCP port  (press Enter for default 5020," -ForegroundColor White
    Write-Host "  or type 502 if your PLC requires the standard port):" -ForegroundColor White
    Write-Host "  Note: port 502 requires running as Administrator." -ForegroundColor DarkGray
    Write-Host "  > " -ForegroundColor Yellow -NoNewline
    $portInput = Read-Host
    if (-not [string]::IsNullOrWhiteSpace($portInput)) {
        $tcpPort = $portInput.Trim()
    }
}

# -- Serial port ----------------------------------------------
$serialPort = "COM3"
$baudRate   = "9600"
$parity     = "none"

if ($modeChoice -eq "2" -or $modeChoice -eq "3") {
    Write-Host ""

    # List available COM ports
    $comPorts = [System.IO.Ports.SerialPort]::GetPortNames() | Sort-Object
    if ($comPorts.Count -gt 0) {
        Write-Host "  Available COM ports on this PC:" -ForegroundColor White
        foreach ($p in $comPorts) {
            Write-Info $p
        }
    } else {
        Write-Warn "No COM ports detected. Make sure your USB-to-serial adapter is plugged in."
    }

    Write-Host ""
    Write-Host "  Serial port  (press Enter for default COM3):" -ForegroundColor White
    Write-Host "  > " -ForegroundColor Yellow -NoNewline
    $portInput = Read-Host
    if (-not [string]::IsNullOrWhiteSpace($portInput)) {
        $serialPort = $portInput.Trim()
    }

    Write-Host ""
    Write-Host "  Baud rate  (press Enter for default 9600):" -ForegroundColor White
    Write-Info "  Common rates: 9600  19200  38400  57600  115200"
    Write-Host "  > " -ForegroundColor Yellow -NoNewline
    $baudInput = Read-Host
    if (-not [string]::IsNullOrWhiteSpace($baudInput)) {
        $baudRate = $baudInput.Trim()
    }

    Write-Host ""
    Write-Host "  Parity  (press Enter for default none):" -ForegroundColor White
    Write-Info "  Options: none  even  odd"
    Write-Host "  > " -ForegroundColor Yellow -NoNewline
    $parityInput = Read-Host
    if (-not [string]::IsNullOrWhiteSpace($parityInput)) {
        $parity = $parityInput.Trim().ToLower()
    }
}

# -- Build node commands ---------------------------------------
$nodeCmdTCP = "node acc-modbus-bridge.js --mode tcp --modbus-port $tcpPort"
$nodeCmdRTU = "node acc-modbus-bridge.js --mode rtu --serial-port $serialPort --baud $baudRate --parity $parity"
$nodeCmdDef = "node acc-modbus-bridge.js --mode tcp --modbus-port 5020"

# -- Helper: write a start-bridge batch file ------------------
function Write-StartBat([string]$path, [string]$label, [string]$cmd) {
    $c = "@echo off`r`n"
    $c += ":: ============================================================`r`n"
    $c += "::  ACC Automation  -  Modbus Bridge  ($label)`r`n"
    $c += "::  accautomation.ca`r`n"
    $c += "::`r`n"
    $c += "::  Double-click this file to start the bridge.`r`n"
    $c += "::  Keep this window open while using Modbus.`r`n"
    $c += "::  Close the window to stop the bridge.`r`n"
    $c += ":: ============================================================`r`n"
    $c += "title ACC Automation  -  Modbus Bridge ($label)`r`n"
    $c += "cd /d `"%~dp0`"`r`n"
    $c += "echo.`r`n"
    $c += "echo  Starting ACC Modbus Bridge ($label)...`r`n"
    $c += "echo  Keep this window open while using Modbus.`r`n"
    $c += "echo.`r`n"
    $c += "$cmd`r`n"
    $c += "echo.`r`n"
    $c += "echo  Bridge stopped. Press any key to close...`r`n"
    $c += "pause >nul`r`n"
    [System.IO.File]::WriteAllText($path, $c)
}

# -- Write startup batch file(s) ------------------------------
if ($modeChoice -eq "3") {
    # Both selected: create two separate files - only one runs at a time
    Write-Host ""
    Write-Warn "Both TCP and RTU selected."
    Write-Info "Two startup files will be created  -  only one should run at a time."
    Write-Host ""

    $startBatTCP = Join-Path $installFolder "start-modbus-bridge-tcp.bat"
    $startBatRTU = Join-Path $installFolder "start-modbus-bridge-rtu.bat"

    Write-StartBat $startBatTCP "Ethernet TCP" $nodeCmdTCP
    Write-StartBat $startBatRTU "Serial RTU"   $nodeCmdRTU

    Write-OK "Created:  start-modbus-bridge-tcp.bat  (Ethernet / Modbus TCP)"
    Write-OK "Created:  start-modbus-bridge-rtu.bat  (Serial / Modbus RTU)"

    $startBat = $startBatTCP   # used as default for desktop shortcut below
    $startBatLabel = "TCP"
} else {
    switch ($modeChoice) {
        "1" { $nodeCmd = $nodeCmdTCP; $label = "Ethernet TCP" }
        "2" { $nodeCmd = $nodeCmdRTU; $label = "Serial RTU"   }
        default {
            Write-Warn "Invalid choice  -  defaulting to TCP mode on port 5020."
            $nodeCmd = $nodeCmdDef; $label = "Ethernet TCP"
        }
    }
    $startBat = Join-Path $installFolder "start-modbus-bridge.bat"
    Write-StartBat $startBat $label $nodeCmd
    Write-OK "Created:  start-modbus-bridge.bat"
    $startBatLabel = ""
}

# -- Optional desktop shortcut(s) -----------------------------
Write-Host ""
if ($modeChoice -eq "3") {
    Write-Host "  Would you like Desktop shortcuts for both TCP and RTU? [Y/N]: " -ForegroundColor White -NoNewline
} else {
    Write-Host "  Would you like a shortcut on the Desktop? [Y/N]: " -ForegroundColor White -NoNewline
}
$shortcutChoice = Read-Host

if ($shortcutChoice -match '^[Yy]') {
    try {
        $WshShell = New-Object -ComObject WScript.Shell
        if ($modeChoice -eq "3") {
            $scTCP = $WshShell.CreateShortcut("$env:USERPROFILE\Desktop\ACC Modbus Bridge (TCP).lnk")
            $scTCP.TargetPath       = $startBatTCP
            $scTCP.WorkingDirectory = $installFolder
            $scTCP.Description      = "ACC Automation  -  Modbus Bridge (Ethernet TCP)"
            $scTCP.WindowStyle      = 1
            $scTCP.Save()
            $scRTU = $WshShell.CreateShortcut("$env:USERPROFILE\Desktop\ACC Modbus Bridge (RTU).lnk")
            $scRTU.TargetPath       = $startBatRTU
            $scRTU.WorkingDirectory = $installFolder
            $scRTU.Description      = "ACC Automation  -  Modbus Bridge (Serial RTU)"
            $scRTU.WindowStyle      = 1
            $scRTU.Save()
            Write-OK "Desktop shortcuts created:  ACC Modbus Bridge (TCP) and (RTU)"
        } else {
            $sc = $WshShell.CreateShortcut("$env:USERPROFILE\Desktop\ACC Modbus Bridge.lnk")
            $sc.TargetPath       = $startBat
            $sc.WorkingDirectory = $installFolder
            $sc.Description      = "ACC Automation  -  Modbus Bridge"
            $sc.WindowStyle      = 1
            $sc.Save()
            Write-OK "Desktop shortcut created."
        }
    } catch {
        Write-Warn "Could not create desktop shortcut: $_"
    }
}

# -- Done -----------------------------------------------------
Write-Header
Write-Host "  [OK]  Installation complete!" -ForegroundColor Green
Write-Host ""
Write-Divider
Write-Host ""
Write-Host "  Install folder:" -ForegroundColor White
Write-Info $installFolder
Write-Host ""
Write-Host "  To start the Modbus Bridge:" -ForegroundColor White
if ($modeChoice -eq "3") {
    Write-Info "Ethernet TCP  ->  double-click  start-modbus-bridge-tcp.bat"
    Write-Info "Serial RTU    ->  double-click  start-modbus-bridge-rtu.bat"
    Write-Host ""
    Write-Warn "Run only ONE at a time with the ACC scenes."
} else {
    if ($shortcutChoice -match '^[Yy]') {
        Write-Info "Double-click  'ACC Modbus Bridge'  on your Desktop"
        Write-Info " -  or  - "
    }
    Write-Info "Double-click  start-modbus-bridge.bat  in the install folder"
}
Write-Host ""
Write-Divider
Write-Host ""
Write-Host "  Then open any ACC scene in your browser and" -ForegroundColor White
Write-Host "  click the  [*] MODBUS  button to connect." -ForegroundColor White
Write-Host ""
Write-Host "  More tutorials at  accautomation.ca" -ForegroundColor DarkYellow
Write-Host ""
Write-Divider
Write-Host ""
Write-Host "  Would you like to start the bridge now? [Y/N]: " -ForegroundColor White -NoNewline
$startNow = Read-Host

if ($startNow -match '^[Yy]') {
    Start-Process "cmd.exe" -ArgumentList "/k", $startBat
}

Write-Host ""
Write-Host "  Press any key to close the installer..." -ForegroundColor DarkGray
$null = $Host.UI.RawUI.ReadKey("NoEcho,IncludeKeyDown")





:PS1_END
