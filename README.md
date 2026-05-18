# Claudeception

> **N monitors × 4 Claudes = your whole desk going brrr.**

One double-click launches a 2×2 grid of [Claude Code](https://docs.anthropic.com/en/docs/claude-code) terminals on every connected monitor. On a 4-monitor setup that's 16 instances, each running in bypass-permissions mode at max effort, ready to use the moment they appear.

The script measures Windows' invisible DWM border per window and compensates the position, so panes touch each other edge-to-edge with no visible gaps.

## What it does

- Auto-detects every connected display (1 to N monitors).
- Spawns 4 `cmd.exe` panes per monitor in a 2×2 tile.
- Each pane runs `claude --dangerously-skip-permissions --effort max`.
- Compensates for invisible window borders so the visible edges align exactly.
- Logs progress to `%USERPROFILE%\Start-ClaudeGrid.log`.

## Prerequisites

| Requirement | Notes |
|---|---|
| Windows 10/11 | Tested on Windows 10 Pro for Workstations |
| PowerShell | PowerShell 7 (`pwsh`) preferred; falls back to Windows PowerShell 5.1 |
| Node.js 18+ | https://nodejs.org |
| Claude Code | Auto-installed by the installer if missing (`npm install -g @anthropic-ai/claude-code`) |
| Claude subscription | Required by Claude Code |

## Install

```powershell
git clone https://github.com/BerfayHunalp/Claudeception.git
cd Claudeception
Copy-Item .\Start-ClaudeGrid.ps1, .\Install-ClaudeGridShortcut.ps1 $env:USERPROFILE
& "$env:USERPROFILE\Install-ClaudeGridShortcut.ps1"
```

A **Claude Grid** shortcut appears on your Desktop. Double-click it.

## First-run prompts (one-time per machine)

On the first launch you'll see two Claude Code prompts inside one of the terminals:

1. **Folder trust** — press `1` then Enter.
2. **Bypass Permissions mode warning** — press Enter to accept.

Both are remembered per machine; subsequent launches are silent.

## Security notes

`--dangerously-skip-permissions` disables Claude Code's tool-use approval gates. File edits, shell commands, and network requests run without confirmation. Use only when:

- You trust the directory you're running from.
- You understand that prompt injection in any file Claude reads can lead to arbitrary tool use.
- You're not pointing it at sensitive credentials, untrusted code, or production systems.

If that's too aggressive, edit `Start-ClaudeGrid.ps1` and drop the flag — or set `"permissions": { "defaultMode": "auto" }` in `~/.claude/settings.json` for a softer auto-approval mode.

## Customization

| Want to change | Where |
|---|---|
| Grid layout (1×2, 3×3, etc.) | `$rects` array in `Start-ClaudeGrid.ps1` |
| Shell (use `pwsh.exe`, `wt.exe`, …) | `$cmdExe` in `Start-ClaudeGrid.ps1` |
| Claude Code flags | `-ArgumentList` line where `claude.cmd` is invoked |

## How alignment works

Every Windows window includes an invisible resize border in its actual rect (DPI-aware, typically 7–8 px per side). A naive `MoveWindow` to a quadrant leaves visible gaps. The script:

1. Calls `MoveWindow(x, y, w, h)` once to position the window.
2. Calls `DwmGetWindowAttribute(DWMWA_EXTENDED_FRAME_BOUNDS)` to read the visible frame.
3. Compares it to `GetWindowRect()` to compute the invisible padding on each side.
4. Re-issues `MoveWindow` with the padding compensated, so the *visible* edges land exactly where requested.

## Contributing

Issues and PRs welcome. Keep changes scoped — this is a single-purpose utility.

## License

MIT — see [LICENSE](LICENSE).
