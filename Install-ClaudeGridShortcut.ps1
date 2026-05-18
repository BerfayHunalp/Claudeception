# Install-ClaudeGridShortcut.ps1
# One-time setup: verifies prereqs, installs Claude Code if needed, drops a
# "Claude Grid.lnk" on the Desktop that launches Start-ClaudeGrid.ps1.

$ErrorActionPreference = 'Stop'

function Info($m) { Write-Host $m -ForegroundColor Cyan }
function Ok  ($m) { Write-Host $m -ForegroundColor Green }
function Err ($m) { Write-Host $m -ForegroundColor Red }

$gridScript = "$env:USERPROFILE\Start-ClaudeGrid.ps1"
if (-not (Test-Path $gridScript)) {
    Err "Missing $gridScript -- copy it next to this installer first."
    Read-Host "Press Enter to close"; exit 1
}

# 1. PowerShell host: prefer pwsh (PowerShell 7), fall back to Windows PowerShell 5.1
$pwsh = Get-Command pwsh -ErrorAction SilentlyContinue
if ($pwsh) {
    $psExe = $pwsh.Source
    Ok "Found PowerShell 7: $psExe"
} else {
    $psExe = "$env:WINDIR\System32\WindowsPowerShell\v1.0\powershell.exe"
    if (-not (Test-Path $psExe)) {
        Err "Neither pwsh nor Windows PowerShell found. Aborting."
        Read-Host "Press Enter to close"; exit 1
    }
    Info "PowerShell 7 not installed; using Windows PowerShell 5.1: $psExe"
}

# 2. Node.js
$node = Get-Command node -ErrorAction SilentlyContinue
if (-not $node) {
    Err "Node.js is not installed. Install it from https://nodejs.org and re-run this script."
    Err "Claude Code requires Node 18+."
    Read-Host "Press Enter to close"; exit 1
}
Ok "Found Node: $($node.Source) ($(& node --version))"

# 3. Claude Code
$claudeCmd = "$env:APPDATA\npm\claude.cmd"
if (-not (Test-Path $claudeCmd)) {
    Info "Claude Code not found. Installing via npm (this may take a minute)..."
    & npm install -g '@anthropic-ai/claude-code'
    if ($LASTEXITCODE -ne 0 -or -not (Test-Path $claudeCmd)) {
        Err "npm install failed. Run manually: npm install -g @anthropic-ai/claude-code"
        Read-Host "Press Enter to close"; exit 1
    }
}
Ok "Found Claude Code: $claudeCmd"

# 4. Desktop shortcut
$desktop = [Environment]::GetFolderPath('Desktop')
$lnkPath = Join-Path $desktop 'Claude Grid.lnk'

$shell = New-Object -ComObject WScript.Shell
$sc = $shell.CreateShortcut($lnkPath)
$sc.TargetPath       = $psExe
$sc.Arguments        = "-NoProfile -ExecutionPolicy Bypass -File `"$gridScript`""
$sc.WorkingDirectory = $env:USERPROFILE
$sc.IconLocation     = "$psExe,0"
$sc.Description      = 'Open a grid of Claude Code terminals across all monitors'
$sc.Save()

try { Unblock-File -Path $gridScript -ErrorAction SilentlyContinue } catch {}
try { Unblock-File -Path $lnkPath    -ErrorAction SilentlyContinue } catch {}

Ok "Shortcut created: $lnkPath"
Info ""
Info "First run will trigger two one-time prompts inside Claude Code:"
Info "  1. Folder trust   - press 1 (Enter)"
Info "  2. Bypass mode    - press Enter to accept"
Info "Both are remembered per-machine; subsequent launches are silent."
Read-Host "Press Enter to close"
