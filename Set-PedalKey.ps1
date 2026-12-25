<#
.SYNOPSIS
    Reads or programs the onboard flash memory of a PCsensor / iKKEGOL USB FootSwitch
    (VID_3553&PID_B001 and compatible 8-byte HID protocol pedals) on Windows without vendor software.

.EXAMPLE
    .\Set-PedalKey.ps1 -Read
    .\Set-PedalKey.ps1                 # Applies mappings from config.json
    .\Set-PedalKey.ps1 -Key F13        # Programs all 3 switch slots to F13
    .\Set-PedalKey.ps1 -Key KP_Multiply
#>
param(
    [switch]$Read,
    [string]$Key,
    [string[]]$Modifiers = @(),
    [string]$ConfigPath = (Join-Path $PSScriptRoot "config.json")
)

$ErrorActionPreference = "Stop"

$KeyMap = [ordered]@{
    "a" = 0x04; "b" = 0x05; "c" = 0x06; "d" = 0x07; "e" = 0x08; "f" = 0x09; "g" = 0x0A
    "h" = 0x0B; "i" = 0x0C; "j" = 0x0D; "k" = 0x0E; "l" = 0x0F; "m" = 0x10; "n" = 0x11
    "o" = 0x12; "p" = 0x13; "q" = 0x14; "r" = 0x15; "s" = 0x16; "t" = 0x17; "u" = 0x18
    "v" = 0x19; "w" = 0x1A; "x" = 0x1B; "y" = 0x1C; "z" = 0x1D
    "1" = 0x1E; "2" = 0x1F; "3" = 0x20; "4" = 0x21; "5" = 0x22
    "6" = 0x23; "7" = 0x24; "8" = 0x25; "9" = 0x26; "0" = 0x27
    "Enter" = 0x28; "Esc" = 0x29; "Backspace" = 0x2A; "Tab" = 0x2B; "Space" = 0x2C
    "Minus" = 0x2D; "Equal" = 0x2E; "LeftBracket" = 0x2F; "RightBracket" = 0x30
    "Backslash" = 0x31; "Semicolon" = 0x33; "Quote" = 0x34; "Grave" = 0x35
    "Comma" = 0x36; "Period" = 0x37; "Slash" = 0x38; "CapsLock" = 0x39
    "F1" = 0x3A; "F2" = 0x3B; "F3" = 0x3C; "F4" = 0x3D; "F5" = 0x3E; "F6" = 0x3F
    "F7" = 0x40; "F8" = 0x41; "F9" = 0x42; "F10" = 0x43; "F11" = 0x44; "F12" = 0x45
    "PrintScreen" = 0x46; "ScrollLock" = 0x47; "Pause" = 0x48
    "Insert" = 0x49; "Home" = 0x4A; "PageUp" = 0x4B; "Delete" = 0x4C; "End" = 0x4D; "PageDown" = 0x4E
    "Right" = 0x4F; "Left" = 0x50; "Down" = 0x51; "Up" = 0x52; "NumLock" = 0x53
    "KP_Divide" = 0x54; "KP_Multiply" = 0x55; "KP_Subtract" = 0x56; "KP_Add" = 0x57; "KP_Enter" = 0x58
    "KP_1" = 0x59; "KP_2" = 0x5A; "KP_3" = 0x5B; "KP_4" = 0x5C; "KP_5" = 0x5D
    "KP_6" = 0x5E; "KP_7" = 0x5F; "KP_8" = 0x60; "KP_9" = 0x61; "KP_0" = 0x62; "KP_Decimal" = 0x63
    "F13" = 0x68; "F14" = 0x69; "F15" = 0x6A; "F16" = 0x6B; "F17" = 0x6C; "F18" = 0x6D
    "F19" = 0x6E; "F20" = 0x6F; "F21" = 0x70; "F22" = 0x71; "F23" = 0x72; "F24" = 0x73
}

$ModMap = @{
    "l_ctrl"  = 0x01; "ctrl"  = 0x01
    "l_shift" = 0x02; "shift" = 0x02
    "l_alt"   = 0x04; "alt"   = 0x04
    "l_win"   = 0x08; "win"   = 0x08
    "r_ctrl"  = 0x10; "r_shift" = 0x20; "r_alt" = 0x40; "r_win" = 0x80
}

