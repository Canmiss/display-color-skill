# display-color

An agent skill that switches the Windows desktop between display color modes by programming the GPU gamma ramp on every attached monitor. One PowerShell file, no installation, no permanent system change.

If you run AI coding agents (Claude Code, Codex, Cursor, Doubao, and similar), drop this skill in and the agent can change your screen tone on request instead of you hunting through monitor menus.

## Why

Monitors ship too bright and too cold for long sessions, and the OSD gives you two or three crude presets. Windows' own night light only shifts color temperature — it cannot lift blacks or cap peak white. This skill does both, per channel, and can be reverted instantly.

## Modes

| Mode | What it looks like | Good for |
|---|---|---|
| `normal` | driver default | color-checking work, screenshots, design review |
| `soft` | blacks lifted, whites capped, faint warmth | all-day reading, less glare |
| `warm` | slightly warm, whites barely touched | mixed work, evening |
| `night` | dimmer and warmer | late-night reading |
| `dim` | lower peak white, neutral tone | dark room, low light |
| `eclipse` | very dark | before sleep, minimal light output |

## Quick start

```powershell
# Softer screen
powershell -NoProfile -ExecutionPolicy Bypass -File scripts\Set-DisplayGamma.ps1 -Mode soft

# Restore the driver default
powershell -NoProfile -ExecutionPolicy Bypass -File scripts\Set-DisplayGamma.ps1 -Mode normal
```

No admin rights needed. Nothing is written to the registry.

## Make desktop shortcuts

```powershell
# One shortcut per mode on the Desktop (use -Chinese for 中文名称)
powershell -NoProfile -ExecutionPolicy Bypass -File scripts\Set-DisplayGamma.ps1 -Install

# Remove them again
powershell -NoProfile -ExecutionPolicy Bypass -File scripts\Set-DisplayGamma.ps1 -Uninstall
```

Each shortcut runs hidden, so there is no console flash when you click it.

## Tune it yourself

```powershell
# Night mode but not so dark
... -Mode night -Brightness 70

# Soft, warmer and gentler midtones
... -Mode soft -Warmth 25 -Gamma 1.05

# Show every preset and its numbers
... -List

# Read back what is currently programmed into each display
... -Status
```

- `-Brightness <10-100>` — white cap, percent of full scale
- `-Warmth <0-80>` — blue reduction, percent
- `-Gamma <0.4-2.5>` — midtone curve

## Limits worth knowing

- **The setting is volatile.** Windows resets the ramp on reboot, driver update, or resolution change. Re-click the shortcut. Persisting it needs a logon scheduled task, which is deliberately out of scope.
- **HDR off.** With HDR enabled Windows ignores the ramp entirely.
- **Signal, not backlight.** This does not dim the panel's LEDs; on a laptop use the brightness keys for real power savings.
- **Windows only.** The ramp API is a Win32 GDI call.

## 中文说明

Windows 显示器色彩/伽马切换技能。一条命令把屏幕切到柔和、暖色、夜间、低亮、极暗等模式，也能一键回到标准色彩。

- 无需安装任何软件，不改注册表，不要管理员权限
- 设置是临时的：重启、更新驱动、改分辨率后会恢复默认，重新点一下快捷方式即可
- 屏幕开了 HDR 时 Windows 会忽略伽马曲线，需要先关 HDR
- 只改信号，不改背光亮度；笔记本想省电还是用亮度键

安装快捷方式：`powershell -NoProfile -ExecutionPolicy Bypass -File scripts\Set-DisplayGamma.ps1 -Install -Chinese`，会在桌面生成「色彩准确 / 柔光模式 / 暖色模式 / 夜间模式 / 低亮模式 / 极暗模式」六个入口。

## License

MIT.
