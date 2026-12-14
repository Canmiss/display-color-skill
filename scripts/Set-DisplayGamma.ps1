<#
.SYNOPSIS
    Switch the Windows display color mode (gamma ramp) on every attached monitor.

.DESCRIPTION
    Applies a per-channel gamma ramp through SetDeviceGammaRamp to all active displays.
    Presets cover the common eye-comfort cases: accurate, soft, warm, night, dim, eclipse.
    Individual knobs can be overridden with -Brightness, -Warmth and -Gamma.

    The ramp is volatile by design: Windows resets it after a reboot, a driver restart
    or a display mode change. Re-run the command (or the desktop shortcut) to reapply.

.PARAMETER Mode
    Preset to apply. Default: soft.

.PARAMETER Brightness
    White cap in percent (10-100). 0 keeps the preset value.

.PARAMETER Warmth
    Blue-channel reduction in percent (0-80). 0 keeps the preset value.

.PARAMETER Gamma
    Midtone gamma (0.4-2.5). 0 keeps the preset value.

.PARAMETER List
    Print every preset with its numbers, then exit.

.PARAMETER Status
    Read the ramp currently programmed into each display, then exit.

.PARAMETER Install
    Create one shortcut per preset in -ShortcutDir (default: Desktop).

.PARAMETER Uninstall
    Remove the shortcuts that -Install created.

.PARAMETER ShortcutDir
    Folder used by -Install / -Uninstall. Default: current user's Desktop.

.PARAMETER Chinese
    Use Chinese shortcut names and preset labels.

.EXAMPLE
    .\Set-DisplayGamma.ps1 -Mode soft

.EXAMPLE
    .\Set-DisplayGamma.ps1 -Mode night -Brightness 175

.EXAMPLE
    .\Set-DisplayGamma.ps1 -Install -Chinese
#>
[CmdletBinding()]
param(
    [ValidateSet('normal', 'soft', 'warm', 'night', 'dim', 'eclipse')]
    [string]$Mode = 'soft',

    [ValidateRange(0, 100)][int]$Brightness = 0,
    [ValidateRange(0, 80)][int]$Warmth = 0,
    [ValidateRange(0, 2.5)][double]$Gamma = 0,

    [switch]$List,
    [switch]$Status,
    [switch]$Install,
    [switch]$Uninstall,

    [string]$ShortcutDir,
    [switch]$Chinese
)

$ErrorActionPreference = 'Stop'

$Presets = [ordered]@{
    normal  = @{ Gamma = 1.00; Black = 0; White = 255; Warmth = 0;  Icon = 88;  Label = 'Accurate'; Zh = '色彩准确' }
    soft    = @{ Gamma = 0.90; Black = 12; White = 239; Warmth = 4;  Icon = 108; Label = 'Soft';     Zh = '柔光模式' }
    warm    = @{ Gamma = 0.97; Black = 8;  White = 235; Warmth = 12; Icon = 66;  Label = 'Warm';     Zh = '暖色模式' }
    night   = @{ Gamma = 1.05; Black = 8;  White = 205; Warmth = 22; Icon = 96;  Label = 'Night';    Zh = '夜间模式' }
    dim     = @{ Gamma = 1.00; Black = 6;  White = 185; Warmth = 6;  Icon = 105; Label = 'Dim';      Zh = '低亮模式' }
    eclipse = @{ Gamma = 1.10; Black = 4;  White = 135; Warmth = 10; Icon = 87;  Label = 'Eclipse';  Zh = '极暗模式' }
}

$Descriptions = @{
    normal  = 'identity ramp, driver default'
    soft    = 'lifted blacks and capped whites, hazier and less glaring'
    warm    = 'slight blue cut, reduces the cold cast'
    night   = 'dimmer plus warmer, late-evening reading'
    dim     = 'lower peak white, dark-room work'
    eclipse = 'very dark, near-black dominant'
}

if (-not $PSScriptRoot) { $ScriptDir = (Get-Location).Path } else { $ScriptDir = $PSScriptRoot }
$ScriptPath = $MyInvocation.MyCommand.Path
$LogPath = Join-Path $ScriptDir 'gamma.log'

function Write-GammaLog {
    param([string]$Text)
    try {
        $stamp = Get-Date -Format 'yyyy-MM-dd HH:mm:ss'
        "[$stamp] $Text" | Out-File -LiteralPath $LogPath -Append -Encoding utf8
    }
    catch {
        # Logging must never break the actual color switch.
    }
}

function Get-PresetLabel {
    param([string]$Name)
    if ($Chinese) { return $Presets[$Name].Zh }
    return $Presets[$Name].Label
}

