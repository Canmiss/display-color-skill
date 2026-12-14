---
name: display-color
description: Switch the Windows desktop between display color modes by programming the GPU gamma ramp on every attached monitor. Use when the user wants the screen softer, dimmer, warmer or more accurate - e.g. "screen too bright at night", "colors look washed out", "make the monitor gentle on the eyes", "switch to accurate color", "night mode without installing f.lux", "set a warm tone", or when they need a repeatable, scriptable color preset instead of manual monitor OSD tweaks. Applies to Windows only.
---

# Display Color

Program a per-channel gamma ramp (`SetDeviceGammaRamp`) on every attached display. No third-party software, no registry writes, no permanent system change — the ramp is volatile and disappears on reboot or driver restart.

## Requirements

- Windows 10 or 11, PowerShell 5.1 or newer.
- The script lives at `scripts/Set-DisplayGamma.ps1` and is self-contained.
- HDR must be off for the affected display; Windows ignores gamma ramps while HDR is active.

## Quick start

```powershell
# Softer, less glaring screen
powershell -NoProfile -ExecutionPolicy Bypass -File scripts\Set-DisplayGamma.ps1 -Mode soft

# Back to the driver default
powershell -NoProfile -ExecutionPolicy Bypass -File scripts\Set-DisplayGamma.ps1 -Mode normal
```

## Presets

| Mode | gamma | black | white | blue cut | Intent |
|---|---|---|---|---|---|
| `normal` | 1.00 | 0 | 255 | 0% | identity ramp, driver default |
| `soft` | 0.90 | 12 | 239 | 4% | lifted blacks, capped whites — hazier, less glaring |
| `warm` | 0.97 | 8 | 235 | 12% | slight blue cut, removes the cold cast |
| `night` | 1.05 | 8 | 205 | 22% | dimmer plus warmer, evening reading |
| `dim` | 1.00 | 6 | 185 | 6% | lower peak white, dark-room work |
| `eclipse` | 1.10 | 4 | 135 | 10% | very dark, near-black dominant |

Print the table with `-List`.

## Tuning any preset

```powershell
# Night mode, but brighter than the preset
... -Mode night -Brightness 70

# Soft, with a stronger warm tone and gentler midtones
... -Mode soft -Warmth 25 -Gamma 1.05
```

- `-Brightness <10-100>` — white cap as a percent of full scale (affects the clipping point, not backlight).
- `-Warmth <0-80>` — blue-channel reduction in percent.
- `-Gamma <0.4-2.5>` — midtone curve; below 1 brightens midtones, above 1 darkens them.

Overrides only apply when greater than 0, otherwise the preset value is kept.

## Desktop shortcuts

```powershell
# One shortcut per preset on the Desktop, Chinese names
... -Install -Chinese

# English names into a custom folder
... -Install -ShortcutDir C:\Tools\ColorModes

# Remove every shortcut that points at this script
... -Uninstall
```

Each shortcut calls the script with `-WindowStyle Hidden`, so there is no console flash.

## Verify

```powershell
# Read back the ramp actually programmed into each display
... -Status
```

Expected readback for `soft`: `R 0/128/255 = 12/134/239`, `B 0/128/255 = 11/128/229` (blue reduced by the 4% warmth).

The script also appends every applied mode to `gamma.log` next to itself. Do not commit that log.

## Behavior and pitfalls

- **Volatile by design.** The ramp resets after reboot, driver update, resolution or refresh-rate change, or monitor hot-plug. Re-run the command or the shortcut. If a user wants persistence, that is a different job (scheduled task at logon) — say so rather than implying the setting is permanent.
- **Per display.** The script applies the same ramp to every display attached to the desktop. Multi-monitor setups with mismatched panels may need different values; run twice with the unwanted display disabled if they must differ.
- **HDR.** With HDR on, `SetDeviceGammaRamp` silently has no visual effect. Ask the user to turn HDR off first.
- **Exclusive fullscreen.** Some games and video players with exclusive fullscreen ignore the ramp while focused; windowed or borderless keeps it.
- **Not a backlight control.** This changes the signal, not the panel brightness. On a laptop the real brightness keys or DDC/CI are better for actual power and heat.
- **Failure reporting.** `applied=0 failed=0` means no attached display was found; a `rejected` line means the driver refused the ramp (usually an HDR or remote-session display).

## Reporting to the user

After running, report the mode name and the number of displays applied, e.g. "applied Soft to 3 displays". Do not claim the setting survives a reboot.