function Resolve-HidUsage([string]$name) {
    if ([string]::IsNullOrWhiteSpace($name) -or $name -ieq "none") { return [byte]0x00 }
    foreach ($k in $KeyMap.Keys) {
        if ($k -ieq $name) { return [byte]$KeyMap[$k] }
    }
    throw "Unknown key '$name'. Supported keys: $($KeyMap.Keys -join ', ')"
}

function Resolve-ModMask([string[]]$mods) {
    [byte]$mask = 0
    foreach ($m in $mods) {
        if ([string]::IsNullOrWhiteSpace($m)) { continue }
        $key = $m.ToLowerInvariant()
        if (-not $ModMap.ContainsKey($key)) {
            throw "Unknown modifier '$m'. Supported modifiers: l_ctrl, l_shift, l_alt, l_win, r_ctrl, r_shift, r_alt, r_win"
        }
        $mask = $mask -bor [byte]$ModMap[$key]
    }
    return $mask
}

function Format-SwitchBytes([byte[]]$b) {
    $type = $b[1]
    if ($type -eq 0) { return "unconfigured" }
    if ($type -eq 1 -or $type -eq 0x81) {
        $mods = @()
        if ($b[2] -band 0x01) { $mods += "l_ctrl" }
        if ($b[2] -band 0x02) { $mods += "l_shift" }
        if ($b[2] -band 0x04) { $mods += "l_alt" }
        if ($b[2] -band 0x08) { $mods += "l_win" }
        if ($b[2] -band 0x10) { $mods += "r_ctrl" }
        if ($b[2] -band 0x20) { $mods += "r_shift" }
        if ($b[2] -band 0x40) { $mods += "r_alt" }
        if ($b[2] -band 0x80) { $mods += "r_win" }
        $kName = ("0x{0:X2}" -f $b[3])
        foreach ($k in $KeyMap.Keys) {
            if ([byte]$KeyMap[$k] -eq $b[3]) { $kName = $k; break }
        }
        $mode = if ($type -eq 0x81) { " (single-shot)" } else { "" }
        if ($mods.Count -gt 0) { return ($mods -join "+") + "+" + $kName + $mode }
        return $kName + $mode
    }
    if ($type -eq 2) { return "mouse (btn=0x$($b[4].ToString('X2')))" }
    return "raw=" + ([BitConverter]::ToString($b))
}

Add-Type @"
using System;
using System.Runtime.InteropServices;
using System.Threading;
using Microsoft.Win32.SafeHandles;

public class FootSwitchHidClient {
    const uint DIGCF_PRESENT = 0x02;
    const uint DIGCF_DEVICEINTERFACE = 0x10;
    const uint GENERIC_READ = 0x80000000;
    const uint GENERIC_WRITE = 0x40000000;
    const uint FILE_SHARE_READ = 0x1;
    const uint FILE_SHARE_WRITE = 0x2;
    const uint OPEN_EXISTING = 3;

    [StructLayout(LayoutKind.Sequential)]
    struct SP_DEVICE_INTERFACE_DATA {
        public int cbSize;
        public Guid InterfaceClassGuid;
        public int Flags;
        public IntPtr Reserved;
    }

    [DllImport("hid.dll")] static extern void HidD_GetHidGuid(out Guid hidGuid);
    [DllImport("setupapi.dll", SetLastError = true)] static extern IntPtr SetupDiGetClassDevs(ref Guid ClassGuid, IntPtr Enumerator, IntPtr hwndParent, uint Flags);
    [DllImport("setupapi.dll", SetLastError = true)] static extern bool SetupDiEnumDeviceInterfaces(IntPtr DeviceInfoSet, IntPtr DeviceInfoData, ref Guid InterfaceClassGuid, uint MemberIndex, ref SP_DEVICE_INTERFACE_DATA DeviceInterfaceData);
    [DllImport("setupapi.dll", SetLastError = true, CharSet = CharSet.Unicode)] static extern bool SetupDiGetDeviceInterfaceDetail(IntPtr DeviceInfoSet, ref SP_DEVICE_INTERFACE_DATA DeviceInterfaceData, IntPtr DeviceInterfaceDetailData, uint DeviceInterfaceDetailDataSize, out uint RequiredSize, IntPtr DeviceInfoData);
    [DllImport("setupapi.dll", SetLastError = true)] static extern bool SetupDiDestroyDeviceInfoList(IntPtr DeviceInfoSet);
    [DllImport("kernel32.dll", SetLastError = true, CharSet = CharSet.Unicode)] static extern SafeFileHandle CreateFile(string lpFileName, uint dwDesiredAccess, uint dwShareMode, IntPtr lpSecurityAttributes, uint dwCreationDisposition, uint dwFlagsAndAttributes, IntPtr hTemplateFile);
    [DllImport("kernel32.dll", SetLastError = true)] static extern bool WriteFile(SafeFileHandle hFile, byte[] lpBuffer, uint nNumberOfBytesToWrite, out uint lpNumberOfBytesWritten, IntPtr lpOverlapped);
    [DllImport("kernel32.dll", SetLastError = true)] static extern bool ReadFile(SafeFileHandle hFile, byte[] lpBuffer, uint nNumberOfBytesToRead, out uint lpNumberOfBytesRead, IntPtr lpOverlapped);
    [DllImport("kernel32.dll", SetLastError = true)] static extern bool CancelIoEx(SafeFileHandle hFile, IntPtr lpOverlapped);