function Show-Presets {
    Write-Output ''
    foreach ($name in $Presets.Keys) {
        $p = $Presets[$name]
        $label = Get-PresetLabel $name
        Write-Output ("{0,-8} {1,-10} gamma {2:N2}  black {3,3}  white {4,3}  blue cut {5,2}%" -f $name, $label, $p.Gamma, $p.Black, $p.White, $p.Warmth)
        Write-Output ("         {0}" -f $Descriptions[$name])
    }
    Write-Output ''
    Write-Output 'Overrides: -Brightness <10-100>  -Warmth <0-80>  -Gamma <0.4-2.5>'
    Write-Output ''
}

if ($List) {
    Show-Presets
    return
}

$gammaCode = @'
using System;
using System.Text;
using System.Runtime.InteropServices;

public class DisplayGamma
{
    [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Ansi)]
    public struct DISPLAY_DEVICE
    {
        public uint cb;
        [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 32)] public string DeviceName;
        [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 128)] public string DeviceString;
        public uint StateFlags;
        [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 128)] public string DeviceID;
        [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 32)] public string DeviceKey;
    }

    [DllImport("user32.dll", CharSet = CharSet.Ansi)]
    static extern bool EnumDisplayDevices(string lpDevice, uint iDevNum, ref DISPLAY_DEVICE lpDisplayDevice, uint dwFlags);

    [DllImport("gdi32.dll", CharSet = CharSet.Ansi)]
    static extern IntPtr CreateDC(string lpszDriver, string lpszDevice, string lpszOutput, IntPtr lpInitData);

    [DllImport("gdi32.dll")]
    static extern bool DeleteDC(IntPtr hdc);

    [DllImport("gdi32.dll")]
    static extern bool SetDeviceGammaRamp(IntPtr hdc, ushort[] lpRamp);

    [DllImport("gdi32.dll")]
    static extern bool GetDeviceGammaRamp(IntPtr hdc, ushort[] lpRamp);

    const uint DISPLAY_DEVICE_ATTACHED_TO_DESKTOP = 0x00000001;

    public static string Apply(ushort[] ramp)
    {
        StringBuilder log = new StringBuilder();
        int touched = 0;
        int failed = 0;

        for (uint i = 0; i < 16; i++)
        {
            DISPLAY_DEVICE dd = new DISPLAY_DEVICE();
            dd.cb = (uint)Marshal.SizeOf(typeof(DISPLAY_DEVICE));
            if (!EnumDisplayDevices(null, i, ref dd, 0)) break;
            if ((dd.StateFlags & DISPLAY_DEVICE_ATTACHED_TO_DESKTOP) == 0) continue;

            IntPtr hdc = CreateDC(null, dd.DeviceName, null, IntPtr.Zero);
            if (hdc == IntPtr.Zero)
            {
                log.AppendLine("  " + dd.DeviceName + " : CreateDC failed");
                failed++;
                continue;
            }

            bool ok = SetDeviceGammaRamp(hdc, ramp);
            if (ok) touched++; else failed++;
            log.AppendLine("  " + dd.DeviceName + " (" + dd.DeviceString + ") : " + (ok ? "applied" : "rejected"));
            DeleteDC(hdc);
        }

        if (touched == 0 && failed == 0) log.AppendLine("  no attached display found");
        log.AppendLine("  displays applied=" + touched + " failed=" + failed);
        return log.ToString();
    }

    public static string Read()
    {
        StringBuilder log = new StringBuilder();
        ushort[] ramp = new ushort[768];

        for (uint i = 0; i < 16; i++)
        {
            DISPLAY_DEVICE dd = new DISPLAY_DEVICE();
            dd.cb = (uint)Marshal.SizeOf(typeof(DISPLAY_DEVICE));
            if (!EnumDisplayDevices(null, i, ref dd, 0)) break;
            if ((dd.StateFlags & DISPLAY_DEVICE_ATTACHED_TO_DESKTOP) == 0) continue;

            IntPtr hdc = CreateDC(null, dd.DeviceName, null, IntPtr.Zero);
            if (hdc == IntPtr.Zero) continue;

            bool ok = GetDeviceGammaRamp(hdc, ramp);
            if (ok)
            {
                log.AppendLine("  " + dd.DeviceName + " (" + dd.DeviceString + ")");
                log.AppendLine("    R 0/128/255 = " + (ramp[0] / 257) + "/" + (ramp[128] / 257) + "/" + (ramp[255] / 257));
                log.AppendLine("    G 0/128/255 = " + (ramp[256] / 257) + "/" + (ramp[384] / 257) + "/" + (ramp[511] / 257));
                log.AppendLine("    B 0/128/255 = " + (ramp[512] / 257) + "/" + (ramp[640] / 257) + "/" + (ramp[767] / 257));
            }
            else
            {
                log.AppendLine("  " + dd.DeviceName + " : readback failed");
            }
            DeleteDC(hdc);
        }

        if (log.Length == 0) log.AppendLine("  no attached display found");
        return log.ToString();
    }
}
'@

if (-not ('DisplayGamma' -as [type])) {
    Add-Type -TypeDefinition $gammaCode -ErrorAction Stop
}

