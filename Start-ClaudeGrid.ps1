# Start-ClaudeGrid.ps1
# Launches Claude Code in a 2x2 grid on every connected monitor (4 monitors -> 16 panes).
# Each pane runs `claude --dangerously-skip-permissions` so it is ready to use immediately.
# Compensates for the invisible DWM border so the visible edges line up exactly.

$ErrorActionPreference = 'Stop'
$logPath = "$env:USERPROFILE\Start-ClaudeGrid.log"

trap {
    try {
        "[$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')] ERROR: $($_.Exception.Message)`n$($_.ScriptStackTrace)" |
            Out-File -FilePath $logPath -Append -Encoding utf8
    } catch {}
    Write-Host ""
    Write-Host "ERROR: $($_.Exception.Message)" -ForegroundColor Red
    Write-Host "Stack:" -ForegroundColor Yellow
    Write-Host $_.ScriptStackTrace -ForegroundColor DarkGray
    Write-Host ""
    Write-Host "Log: $logPath" -ForegroundColor Yellow
    Read-Host "Press Enter to close"
    exit 1
}

function Log([string]$msg) {
    $line = "[$(Get-Date -Format 'HH:mm:ss')] $msg"
    Write-Host $line
    try { $line | Out-File -FilePath $logPath -Append -Encoding utf8 } catch {}
}

Log "=== start ==="
Log "PSVersion=$($PSVersionTable.PSVersion) PID=$PID"

Add-Type -AssemblyName System.Windows.Forms

Add-Type @"
using System;
using System.Runtime.InteropServices;
public class WinApi {
    [StructLayout(LayoutKind.Sequential)]
    public struct RECT { public int Left, Top, Right, Bottom; }
    [DllImport("user32.dll")]
    public static extern bool MoveWindow(IntPtr hWnd, int X, int Y, int W, int H, bool bRepaint);
    [DllImport("user32.dll")]
    public static extern bool GetWindowRect(IntPtr hWnd, out RECT lpRect);
    [DllImport("dwmapi.dll")]
    public static extern int DwmGetWindowAttribute(IntPtr hWnd, int dwAttribute, out RECT pvAttribute, int cbAttribute);
    public const int DWMWA_EXTENDED_FRAME_BOUNDS = 9;
}
"@

$ClaudeCmd = "$env:APPDATA\npm\claude.cmd"
if (-not (Test-Path $ClaudeCmd)) {
    Write-Host "claude.cmd not found at $ClaudeCmd" -ForegroundColor Red
    exit 1
}

$startDir = $env:USERPROFILE
$cmdExe   = "$env:WINDIR\System32\cmd.exe"

$screens = [System.Windows.Forms.Screen]::AllScreens
Log "Detected $($screens.Count) screen(s)"
$launches = @()

foreach ($screen in $screens) {
    $b = $screen.Bounds
    $halfW = [int]($b.Width  / 2)
    $halfH = [int]($b.Height / 2)

    $rects = @(
        @{X = $b.X;          Y = $b.Y;          W = $halfW;            H = $halfH},
        @{X = $b.X + $halfW; Y = $b.Y;          W = $b.Width - $halfW; H = $halfH},
        @{X = $b.X;          Y = $b.Y + $halfH; W = $halfW;            H = $b.Height - $halfH},
        @{X = $b.X + $halfW; Y = $b.Y + $halfH; W = $b.Width - $halfW; H = $b.Height - $halfH}
    )

    foreach ($r in $rects) {
        $proc = Start-Process -FilePath $cmdExe `
            -ArgumentList '/k', "`"$ClaudeCmd`" --dangerously-skip-permissions --effort max" `
            -WorkingDirectory $startDir -PassThru
        $launches += [PSCustomObject]@{ Proc = $proc; Rect = $r; Moved = $false }
    }
}

function Move-WithBorderComp {
    param([IntPtr]$Hwnd, [int]$X, [int]$Y, [int]$W, [int]$H)
    [WinApi]::MoveWindow($Hwnd, $X, $Y, $W, $H, $true) | Out-Null
    $outer = New-Object WinApi+RECT
    $frame = New-Object WinApi+RECT
    [WinApi]::GetWindowRect($Hwnd, [ref]$outer) | Out-Null
    $rectSize = [System.Runtime.InteropServices.Marshal]::SizeOf([type]([WinApi+RECT]))
    [WinApi]::DwmGetWindowAttribute($Hwnd, [WinApi]::DWMWA_EXTENDED_FRAME_BOUNDS, [ref]$frame, $rectSize) | Out-Null
    $padL = $frame.Left   - $outer.Left
    $padT = $frame.Top    - $outer.Top
    $padR = $outer.Right  - $frame.Right
    $padB = $outer.Bottom - $frame.Bottom
    [WinApi]::MoveWindow($Hwnd, $X - $padL, $Y - $padT, $W + $padL + $padR, $H + $padT + $padB, $true) | Out-Null
}

# Poll all windows in a single tight loop and move each as soon as it appears.
$deadline = (Get-Date).AddSeconds(8)
while ((Get-Date) -lt $deadline) {
    $allMoved = $true
    foreach ($entry in $launches) {
        if ($entry.Moved) { continue }
        $entry.Proc.Refresh()
        $hwnd = $entry.Proc.MainWindowHandle
        if ($hwnd -ne 0) {
            $r = $entry.Rect
            Move-WithBorderComp -Hwnd $hwnd -X $r.X -Y $r.Y -W $r.W -H $r.H
            $entry.Moved = $true
        } else {
            $allMoved = $false
        }
    }
    if ($allMoved) { break }
    Start-Sleep -Milliseconds 40
}

$movedCount = ($launches | Where-Object { $_.Moved }).Count
Log "Launched $($launches.Count), positioned $movedCount"
Log "=== done ==="
Write-Host ""
Write-Host "Grid launched. This window will close in 5 seconds (or press any key)." -ForegroundColor Green
$host.UI.RawUI.FlushInputBuffer()
$end = (Get-Date).AddSeconds(5)
while ((Get-Date) -lt $end) {
    if ($host.UI.RawUI.KeyAvailable) { [void]$host.UI.RawUI.ReadKey('NoEcho,IncludeKeyDown'); break }
    Start-Sleep -Milliseconds 100
}