    static string FindConfigPath(string vid, string pid) {
        string vidNeedle = "vid_" + vid;
        string pidNeedle = "pid_" + pid;
        Guid hidGuid;
        HidD_GetHidGuid(out hidGuid);
        IntPtr devInfo = SetupDiGetClassDevs(ref hidGuid, IntPtr.Zero, IntPtr.Zero, DIGCF_PRESENT | DIGCF_DEVICEINTERFACE);
        try {
            var ifData = new SP_DEVICE_INTERFACE_DATA();
            ifData.cbSize = Marshal.SizeOf(ifData);
            uint idx = 0;
            while (SetupDiEnumDeviceInterfaces(devInfo, IntPtr.Zero, ref hidGuid, idx++, ref ifData)) {
                uint reqSize = 0;
                SetupDiGetDeviceInterfaceDetail(devInfo, ref ifData, IntPtr.Zero, 0, out reqSize, IntPtr.Zero);
                IntPtr detailBuf = Marshal.AllocHGlobal((int)reqSize);
                try {
                    Marshal.WriteInt32(detailBuf, IntPtr.Size == 8 ? 8 : 6);
                    if (SetupDiGetDeviceInterfaceDetail(devInfo, ref ifData, detailBuf, reqSize, out reqSize, IntPtr.Zero)) {
                        string path = Marshal.PtrToStringUni(IntPtr.Add(detailBuf, 4));
                        if (path.IndexOf(vidNeedle, StringComparison.OrdinalIgnoreCase) >= 0 &&
                            path.IndexOf(pidNeedle, StringComparison.OrdinalIgnoreCase) >= 0 &&
                            path.IndexOf("mi_01", StringComparison.OrdinalIgnoreCase) >= 0) {
                            return path;
                        }
                    }
                } finally { Marshal.FreeHGlobal(detailBuf); }
            }
        } finally { SetupDiDestroyDeviceInfoList(devInfo); }
        return null;
    }

    static void UsbWrite(SafeFileHandle h, byte[] payload8) {
        byte[] buf = new byte[9];
        buf[0] = 0x00;
        Array.Copy(payload8, 0, buf, 1, 8);
        uint written = 0;
        if (!WriteFile(h, buf, 9, out written, IntPtr.Zero))
            throw new Exception("WriteFile failed with Win32 error " + Marshal.GetLastWin32Error());
        Thread.Sleep(30);
    }

    static byte[] UsbRead(SafeFileHandle h) {
        byte[] resp = new byte[9];
        uint read = 0; bool ok = false; int err = 0;
        var t = new Thread(() => {
            ok = ReadFile(h, resp, 9, out read, IntPtr.Zero);
            if (!ok) err = Marshal.GetLastWin32Error();
        });
        t.IsBackground = true; t.Start();
        if (!t.Join(2000)) {
            CancelIoEx(h, IntPtr.Zero); t.Join(500);
            throw new Exception("ReadFile timed out");
        }
        if (!ok) throw new Exception("ReadFile failed with Win32 error " + err);
        byte[] payload = new byte[8];
        Array.Copy(resp, 1, payload, 0, 8);
        return payload;
    }