function Resolve-ModeSettings {
    param([string]$Name)

    $p = $Presets[$Name]
    $g = [double]$p.Gamma
    $white = [int]$p.White
    $warm = [int]$p.Warmth

    if ($Gamma -gt 0) { $g = $Gamma }
    if ($Brightness -gt 0) { $white = [int][math]::Round($Brightness * 2.55) }
    if ($Warmth -gt 0) { $warm = $Warmth }

    [pscustomobject]@{
        Name   = $Name
        Gamma  = $g
        Black  = [int]$p.Black
        White  = $white
        Warmth = $warm
    }
}

function New-GammaRamp {
    param([pscustomobject]$Settings)

    $ramp = [uint16[]]::new(768)
    $blueScale = 1.0 - ($Settings.Warmth / 100.0)

    for ($ch = 0; $ch -lt 3; $ch++) {
        for ($i = 0; $i -lt 256; $i++) {
            $v = $i / 255.0
            $out = $Settings.Black + ([math]::Pow($v, $Settings.Gamma) * ($Settings.White - $Settings.Black))
            if ($ch -eq 1) { $out = $out * 0.997 }
            if ($ch -eq 2) { $out = $out * $blueScale }
            if ($out -lt 0) { $out = 0 }
            if ($out -gt 255) { $out = 255 }
            $ramp[($ch * 256) + $i] = [uint16]([math]::Round($out * 257))
        }
    }

    return $ramp
}

function Get-PowerShellPath {
    $p = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
    if (Test-Path -LiteralPath $p) { return $p }
    return 'powershell.exe'
}

function Get-ShortcutRoot {
    if ($ShortcutDir) { return $ShortcutDir }
    return [Environment]::GetFolderPath('Desktop')
}

function Install-Shortcuts {
    $root = Get-ShortcutRoot
    if (-not (Test-Path -LiteralPath $root)) {
        throw "Shortcut folder not found: $root"
    }

    $shell = New-Object -ComObject WScript.Shell
    $exe = Get-PowerShellPath
    $iconLib = Join-Path $env:SystemRoot 'System32\imageres.dll'

    foreach ($name in $Presets.Keys) {
        $label = Get-PresetLabel $name
        $file = Join-Path $root ("$label.lnk")
        $link = $shell.CreateShortcut($file)
        $link.TargetPath = $exe
        $link.Arguments = '-NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File "' + $ScriptPath + '" -Mode ' + $name
        $link.WorkingDirectory = $ScriptDir
        $link.IconLocation = $iconLib + ',' + $Presets[$name].Icon
        $link.WindowStyle = 1
        $link.Description = 'Display color mode: ' + $name + ' - ' + $Descriptions[$name]
        $link.Save()
        Write-Output ("  created " + $file)
    }
}

function Uninstall-Shortcuts {
    $root = Get-ShortcutRoot
    if (-not (Test-Path -LiteralPath $root)) {
        throw "Shortcut folder not found: $root"
    }

    $shell = New-Object -ComObject WScript.Shell
    $removed = 0

    Get-ChildItem -LiteralPath $root -Filter '*.lnk' -ErrorAction SilentlyContinue | ForEach-Object {
        $link = $shell.CreateShortcut($_.FullName)
        if ($link.Arguments -and $link.Arguments.Contains('Set-DisplayGamma.ps1')) {
            Remove-Item -LiteralPath $_.FullName -Force
            Write-Output ("  removed " + $_.Name)
            $removed++
        }
    }

    if ($removed -eq 0) { Write-Output '  no shortcut created by this script was found' }
}

if ($Install) {
    Write-Output ('Installing shortcuts into ' + (Get-ShortcutRoot))
    Install-Shortcuts
    Write-Output ''
    return
}

if ($Uninstall) {
    Uninstall-Shortcuts
    Write-Output ''
    return
}

if ($Status) {
    Write-Output 'Current ramp readback (0-255 per channel):'
    Write-Output ([DisplayGamma]::Read())
    return
}

$settings = Resolve-ModeSettings $Mode
$ramp = New-GammaRamp $settings
$detail = [DisplayGamma]::Apply($ramp)
$label = Get-PresetLabel $Mode

Write-Output ''
Write-Output ("Mode: {0} ({1})" -f $Mode, $label)
Write-Output ("Curve: gamma {0:N2} | black {1} | white {2} | blue cut {3}%" -f $settings.Gamma, $settings.Black, $settings.White, $settings.Warmth)
Write-Output $detail.TrimEnd()
Write-Output ''
Write-Output 'Note: the ramp resets after reboot, driver restart or display mode change.'
Write-Output ''

Write-GammaLog ("mode={0} gamma={1:N2} black={2} white={3} warmth={4}%`n{5}" -f $settings.Name, $settings.Gamma, $settings.Black, $settings.White, $settings.Warmth, $detail.TrimEnd())
