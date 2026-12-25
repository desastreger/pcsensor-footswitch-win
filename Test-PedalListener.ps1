<#
.SYNOPSIS
    Simple live keyboard event listener to verify your foot pedal's key-down,
    hold duration, and key-up release behavior on Windows.
#>
param(
    [int]$TimeoutSec = 30
)

Add-Type @"
using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Runtime.InteropServices;

public class PedalKeyTester {
    const int WH_KEYBOARD_LL = 13;
    const int WM_KEYDOWN = 0x0100;
    const int WM_KEYUP = 0x0101;
    const int WM_SYSKEYDOWN = 0x0104;
    const int WM_SYSKEYUP = 0x0105;

    [StructLayout(LayoutKind.Sequential)]
    struct KBDLLHOOKSTRUCT { public uint vkCode; public uint scanCode; public uint flags; public uint time; public IntPtr dwExtraInfo; }
    [StructLayout(LayoutKind.Sequential)]
    struct MSG { public IntPtr hwnd; public uint message; public IntPtr wParam; public IntPtr lParam; public uint time; public int ptX; public int ptY; }

    delegate IntPtr LowLevelKeyboardProc(int nCode, IntPtr wParam, IntPtr lParam);
    [DllImport("user32.dll", SetLastError = true)] static extern IntPtr SetWindowsHookEx(int idHook, LowLevelKeyboardProc lpfn, IntPtr hMod, uint dwThreadId);
    [DllImport("user32.dll", SetLastError = true)] static extern bool UnhookWindowsHookEx(IntPtr hhk);
    [DllImport("user32.dll")] static extern IntPtr CallNextHookEx(IntPtr hhk, int nCode, IntPtr wParam, IntPtr lParam);
    [DllImport("kernel32.dll", CharSet = CharSet.Unicode)] static extern IntPtr GetModuleHandle(string lpModuleName);
    [DllImport("user32.dll")] static extern bool PeekMessage(out MSG lpMsg, IntPtr hWnd, uint wMsgFilterMin, uint wMsgFilterMax, uint wRemoveMsg);
    [DllImport("user32.dll")] static extern bool TranslateMessage(ref MSG lpMsg);
    [DllImport("user32.dll")] static extern IntPtr DispatchMessage(ref MSG lpMsg);

    static IntPtr _hookId = IntPtr.Zero;
    static LowLevelKeyboardProc _proc;
    static Dictionary<uint, long> _downAt = new Dictionary<uint, long>();
    static Dictionary<uint, int> _downCount = new Dictionary<uint, int>();
    static Stopwatch _sw = Stopwatch.StartNew();

    static string VkName(uint vk) {
        if (vk >= 0x70 && vk <= 0x87) return "F" + (vk - 0x6F);
        if (vk >= 0x30 && vk <= 0x39) return ((char)vk).ToString();
        if (vk >= 0x41 && vk <= 0x5A) return ((char)vk).ToString();
        if (vk == 0x6A) return "KP_Multiply";
        if (vk == 0x6F) return "KP_Divide";
        if (vk == 0x13) return "Pause";
        if (vk == 0x91) return "ScrollLock";
        return "VK_0x" + vk.ToString("X2");
    }

    static IntPtr HookCallback(int nCode, IntPtr wParam, IntPtr lParam) {
        if (nCode >= 0) {
            int msg = wParam.ToInt32();
            var info = (KBDLLHOOKSTRUCT)Marshal.PtrToStructure(lParam, typeof(KBDLLHOOKSTRUCT));
            long now = _sw.ElapsedMilliseconds;
            string ts = DateTime.Now.ToString("HH:mm:ss.fff");
            string name = VkName(info.vkCode);

            if (msg == WM_KEYDOWN || msg == WM_SYSKEYDOWN) {
                if (!_downAt.ContainsKey(info.vkCode)) {
                    _downAt[info.vkCode] = now;
                    _downCount[info.vkCode] = 1;
                    Console.WriteLine("[{0}] DOWN  {1,-12} (VK=0x{2:X2} scan=0x{3:X2})", ts, name, info.vkCode, info.scanCode);
                    Console.Out.Flush();
                } else {
                    _downCount[info.vkCode]++;
                }
            } else if (msg == WM_KEYUP || msg == WM_SYSKEYUP) {
                long held = _downAt.ContainsKey(info.vkCode) ? (now - _downAt[info.vkCode]) : -1;
                int cnt = _downCount.ContainsKey(info.vkCode) ? _downCount[info.vkCode] : 0;
                _downAt.Remove(info.vkCode);
                _downCount.Remove(info.vkCode);
                Console.WriteLine("[{0}] UP    {1,-12} (VK=0x{2:X2} scan=0x{3:X2}) held={4}ms repeats={5}", ts, name, info.vkCode, info.scanCode, held, Math.Max(0, cnt - 1));
                Console.Out.Flush();
            }
        }
        return CallNextHookEx(_hookId, nCode, wParam, lParam);
    }

    public static void Run(int timeoutSec) {
        _proc = HookCallback;
        using (var curProc = Process.GetCurrentProcess())
        using (var curMod = curProc.MainModule) {
            _hookId = SetWindowsHookEx(WH_KEYBOARD_LL, _proc, GetModuleHandle(curMod.ModuleName), 0);
        }
        if (_hookId == IntPtr.Zero) throw new Exception("SetWindowsHookEx failed: " + Marshal.GetLastWin32Error());
        Console.WriteLine("Listening for {0}s (Ctrl+C to stop) — press and hold your pedal, then release...", timeoutSec);
        try {
            long endMs = timeoutSec * 1000L;
            MSG msg;
            while (_sw.ElapsedMilliseconds < endMs) {
                while (PeekMessage(out msg, IntPtr.Zero, 0, 0, 1)) {
                    TranslateMessage(ref msg);
                    DispatchMessage(ref msg);
                }
                System.Threading.Thread.Sleep(5);
            }
        } finally {
            UnhookWindowsHookEx(_hookId);
        }
    }
}
"@

[PedalKeyTester]::Run($TimeoutSec)