    public static byte[][] ReadAll(string vid, string pid) {
        string path = FindConfigPath(vid, pid);
        if (path == null) throw new Exception("FootSwitch config interface not found for VID=" + vid + " PID=" + pid);
        byte[][] results = new byte[3][];
        using (var h = CreateFile(path, GENERIC_READ | GENERIC_WRITE, FILE_SHARE_READ | FILE_SHARE_WRITE, IntPtr.Zero, OPEN_EXISTING, 0, IntPtr.Zero)) {
            if (h.IsInvalid) throw new Exception("CreateFile failed with Win32 error " + Marshal.GetLastWin32Error());
            for (int i = 0; i < 3; i++) {
                UsbWrite(h, new byte[] { 0x01, 0x82, 0x08, (byte)(i + 1), 0x00, 0x00, 0x00, 0x00 });
                results[i] = UsbRead(h);
            }
        }
        return results;
    }

    public static void WriteAll(string vid, string pid, byte[] modMasks, byte[] keyUsages) {
        string path = FindConfigPath(vid, pid);
        if (path == null) throw new Exception("FootSwitch config interface not found for VID=" + vid + " PID=" + pid);
        using (var h = CreateFile(path, GENERIC_READ | GENERIC_WRITE, FILE_SHARE_READ | FILE_SHARE_WRITE, IntPtr.Zero, OPEN_EXISTING, 0, IntPtr.Zero)) {
            if (h.IsInvalid) throw new Exception("CreateFile failed with Win32 error " + Marshal.GetLastWin32Error());
            UsbWrite(h, new byte[] { 0x01, 0x80, 0x08, 0x00, 0x00, 0x00, 0x00, 0x00 });
            Thread.Sleep(1000);
            for (int i = 0; i < 3; i++) {
                byte type = (modMasks[i] != 0 || keyUsages[i] != 0) ? (byte)0x01 : (byte)0x00;
                UsbWrite(h, new byte[] { 0x01, 0x81, 0x08, (byte)(i + 1), 0x00, 0x00, 0x00, 0x00 });
                UsbWrite(h, new byte[] { 0x08, type, modMasks[i], keyUsages[i], 0x00, 0x00, 0x00, 0x00 });
            }
        }
        Thread.Sleep(200);
    }
}
"@

$vid = "3553"
$pidHex = "b001"
$cfg = $null
if (Test-Path $ConfigPath) {
    $cfg = Get-Content -Raw $ConfigPath | ConvertFrom-Json
    if ($cfg.vid) { $vid = [string]$cfg.vid }
    if ($cfg.pid) { $pidHex = [string]$cfg.pid }
}

if ($Read) {
    $rows = [FootSwitchHidClient]::ReadAll($vid, $pidHex)
    for ($i = 0; $i -lt 3; $i++) {
        Write-Host ("Switch {0}: {1,-24} [{2}]" -f ($i + 1), (Format-SwitchBytes $rows[$i]), ([BitConverter]::ToString($rows[$i])))
    }
    exit 0
}

[byte[]]$mods = @(0, 0, 0)
[byte[]]$keys = @(0, 0, 0)

if (-not [string]::IsNullOrWhiteSpace($Key)) {
    $u = Resolve-HidUsage $Key
    $m = Resolve-ModMask $Modifiers
    for ($i = 0; $i -lt 3; $i++) { $mods[$i] = $m; $keys[$i] = $u }
    Write-Host "Flashing all 3 switch slots to $Key..."
} else {
    if ($null -eq $cfg) { throw "Config file not found at $ConfigPath and no -Key specified." }
    $slotNames = @("switch1", "switch2", "switch3")
    for ($i = 0; $i -lt 3; $i++) {
        $slot = $cfg.switches.($slotNames[$i])
        if ($null -ne $slot) {
            $keys[$i] = Resolve-HidUsage ([string]$slot.key)
            $mods[$i] = Resolve-ModMask ([string[]]$slot.modifiers)
        }
    }
    Write-Host "Applying switch mappings from $ConfigPath..."
}

[FootSwitchHidClient]::WriteAll($vid, $pidHex, $mods, $keys)

$verify = [FootSwitchHidClient]::ReadAll($vid, $pidHex)
for ($i = 0; $i -lt 3; $i++) {
    Write-Host ("Switch {0}: {1,-24} [{2}]" -f ($i + 1), (Format-SwitchBytes $verify[$i]), ([BitConverter]::ToString($verify[$i])))
}
