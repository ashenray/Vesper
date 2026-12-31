using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Globalization;
using System.IO;
using System.Management;
using System.Net;
using System.Reflection;
using System.Runtime.InteropServices;
using System.Text;
using System.Text.RegularExpressions;
using System.Threading;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Input;
using System.Windows.Interop;
using System.Windows.Media;
using System.Windows.Media.Effects;
using System.Windows.Shapes;
using System.Windows.Threading;
using Microsoft.Win32;
using Drawing = System.Drawing;
using WinForms = System.Windows.Forms;

[assembly: AssemblyTitle("Vesper")]
[assembly: AssemblyDescription("Native Display Controller for Windows")]
[assembly: AssemblyProduct("Vesper")]
[assembly: AssemblyVersion("1.3.1.0")]

namespace VesperWindows
{
    // =========================================================================
    // 1. Localization (Auto-follows Windows System UI Language: en / zh-Hans / zh-Hant)
    // =========================================================================
    internal static class Loc
    {
        private static readonly Dictionary<string, string> En = new Dictionary<string, string>();
        private static readonly Dictionary<string, string> ZhHans = new Dictionary<string, string>();
        private static readonly Dictionary<string, string> ZhHant = new Dictionary<string, string>();
        private static Dictionary<string, string> Active;

        static Loc()
        {
            // English
            En["refresh.help"] = "Refresh Displays";
            En["quit.help"] = "Quit Vesper";
            En["display.external.default"] = "External Display";
            En["display.builtin.default"] = "Built-in Display";
            En["backend.ddc"] = "DDC";
            En["backend.soft"] = "Soft";
            En["builtin.wake"] = "Wake Display";
            En["builtin.blackout"] = "Blackout";
            En["builtin.off"] = "Off";
            En["preset.office"] = "Work";
            En["preset.reading"] = "Write";
            En["preset.cinema"] = "Cinema";
            En["preset.night"] = "Night";
            En["toggle.sync"] = "Sync";
            En["toggle.sunset"] = "Sunset";
            En["toggle.awake"] = "Awake";
            En["more.hide"] = "Hide Controls";
            En["more.show"] = "Contrast · Dimmer · Input · Settings";
            En["more.show.simple"] = "Dimmer · Settings";
            En["contrast.value"] = "Contrast {0}%";
            En["dimmer.on"] = "Dim -{0}%";
            En["dimmer.off"] = "Dim Off";
            En["input.label"] = "Input";
            En["launch.at.login"] = "Launch Vesper at Login";
            En["update.label"] = "Updates";
            En["update.check"] = "Check";
            En["update.checking"] = "Checking...";
            En["update.uptodate"] = "Up to date";
            En["update.failed"] = "Unable to check";
            En["update.download"] = "Update {0}";
            En["update.available.help"] = "New version {0} available — Click to download on GitHub";
            En["hint.gestures"] = "Tray click to toggle · Ctrl+Alt+Up/Down/B";
            En["hint.gestures.single"] = "Tray click to toggle · Ctrl+Alt+Up/Down";
            En["tray.open"] = "Open Vesper";
            En["tray.blackout"] = "Toggle Laptop Blackout";
            En["tray.refresh"] = "Refresh Displays";
            En["tray.quit"] = "Quit Vesper";
            En["hud.sync.title"] = "Synced Displays";
            En["hud.dimmer.title"] = "Night Dimmer";
            En["hud.dimmer.subtitle"] = "Dim {0}%";
            En["hud.input.title"] = "Input Source";
            En["hud.builtin.wake.title"] = "Built-in Display On";
            En["hud.builtin.off.title"] = "Built-in Display Off";
            En["hud.builtin.off.subtitle"] = "Press Ctrl+Alt+B to wake";
            En["hud.preset.title"] = "Vesper · {0}";
            En["hud.preset.night.subtitle"] = "0% Backlight + {0}% Dim";
            En["hud.preset.normal.subtitle"] = "Brightness {0}% · Contrast {1}%";
            En["hud.preset.simple.subtitle"] = "Brightness {0}%";
            En["hud.sunset.on.title"] = "Sunset Auto-Dim On";
            En["hud.sunset.on.subtitle"] = "{0} · Displays -> {1}%";
            En["hud.sunset.off.title"] = "Sunset Auto-Dim Off";
            En["hud.sunset.off.subtitle"] = "Manual brightness restored";

            // Simplified Chinese
            ZhHans["refresh.help"] = "刷新显示器状态";
            ZhHans["quit.help"] = "退出 Vesper";
            ZhHans["display.external.default"] = "外接显示器";
            ZhHans["display.builtin.default"] = "笔记本内置屏";
            ZhHans["backend.ddc"] = "DDC";
            ZhHans["backend.soft"] = "软件";
            ZhHans["builtin.wake"] = "点亮副屏";
            ZhHans["builtin.blackout"] = "熄灭副屏";
            ZhHans["builtin.off"] = "熄屏";
            ZhHans["preset.office"] = "办公";
            ZhHans["preset.reading"] = "写作";
            ZhHans["preset.cinema"] = "观影";
            ZhHans["preset.night"] = "深夜";
            ZhHans["toggle.sync"] = "联动";
            ZhHans["toggle.sunset"] = "日落";
            ZhHans["toggle.awake"] = "常亮";
            ZhHans["more.hide"] = "收起更多控制";
            ZhHans["more.show"] = "对比度 · 暗膜 · 输入源 · 设置";
            ZhHans["more.show.simple"] = "暗膜 · 设置";
            ZhHans["contrast.value"] = "对比 {0}%";
            ZhHans["dimmer.on"] = "暗膜 -{0}%";
            ZhHans["dimmer.off"] = "暗膜 关";
            ZhHans["input.label"] = "输入源";
            ZhHans["launch.at.login"] = "开机自动启动 Vesper";
            ZhHans["update.label"] = "软件更新";
            ZhHans["update.check"] = "检查更新";
            ZhHans["update.checking"] = "检查中...";
            ZhHans["update.uptodate"] = "已是最新";
            ZhHans["update.failed"] = "检查失败";
            ZhHans["update.download"] = "升级 {0}";
            ZhHans["update.available.help"] = "发现新版本 {0} — 点击前往 GitHub 下载";
            ZhHans["hint.gestures"] = "点击托盘图标展开 · Ctrl+Alt+↑/↓/B";
            ZhHans["hint.gestures.single"] = "点击托盘图标展开 · Ctrl+Alt+↑/↓";
            ZhHans["tray.open"] = "打开 Vesper";
            ZhHans["tray.blackout"] = "熄灭/点亮笔记本屏幕";
            ZhHans["tray.refresh"] = "刷新显示器";
            ZhHans["tray.quit"] = "退出 Vesper";
            ZhHans["hud.sync.title"] = "多屏同步";
            ZhHans["hud.dimmer.title"] = "暮色暗膜";
            ZhHans["hud.dimmer.subtitle"] = "暗度 {0}%";
            ZhHans["hud.input.title"] = "切换输入源";
            ZhHans["hud.builtin.wake.title"] = "内置屏已点亮";
            ZhHans["hud.builtin.off.title"] = "已熄灭内置屏";
            ZhHans["hud.builtin.off.subtitle"] = "按 Ctrl+Alt+B 恢复";
            ZhHans["hud.preset.title"] = "Vesper · {0}";
            ZhHans["hud.preset.night.subtitle"] = "0% 背光 + {0}% 暗膜";
            ZhHans["hud.preset.normal.subtitle"] = "亮度 {0}% · 对比 {1}%";
            ZhHans["hud.preset.simple.subtitle"] = "亮度 {0}%";
            ZhHans["hud.sunset.on.title"] = "日落护眼已开启";
            ZhHans["hud.sunset.on.subtitle"] = "当前 {0} · 屏幕同步至 {1}%";
            ZhHans["hud.sunset.off.title"] = "日落自动渐变已关闭";
            ZhHans["hud.sunset.off.subtitle"] = "恢复手动调节";

            // Traditional Chinese
            ZhHant["refresh.help"] = "重新整理顯示器狀態";
            ZhHant["quit.help"] = "結束 Vesper";
            ZhHant["display.external.default"] = "外接顯示器";
            ZhHant["display.builtin.default"] = "筆電內建螢幕";
            ZhHant["backend.ddc"] = "DDC";
            ZhHant["backend.soft"] = "軟體";
            ZhHant["builtin.wake"] = "點亮副螢幕";
            ZhHant["builtin.blackout"] = "關閉副螢幕";
            ZhHant["builtin.off"] = "關閉";
            ZhHant["preset.office"] = "辦公";
            ZhHant["preset.reading"] = "寫作";
            ZhHant["preset.cinema"] = "觀影";
            ZhHant["preset.night"] = "深夜";
            ZhHant["toggle.sync"] = "連動";
            ZhHant["toggle.sunset"] = "日落";
            ZhHant["toggle.awake"] = "常亮";
            ZhHant["more.hide"] = "收起更多控制";
            ZhHant["more.show"] = "對比度 · 暗膜 · 輸入源 · 設定";
            ZhHant["more.show.simple"] = "暗膜 · 設定";
            ZhHant["contrast.value"] = "對比 {0}%";
            ZhHant["dimmer.on"] = "暗膜 -{0}%";
            ZhHant["dimmer.off"] = "暗膜 關";
            ZhHant["input.label"] = "輸入源";
            ZhHant["launch.at.login"] = "開機自動啟動 Vesper";
            ZhHant["update.label"] = "軟體更新";
            ZhHant["update.check"] = "檢查更新";
            ZhHant["update.checking"] = "檢查中...";
            ZhHant["update.uptodate"] = "已是最新";
            ZhHant["update.failed"] = "檢查失敗";
            ZhHant["update.download"] = "升級 {0}";
            ZhHant["update.available.help"] = "發現新版本 {0} — 點擊前往 GitHub 下載";
            ZhHant["hint.gestures"] = "點擊系統列圖示展開 · Ctrl+Alt+↑/↓/B";
            ZhHant["hint.gestures.single"] = "點擊系統列圖示展開 · Ctrl+Alt+↑/↓";
            ZhHant["tray.open"] = "開啟 Vesper";
            ZhHant["tray.blackout"] = "關閉/點亮筆電螢幕";
            ZhHant["tray.refresh"] = "重新整理顯示器";
            ZhHant["tray.quit"] = "結束 Vesper";
            ZhHant["hud.sync.title"] = "多螢幕同步";
            ZhHant["hud.dimmer.title"] = "暮色暗膜";
            ZhHant["hud.dimmer.subtitle"] = "暗度 {0}%";
            ZhHant["hud.input.title"] = "切換輸入源";
            ZhHant["hud.builtin.wake.title"] = "內建螢幕已點亮";
            ZhHant["hud.builtin.off.title"] = "已關閉內建螢幕";
            ZhHant["hud.builtin.off.subtitle"] = "按 Ctrl+Alt+B 恢復";
            ZhHant["hud.preset.title"] = "Vesper · {0}";
            ZhHant["hud.preset.night.subtitle"] = "0% 背光 + {0}% 暗膜";
            ZhHant["hud.preset.normal.subtitle"] = "亮度 {0}% · 對比 {1}%";
            ZhHant["hud.preset.simple.subtitle"] = "亮度 {0}%";
            ZhHant["hud.sunset.on.title"] = "日落護眼已開啟";
            ZhHant["hud.sunset.on.subtitle"] = "目前 {0} · 螢幕同步至 {1}%";
            ZhHant["hud.sunset.off.title"] = "日落自動漸變已關閉";
            ZhHant["hud.sunset.off.subtitle"] = "恢復手動調節";

            string name = CultureInfo.CurrentUICulture.Name.ToLowerInvariant();
            if (name.StartsWith("zh-tw") || name.StartsWith("zh-hk") || name.StartsWith("zh-mo") || name.Contains("hant"))
            {
                Active = ZhHant;
            }
            else if (name.StartsWith("zh"))
            {
                Active = ZhHans;
            }
            else
            {
                Active = En;
            }
        }

        public static string Get(string key)
        {
            string val;
            if (Active.TryGetValue(key, out val)) return val;
            if (En.TryGetValue(key, out val)) return val;
            return key;
        }

        public static string Format(string key, params object[] args)
        {
            return string.Format(CultureInfo.CurrentUICulture, Get(key), args);
        }
    }

    // =========================================================================
    // 2. Native Windows System Theme & Accent Color
    // =========================================================================
    internal sealed class SystemTheme
    {
        public bool IsDark;
        public Color Accent;
        public Color WindowBg;
        public Color CardBg;
        public Color CardBorder;
        public Color TextPrimary;
        public Color TextSecondary;
        public Color TextTertiary;
        public Color TrackBg;
        public Color PillBg;
        public Color SliderFill;
        public Color SegmentThumb;
        public Color CardActiveBg;

        public static SystemTheme ReadCurrent()
        {
            SystemTheme t = new SystemTheme();
            t.IsDark = ReadIsDarkMode();
            t.Accent = ReadAccentColor();
            if (t.IsDark)
            {
                t.WindowBg = Color.FromArgb(246, 32, 33, 36);
                t.CardBg = Color.FromArgb(145, 48, 49, 54);
                t.CardActiveBg = Color.FromArgb(180, 62, 64, 70);
                t.CardBorder = Color.FromArgb(42, 255, 255, 255);
                t.TextPrimary = Color.FromRgb(244, 245, 247);
                t.TextSecondary = Color.FromRgb(162, 165, 174);
                t.TextTertiary = Color.FromRgb(118, 122, 130);
                t.TrackBg = Color.FromArgb(72, 0, 0, 0);
                t.PillBg = Color.FromArgb(24, 255, 255, 255);
                t.SegmentThumb = Color.FromArgb(46, 255, 255, 255);
                t.SliderFill = Color.FromArgb(242, 255, 255, 255);
            }
            else
            {
                t.WindowBg = Color.FromArgb(248, 242, 243, 246);
                t.CardBg = Color.FromArgb(205, 255, 255, 255);
                t.CardActiveBg = Color.FromArgb(245, 255, 255, 255);
                t.CardBorder = Color.FromArgb(24, 0, 0, 0);
                t.TextPrimary = Color.FromRgb(28, 28, 30);
                t.TextSecondary = Color.FromRgb(104, 106, 114);
                t.TextTertiary = Color.FromRgb(142, 144, 152);
                t.TrackBg = Color.FromArgb(20, 0, 0, 0);
                t.PillBg = Color.FromArgb(15, 0, 0, 0);
                t.SegmentThumb = Color.FromRgb(255, 255, 255);
                t.SliderFill = Color.FromRgb(255, 255, 255);
            }
            return t;
        }

        private static bool ReadIsDarkMode()
        {
            try
            {
                using (RegistryKey key = Registry.CurrentUser.OpenSubKey(@"Software\Microsoft\Windows\CurrentVersion\Themes\Personalize"))
                {
                    if (key != null)
                    {
                        object v = key.GetValue("AppsUseLightTheme");
                        if (v is int) return ((int)v) == 0;
                    }
                }
            }
            catch { }
            return true;
        }

        private static Color ReadAccentColor()
        {
            try
            {
                using (RegistryKey key = Registry.CurrentUser.OpenSubKey(@"Software\Microsoft\Windows\DWM"))
                {
                    if (key != null)
                    {
                        object raw = key.GetValue("AccentColor");
                        if (raw is int)
                        {
                            uint abgr = unchecked((uint)(int)raw);
                            byte r = (byte)(abgr & 0xFF);
                            byte g = (byte)((abgr >> 8) & 0xFF);
                            byte b = (byte)((abgr >> 16) & 0xFF);
                            return Color.FromRgb(r, g, b);
                        }
                        object col = key.GetValue("ColorizationColor");
                        if (col is int)
                        {
                            uint argb = unchecked((uint)(int)col);
                            byte r = (byte)((argb >> 16) & 0xFF);
                            byte g = (byte)((argb >> 8) & 0xFF);
                            byte b = (byte)(argb & 0xFF);
                            return Color.FromRgb(r, g, b);
                        }
                    }
                }
            }
            catch { }
            return Color.FromRgb(0, 120, 212); // Windows Fluent Blue fallback
        }
    }

    // =========================================================================
    // 3. Win32 Native P/Invoke (DDC/CI dxva2, Monitors, HotKeys, KeepAwake, DPI)
    // =========================================================================
    internal static class NativeWin32
    {
        public const int GWL_EXSTYLE = -20;
        public const int WS_EX_TRANSPARENT = 0x00000020;
        public const int WS_EX_TOOLWINDOW = 0x00000080;
        public const int WS_EX_NOACTIVATE = 0x08000000;

        public const uint MOD_ALT = 0x0001;
        public const uint MOD_CONTROL = 0x0002;
        public const uint VK_UP = 0x26;
        public const uint VK_DOWN = 0x28;
        public const uint VK_B = 0x42;
        public const int WM_HOTKEY = 0x0312;

        public const uint ES_CONTINUOUS = 0x80000000;
        public const uint ES_SYSTEM_REQUIRED = 0x00000001;
        public const uint ES_DISPLAY_REQUIRED = 0x00000002;

        public delegate bool MonitorEnumDelegate(IntPtr hMonitor, IntPtr hdcMonitor, ref RECT lprcMonitor, IntPtr dwData);

        [StructLayout(LayoutKind.Sequential)]
        public struct RECT
        {
            public int Left;
            public int Top;
            public int Right;
            public int Bottom;
        }

        [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
        public struct MONITORINFOEX
        {
            public int cbSize;
            public RECT rcMonitor;
            public RECT rcWork;
            public uint dwFlags;
            [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 32)]
            public string szDevice;
        }

        [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
        public struct DISPLAY_DEVICE
        {
            public int cb;
            [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 32)]
            public string DeviceName;
            [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 128)]
            public string DeviceString;
            public uint StateFlags;
            [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 128)]
            public string DeviceID;
            [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 128)]
            public string DeviceKey;
        }

        [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
        public struct PHYSICAL_MONITOR
        {
            public IntPtr hPhysicalMonitor;
            [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 128)]
            public string szPhysicalMonitorDescription;
        }

        [DllImport("user32.dll")]
        public static extern bool EnumDisplayMonitors(IntPtr hdc, IntPtr lprcClip, MonitorEnumDelegate lpfnEnum, IntPtr dwData);

        [DllImport("user32.dll", CharSet = CharSet.Unicode)]
        public static extern bool GetMonitorInfo(IntPtr hMonitor, ref MONITORINFOEX lpmi);

        [DllImport("user32.dll", CharSet = CharSet.Unicode)]
        public static extern bool EnumDisplayDevices(string lpDevice, uint iDevNum, ref DISPLAY_DEVICE lpDisplayDevice, uint dwFlags);

        [DllImport("dxva2.dll", SetLastError = true)]
        public static extern bool GetNumberOfPhysicalMonitorsFromHMONITOR(IntPtr hMonitor, out uint pdwNumberOfPhysicalMonitors);

        [DllImport("dxva2.dll", SetLastError = true)]
        public static extern bool GetPhysicalMonitorsFromHMONITOR(IntPtr hMonitor, uint dwPhysicalMonitorArraySize, [Out] PHYSICAL_MONITOR[] pPhysicalMonitorArray);

        [DllImport("dxva2.dll", SetLastError = true)]
        public static extern bool DestroyPhysicalMonitors(uint dwPhysicalMonitorArraySize, [In] PHYSICAL_MONITOR[] pPhysicalMonitorArray);

        [DllImport("dxva2.dll", SetLastError = true)]
        public static extern bool GetVCPFeatureAndVCPFeatureReply(IntPtr hMonitor, byte bVCPCode, out int pvct, out uint pdwCurrentValue, out uint pdwMaximumValue);

        [DllImport("dxva2.dll", SetLastError = true)]
        public static extern bool SetVCPFeature(IntPtr hMonitor, byte bVCPCode, uint dwNewValue);

        [DllImport("dxva2.dll", SetLastError = true)]
        public static extern bool GetCapabilitiesStringLength(IntPtr hMonitor, out uint pdwCapabilitiesStringLengthInCharacters);

        [DllImport("dxva2.dll", SetLastError = true, CharSet = CharSet.Ansi)]
        public static extern bool CapabilitiesRequestAndCapabilitiesReply(IntPtr hMonitor, [Out] StringBuilder pszASCIICapabilitiesString, uint dwCapabilitiesStringLengthInCharacters);

        [DllImport("user32.dll")]
        public static extern int GetWindowLong(IntPtr hwnd, int index);

        [DllImport("user32.dll")]
        public static extern int SetWindowLong(IntPtr hwnd, int index, int newStyle);

        [DllImport("user32.dll", SetLastError = true)]
        public static extern bool RegisterHotKey(IntPtr hWnd, int id, uint fsModifiers, uint vk);

        [DllImport("user32.dll", SetLastError = true)]
        public static extern bool UnregisterHotKey(IntPtr hWnd, int id);

        [DllImport("kernel32.dll")]
        public static extern uint SetThreadExecutionState(uint esFlags);

        [DllImport("user32.dll")]
        public static extern bool SetProcessDpiAwarenessContext(IntPtr dpiContext);

        [DllImport("user32.dll")]
        public static extern bool SetProcessDPIAware();

        public const uint SWP_NOZORDER = 0x0004;
        public const uint SWP_NOACTIVATE = 0x0010;

        [DllImport("user32.dll", SetLastError = true)]
        public static extern bool SetWindowPos(IntPtr hWnd, IntPtr hWndInsertAfter, int X, int Y, int cx, int cy, uint uFlags);

        [DllImport("shcore.dll")]
        public static extern int GetDpiForMonitor(IntPtr hmonitor, int dpiType, out uint dpiX, out uint dpiY);

        public static void GetMonitorDpiScale(IntPtr hMonitor, out double scaleX, out double scaleY)
        {
            scaleX = 1.0;
            scaleY = 1.0;
            try
            {
                uint dx, dy;
                if (GetDpiForMonitor(hMonitor, 0, out dx, out dy) == 0 && dx > 0 && dy > 0)
                {
                    scaleX = dx / 96.0;
                    scaleY = dy / 96.0;
                }
            }
            catch { }
        }

        public static void EnablePerMonitorDpi()
        {
            try
            {
                if (!SetProcessDpiAwarenessContext(new IntPtr(-4)))
                {
                    SetProcessDPIAware();
                }
            }
            catch
            {
                try { SetProcessDPIAware(); } catch { }
            }
        }
    }

    // =========================================================================
    // 4. Models (Input Sources, MCCS Capabilities, Display State, Presets)
    // =========================================================================
    internal sealed class InputSourceItem
    {
        public uint Code;
        public string Label;

        public InputSourceItem(uint code, string label)
        {
            Code = code;
            Label = label;
        }

        public static List<InputSourceItem> FallbackDefaults()
        {
            List<InputSourceItem> list = new List<InputSourceItem>();
            list.Add(new InputSourceItem(0x1B, "USB-C"));
            list.Add(new InputSourceItem(0x0F, "DP"));
            list.Add(new InputSourceItem(0x11, "HDMI"));
            return list;
        }

        public static List<InputSourceItem> BuildFromCodes(List<uint> codes)
        {
            List<uint> unique = new List<uint>();
            foreach (uint c in codes)
            {
                if (!unique.Contains(c)) unique.Add(c);
            }
            if (unique.Count == 0) return FallbackDefaults();

            int dpCount = 0;
            int hdmiCount = 0;
            int usbcCount = 0;
            foreach (uint c in unique)
            {
                if (c == 0x0F || c == 0x10) dpCount++;
                if (c == 0x11 || c == 0x12 || c == 0x13) hdmiCount++;
                if (c == 0x19 || c == 0x1A || c == 0x1B) usbcCount++;
            }

            List<InputSourceItem> result = new List<InputSourceItem>();
            foreach (uint c in unique)
            {
                string label = null;
                if (c == 0x1B) label = usbcCount > 1 ? "USB-C 1" : "USB-C";
                else if (c == 0x19 || c == 0x1A) label = usbcCount > 1 ? "USB-C 2" : "USB-C";
                else if (c == 0x0F) label = dpCount > 1 ? "DP 1" : "DP";
                else if (c == 0x10) label = dpCount > 1 ? "DP 2" : "DP";
                else if (c == 0x11) label = hdmiCount > 1 ? "HDMI 1" : "HDMI";
                else if (c == 0x12) label = hdmiCount > 1 ? "HDMI 2" : "HDMI";
                else if (c == 0x13) label = "HDMI 3";
                else if (c == 0x03) label = "DVI";
                else if (c == 0x04) label = "DVI 2";
                else if (c == 0x01) label = "VGA";

                if (label != null) result.Add(new InputSourceItem(c, label));
                if (result.Count >= 4) break;
            }
            return result.Count > 0 ? result : FallbackDefaults();
        }
    }

    internal sealed class ScenePreset
    {
        public string Id;
        public string NameKey;
        public string Glyph;
        public int Brightness;
        public int Contrast;
        public double ExtraDim;

        public ScenePreset(string id, string nameKey, string glyph, int brightness, int contrast, double extraDim)
        {
            Id = id;
            NameKey = nameKey;
            Glyph = glyph;
            Brightness = brightness;
            Contrast = contrast;
            ExtraDim = extraDim;
        }
    }

    internal sealed class CachedMonitorSnapshot
    {
        public string Name;
        public bool HasProbedCaps;
        public bool HasMccsModelName;
        public bool SupportsContrast;
        public List<InputSourceItem> Inputs;
        public int Brightness;
        public bool IsDdc;
    }

    internal sealed class ExternalMonitor : IDisposable
    {
        public string Key;
        public string Name;
        public NativeWin32.RECT Bounds;
        public double DpiScaleX;
        public double DpiScaleY;
        public bool IsDdc;
        public bool HasProbedCaps;
        public bool HasMccsModelName;
        public IntPtr PhysicalHandle;
        public NativeWin32.PHYSICAL_MONITOR[] RawArray;
        public int Brightness;
        public uint BrightnessMax;
        public int Contrast;
        public uint ContrastMax;
        public bool SupportsContrast;
        public List<InputSourceItem> Inputs;
        public uint ActiveInput;

        public ExternalMonitor()
        {
            Key = "";
            Name = Loc.Get("display.external.default");
            DpiScaleX = 1.0;
            DpiScaleY = 1.0;
            Brightness = 75;
            BrightnessMax = 100;
            Contrast = 70;
            ContrastMax = 100;
            Inputs = new List<InputSourceItem>();
        }

        public void Dispose()
        {
            if (RawArray != null && RawArray.Length > 0)
            {
                try { NativeWin32.DestroyPhysicalMonitors((uint)RawArray.Length, RawArray); } catch { }
                RawArray = null;
                PhysicalHandle = IntPtr.Zero;
            }
        }
    }

    // =========================================================================
    // 5. Built-in Laptop Brightness (WMI) + Friendly Monitor Name Lookup
    // =========================================================================
    internal static class WmiDisplayHelper
    {
        public static bool TryGetBuiltInBrightness(out int level)
        {
            level = 75;
            try
            {
                ManagementScope scope = new ManagementScope(@"\\.\root\wmi");
                using (ManagementObjectSearcher searcher = new ManagementObjectSearcher(scope, new ObjectQuery("SELECT CurrentBrightness FROM WmiMonitorBrightness")))
                {
                    foreach (ManagementObject obj in searcher.Get())
                    {
                        level = Convert.ToInt32(obj["CurrentBrightness"]);
                        return true;
                    }
                }
            }
            catch { }
            return false;
        }

        public static bool SetBuiltInBrightness(int level)
        {
            int clamped = Math.Max(0, Math.Min(100, level));
            try
            {
                ManagementScope scope = new ManagementScope(@"\\.\root\wmi");
                using (ManagementObjectSearcher searcher = new ManagementObjectSearcher(scope, new ObjectQuery("SELECT * FROM WmiMonitorBrightnessMethods")))
                {
                    foreach (ManagementObject obj in searcher.Get())
                    {
                        obj.InvokeMethod("WmiSetBrightness", new object[] { (uint)1, (byte)clamped });
                        return true;
                    }
                }
            }
            catch { }
            return false;
        }

        public static List<string> GetWmiMonitorNames()
        {
            List<string> names = new List<string>();
            try
            {
                ManagementScope scope = new ManagementScope(@"\\.\root\wmi");
                using (ManagementObjectSearcher searcher = new ManagementObjectSearcher(scope, new ObjectQuery("SELECT UserFriendlyName FROM WmiMonitorID")))
                {
                    foreach (ManagementObject obj in searcher.Get())
                    {
                        ushort[] arr = obj["UserFriendlyName"] as ushort[];
                        if (arr != null)
                        {
                            StringBuilder sb = new StringBuilder();
                            foreach (ushort ch in arr)
                            {
                                if (ch == 0) break;
                                sb.Append((char)ch);
                            }
                            string s = sb.ToString().Trim();
                            if (!string.IsNullOrEmpty(s)) names.Add(s);
                        }
                    }
                }
            }
            catch { }
            return names;
        }
    }

    // =========================================================================
    // 6. Per-Monitor Click-Through Software Dimmer Overlay
    // =========================================================================
    internal sealed class DimmerOverlayManager
    {
        private readonly Dictionary<string, Window> _windows = new Dictionary<string, Window>();

        private Window GetOrCreateWindow(string key)
        {
            Window win;
            if (!_windows.TryGetValue(key, out win))
            {
                win = new Window();
                win.WindowStyle = WindowStyle.None;
                win.AllowsTransparency = true;
                win.Background = Brushes.Black;
                win.Topmost = true;
                win.ShowInTaskbar = false;
                win.ShowActivated = false;
                win.ResizeMode = ResizeMode.NoResize;
                win.SourceInitialized += delegate(object sender, EventArgs e)
                {
                    IntPtr hwnd = new WindowInteropHelper(win).Handle;
                    int ex = NativeWin32.GetWindowLong(hwnd, NativeWin32.GWL_EXSTYLE);
                    NativeWin32.SetWindowLong(hwnd, NativeWin32.GWL_EXSTYLE, ex | NativeWin32.WS_EX_TRANSPARENT | NativeWin32.WS_EX_TOOLWINDOW | NativeWin32.WS_EX_NOACTIVATE);
                };
                _windows[key] = win;
            }
            return win;
        }

        public void SetDim(string key, NativeWin32.RECT bounds, double dpiScaleX, double dpiScaleY, double opacity)
        {
            double clamped = Math.Max(0.0, Math.Min(0.80, opacity));
            if (clamped < 0.01)
            {
                Window existing;
                if (_windows.TryGetValue(key, out existing))
                {
                    existing.Hide();
                }
                return;
            }

            Window win = GetOrCreateWindow(key);
            win.Opacity = clamped;
            if (!win.IsVisible) win.Show();

            double scaleX = dpiScaleX > 0.1 ? dpiScaleX : 1.0;
            double scaleY = dpiScaleY > 0.1 ? dpiScaleY : 1.0;
            PresentationSource src = PresentationSource.FromVisual(win);
            if (dpiScaleX <= 0.1 && src != null && src.CompositionTarget != null && src.CompositionTarget.TransformFromDevice.M11 > 0)
            {
                scaleX = 1.0 / src.CompositionTarget.TransformFromDevice.M11;
                scaleY = 1.0 / src.CompositionTarget.TransformFromDevice.M22;
            }

            int physW = Math.Max(1, bounds.Right - bounds.Left);
            int physH = Math.Max(1, bounds.Bottom - bounds.Top);
            win.Left = bounds.Left / scaleX;
            win.Top = bounds.Top / scaleY;
            win.Width = Math.Max(1.0, physW / scaleX);
            win.Height = Math.Max(1.0, physH / scaleY);

            IntPtr hwnd = new WindowInteropHelper(win).Handle;
            if (hwnd != IntPtr.Zero)
            {
                NativeWin32.SetWindowPos(hwnd, IntPtr.Zero, bounds.Left, bounds.Top, physW, physH, NativeWin32.SWP_NOZORDER | NativeWin32.SWP_NOACTIVATE);
            }
        }

        public void SetDimDip(string key, Rect dipBounds, double opacity)
        {
            double clamped = Math.Max(0.0, Math.Min(0.80, opacity));
            if (clamped < 0.01)
            {
                Window existing;
                if (_windows.TryGetValue(key, out existing))
                {
                    existing.Hide();
                }
                return;
            }

            Window win = GetOrCreateWindow(key);
            win.Opacity = clamped;
            win.Left = dipBounds.Left;
            win.Top = dipBounds.Top;
            win.Width = Math.Max(1.0, dipBounds.Width);
            win.Height = Math.Max(1.0, dipBounds.Height);
            if (!win.IsVisible) win.Show();
        }

        public void Prune(HashSet<string> activeKeys)
        {
            List<string> toRemove = new List<string>();
            foreach (KeyValuePair<string, Window> kv in _windows)
            {
                if (!activeKeys.Contains(kv.Key))
                {
                    kv.Value.Close();
                    toRemove.Add(kv.Key);
                }
            }
            foreach (string k in toRemove) _windows.Remove(k);
        }

        public void ClearAll()
        {
            foreach (KeyValuePair<string, Window> kv in _windows)
            {
                try { kv.Value.Close(); } catch { }
            }
            _windows.Clear();
        }
    }

    // =========================================================================
    // 7. Floating Translucent HUD Toast
    // =========================================================================
    internal sealed class HudToastWindow : Window
    {
        private readonly Border _card;
        private readonly TextBlock _titleText;
        private readonly TextBlock _subText;
        private readonly Border _barTrack;
        private readonly Border _barFill;
        private readonly DispatcherTimer _hideTimer;

        public HudToastWindow()
        {
            WindowStyle = WindowStyle.None;
            AllowsTransparency = true;
            Background = Brushes.Transparent;
            Topmost = true;
            ShowInTaskbar = false;
            ShowActivated = false;
            ResizeMode = ResizeMode.NoResize;
            Width = 272;
            Height = 76;

            SourceInitialized += delegate(object s, EventArgs e)
            {
                IntPtr hwnd = new WindowInteropHelper(this).Handle;
                int ex = NativeWin32.GetWindowLong(hwnd, NativeWin32.GWL_EXSTYLE);
                NativeWin32.SetWindowLong(hwnd, NativeWin32.GWL_EXSTYLE, ex | NativeWin32.WS_EX_TRANSPARENT | NativeWin32.WS_EX_TOOLWINDOW | NativeWin32.WS_EX_NOACTIVATE);
            };

            StackPanel root = new StackPanel();
            root.VerticalAlignment = VerticalAlignment.Center;

            _titleText = new TextBlock();
            _titleText.FontFamily = new FontFamily("Segoe UI Semibold");
            _titleText.FontSize = 13;
            _titleText.TextTrimming = TextTrimming.CharacterEllipsis;

            _subText = new TextBlock();
            _subText.FontFamily = new FontFamily("Segoe UI");
            _subText.FontSize = 11.5;
            _subText.Margin = new Thickness(0, 2, 0, 0);
            _subText.TextTrimming = TextTrimming.CharacterEllipsis;

            _barFill = new Border();
            _barFill.Height = 5;
            _barFill.CornerRadius = new CornerRadius(2.5);
            _barFill.HorizontalAlignment = HorizontalAlignment.Left;

            _barTrack = new Border();
            _barTrack.Height = 5;
            _barTrack.CornerRadius = new CornerRadius(2.5);
            _barTrack.Margin = new Thickness(0, 9, 0, 0);
            _barTrack.Child = _barFill;

            root.Children.Add(_titleText);
            root.Children.Add(_subText);
            root.Children.Add(_barTrack);

            _card = new Border();
            _card.CornerRadius = new CornerRadius(16);
            _card.Padding = new Thickness(16, 11, 16, 11);
            _card.BorderThickness = new Thickness(1);
            _card.Child = root;
            _card.Effect = new DropShadowEffect { BlurRadius = 18, ShadowDepth = 4, Opacity = 0.28, Color = Colors.Black };
            Content = _card;

            _hideTimer = new DispatcherTimer();
            _hideTimer.Interval = TimeSpan.FromMilliseconds(1250);
            _hideTimer.Tick += delegate(object s, EventArgs e)
            {
                _hideTimer.Stop();
                Hide();
            };
        }

        public void ShowToast(SystemTheme theme, string title, string subtitle, double? progress)
        {
            _card.Background = new SolidColorBrush(theme.WindowBg);
            _card.BorderBrush = new SolidColorBrush(theme.CardBorder);
            _titleText.Foreground = new SolidColorBrush(theme.TextPrimary);
            _subText.Foreground = new SolidColorBrush(theme.TextSecondary);
            _barTrack.Background = new SolidColorBrush(theme.TrackBg);
            _barFill.Background = new SolidColorBrush(theme.Accent);

            _titleText.Text = title;
            _subText.Text = subtitle;

            if (progress.HasValue)
            {
                _barTrack.Visibility = Visibility.Visible;
                double p = Math.Max(0.0, Math.Min(1.0, progress.Value));
                _barFill.Width = Math.Max(6, 238 * p);
                Height = 76;
            }
            else
            {
                _barTrack.Visibility = Visibility.Collapsed;
                Height = 58;
            }

            Rect wa = SystemParameters.WorkArea;
            Left = wa.Left + (wa.Width - Width) / 2.0;
            Top = wa.Bottom - Height - 44;

            if (!IsVisible) Show();
            _hideTimer.Stop();
            _hideTimer.Start();
        }
    }

    // =========================================================================
    // 8. Apple / Windows Control Center Capsule Slider Control
    // =========================================================================
    internal sealed class CapsuleSlider : Grid
    {
        private readonly Border _track;
        private readonly Border _fill;
        private readonly TextBlock _iconBase;
        private readonly TextBlock _textBase;
        private readonly Grid _fillOverlay;
        private readonly TextBlock _iconFill;
        private readonly TextBlock _textFill;

        private double _min;
        private double _max;
        private double _value;
        private bool _useAccent;
        private bool _dragging;
        private Action<double> _onChange;

        public CapsuleSlider(string iconGlyph, double min, double max, double value, string valueText, bool useAccent, SystemTheme theme, Action<double> onChange)
        {
            Height = 28;
            Cursor = Cursors.Hand;
            ClipToBounds = false;
            _min = min;
            _max = max;
            _value = value;
            _useAccent = useAccent;
            _onChange = onChange;

            _track = new Border();
            _track.CornerRadius = new CornerRadius(14);
            _track.Background = new SolidColorBrush(theme.TrackBg);
            _track.BorderBrush = new SolidColorBrush(theme.CardBorder);
            _track.BorderThickness = new Thickness(0.8);

            _fill = new Border();
            _fill.CornerRadius = new CornerRadius(14);
            _fill.HorizontalAlignment = HorizontalAlignment.Left;
            _fill.Background = new SolidColorBrush(useAccent ? theme.Accent : theme.SliderFill);

            Grid baseLabels = BuildLabelRow(iconGlyph, valueText, new SolidColorBrush(theme.TextPrimary), out _iconBase, out _textBase);
            Color fillFgColor = useAccent ? Colors.White : Color.FromRgb(32, 32, 36);
            _fillOverlay = BuildLabelRow(iconGlyph, valueText, new SolidColorBrush(fillFgColor), out _iconFill, out _textFill);

            Children.Add(_track);
            Children.Add(baseLabels);
            Children.Add(_fill);
            Children.Add(_fillOverlay);

            SizeChanged += delegate { UpdateVisual(); };
            MouseLeftButtonDown += OnMouseDown;
            MouseMove += OnMouseMove;
            MouseLeftButtonUp += OnMouseUp;
        }

        private static Grid BuildLabelRow(string glyph, string text, Brush fg, out TextBlock iconTb, out TextBlock valTb)
        {
            Grid g = new Grid();
            g.IsHitTestVisible = false;

            iconTb = new TextBlock();
            iconTb.Text = glyph;
            iconTb.FontFamily = new FontFamily("Segoe MDL2 Assets, Segoe UI Symbol");
            iconTb.FontSize = 12;
            iconTb.Foreground = fg;
            iconTb.Width = 28;
            iconTb.TextAlignment = TextAlignment.Center;
            iconTb.HorizontalAlignment = HorizontalAlignment.Left;
            iconTb.VerticalAlignment = VerticalAlignment.Center;

            valTb = new TextBlock();
            valTb.Text = text;
            valTb.FontFamily = new FontFamily("Segoe UI Semibold");
            valTb.FontSize = 11.5;
            valTb.Foreground = fg;
            valTb.HorizontalAlignment = HorizontalAlignment.Right;
            valTb.VerticalAlignment = VerticalAlignment.Center;
            valTb.Margin = new Thickness(0, 0, 10, 0);

            g.Children.Add(iconTb);
            g.Children.Add(valTb);
            return g;
        }

        public void UpdateValue(double val, string valueText)
        {
            _value = val;
            _textBase.Text = valueText;
            _textFill.Text = valueText;
            UpdateVisual();
        }

        private void UpdateVisual()
        {
            double w = ActualWidth;
            if (w <= 1) return;
            double h = ActualHeight > 1 ? ActualHeight : 28;
            double span = _max - _min;
            double frac = span > 0 ? Math.Max(0.0, Math.Min(1.0, (_value - _min) / span)) : 0.0;
            bool hasFill = frac > 0.005;
            double fillW = hasFill ? Math.Max(h, w * frac) : 0.0;

            _fill.Width = fillW;
            _fill.Visibility = hasFill ? Visibility.Visible : Visibility.Collapsed;
            _fillOverlay.Visibility = hasFill ? Visibility.Visible : Visibility.Collapsed;
            if (hasFill)
            {
                _fillOverlay.Clip = new RectangleGeometry(new Rect(0, 0, fillW, h), h / 2.0, h / 2.0);
            }
        }

        private void ApplyPointer(Point pt)
        {
            if (ActualWidth <= 1) return;
            double frac = Math.Max(0.0, Math.Min(1.0, pt.X / ActualWidth));
            double next = _min + frac * (_max - _min);
            _value = next;
            UpdateVisual();
            if (_onChange != null) _onChange(next);
        }

        private void OnMouseDown(object sender, MouseButtonEventArgs e)
        {
            _dragging = true;
            CaptureMouse();
            ApplyPointer(e.GetPosition(this));
            e.Handled = true;
        }

        private void OnMouseMove(object sender, MouseEventArgs e)
        {
            if (_dragging && e.LeftButton == MouseButtonState.Pressed)
            {
                ApplyPointer(e.GetPosition(this));
            }
        }

        private void OnMouseUp(object sender, MouseButtonEventArgs e)
        {
            if (_dragging)
            {
                _dragging = false;
                ReleaseMouseCapture();
            }
        }
    }

    // =========================================================================
    // 9. Main Display Controller
    // =========================================================================
    internal sealed class VesperController
    {
        public static readonly ScenePreset[] Presets = new ScenePreset[]
        {
            new ScenePreset("office",  "preset.office",  "\uE706", 75, 70, 0.0),
            new ScenePreset("reading", "preset.reading", "\uE736", 52, 65, 0.0),
            new ScenePreset("cinema",  "preset.cinema",  "\uE714", 88, 75, 0.0),
            new ScenePreset("night",   "preset.night",   "\uE708",  0, 55, 0.30)
        };

        private const string RegPrefsPath = @"Software\Vesper";
        private const string RegRunPath = @"Software\Microsoft\Windows\CurrentVersion\Run";
        private const string LatestReleaseApiUrl = "https://api.github.com/repos/ashenray/Vesper/releases/latest";
        private const string ReleasesFallbackUrl = "https://github.com/ashenray/Vesper/releases/latest";
        private const string AllowedReleaseUrlPrefix = "https://github.com/ashenray/Vesper/releases";
        private const long UpdateCheckIntervalSeconds = 24 * 60 * 60;

        public readonly List<ExternalMonitor> ExternalMonitors = new List<ExternalMonitor>();
        public bool BuiltInAvailable;
        public int BuiltInBrightness = 75;
        public bool IsBuiltInBlackout;
        public int SavedBuiltInBrightness = 70;
        public double ExtraDim;
        public string ActivePresetId;
        public string SelectedAdvancedKey;
        public bool SyncEnabled;
        public bool SunsetEnabled;
        public bool KeepAwake;
        public bool LaunchAtLogin;
        public SystemTheme Theme;

        public string AvailableUpdateTag;
        public string AvailableUpdateUrl;
        public string UpdateStatus = "idle";
        private bool _updateRequestInFlight;
        private long _lastUpdateCheckUnix;
        private readonly DispatcherTimer _updateAutoTimer = new DispatcherTimer();
        private readonly DispatcherTimer _updateStatusClearTimer = new DispatcherTimer();
        private readonly Dispatcher _uiDispatcher;

        private const double DdcPerceptualGamma = 1.85;

        public static uint DdcRawFromPerceptual(int pct, uint maxVal)
        {
            double clamped = Math.Max(0.0, Math.Min(100.0, (double)pct));
            double linear = Math.Pow(clamped / 100.0, DdcPerceptualGamma);
            uint safeMax = maxVal > 0 ? maxVal : 1u;
            return (uint)Math.Round(linear * safeMax, MidpointRounding.AwayFromZero);
        }

        public static int PerceptualFromDdcRaw(uint raw, uint maxVal)
        {
            uint safeMax = maxVal > 0 ? maxVal : 1u;
            double linear = Math.Max(0.0, Math.Min(1.0, (double)raw / (double)safeMax));
            return (int)Math.Round(Math.Pow(linear, 1.0 / DdcPerceptualGamma) * 100.0, MidpointRounding.AwayFromZero);
        }

        private readonly DimmerOverlayManager _dimmer = new DimmerOverlayManager();
        private readonly HudToastWindow _hud = new HudToastWindow();
        private readonly DispatcherTimer _sunsetTimer = new DispatcherTimer();
        private readonly DispatcherTimer _pollTimer = new DispatcherTimer();
        private readonly Dictionary<string, DispatcherTimer> _ddcTimers = new Dictionary<string, DispatcherTimer>();
        private readonly Dictionary<string, CachedMonitorSnapshot> _probedCache = new Dictionary<string, CachedMonitorSnapshot>();
        private readonly Dictionary<string, int> _brightnessWriteGen = new Dictionary<string, int>();
        private readonly Dictionary<string, int> _contrastWriteGen = new Dictionary<string, int>();
        private readonly Dictionary<string, int> _inputWriteGen = new Dictionary<string, int>();
        private readonly object _ddcLock = new object();
        private int _lastObservedBuiltIn = -1;
        private int _builtInWriteGen;
        private int _refreshGeneration;
        private bool _builtInPollInFlight;
        private bool _isDisposed;
        private NativeWin32.RECT _builtInBounds;
        private double _builtInDpiScaleX = 1.0;
        private double _builtInDpiScaleY = 1.0;
        private bool _hasBuiltInBounds;

        public event Action StateChanged;

        public VesperController()
        {
            _uiDispatcher = Dispatcher.CurrentDispatcher;
            Theme = SystemTheme.ReadCurrent();
            LoadPrefs();
            RefreshDisplays(true, delegate
            {
                if (SunsetEnabled) ApplySunset(false);
            });

            _sunsetTimer.Interval = TimeSpan.FromMinutes(5);
            _sunsetTimer.Tick += delegate { if (SunsetEnabled) ApplySunset(false); };
            _sunsetTimer.Start();

            _pollTimer.Interval = TimeSpan.FromMilliseconds(500);
            _pollTimer.Tick += PollBuiltInBrightness;
            _pollTimer.Start();

            _updateStatusClearTimer.Interval = TimeSpan.FromSeconds(4.5);
            _updateStatusClearTimer.Tick += delegate
            {
                _updateStatusClearTimer.Stop();
                if (UpdateStatus == "uptodate" || UpdateStatus == "failed")
                {
                    UpdateStatus = "idle";
                    Notify();
                }
            };

            DispatcherTimer startupUpdateTimer = new DispatcherTimer();
            startupUpdateTimer.Interval = TimeSpan.FromSeconds(5);
            startupUpdateTimer.Tick += delegate
            {
                startupUpdateTimer.Stop();
                CheckForUpdates(false);
            };
            startupUpdateTimer.Start();

            _updateAutoTimer.Interval = TimeSpan.FromHours(24);
            _updateAutoTimer.Tick += delegate { CheckForUpdates(false); };
            _updateAutoTimer.Start();
        }

        public int TotalDisplayCount
        {
            get { return ExternalMonitors.Count + (BuiltInAvailable ? 1 : 0); }
        }

        public bool CanBlackoutBuiltIn
        {
            get { return BuiltInAvailable && ExternalMonitors.Count > 0; }
        }

        private void Notify()
        {
            if (StateChanged != null) StateChanged();
        }

        private void LoadPrefs()
        {
            try
            {
                using (RegistryKey k = Registry.CurrentUser.OpenSubKey(RegPrefsPath))
                {
                    if (k != null)
                    {
                        object s = k.GetValue("SyncEnabled");
                        if (s is int) SyncEnabled = ((int)s) != 0;
                        object su = k.GetValue("SunsetEnabled");
                        if (su is int) SunsetEnabled = ((int)su) != 0;
                        object lastChk = k.GetValue("LastUpdateCheckUnix");
                        if (lastChk is string)
                        {
                            long parsedUnix;
                            if (long.TryParse((string)lastChk, out parsedUnix)) _lastUpdateCheckUnix = parsedUnix;
                        }
                        string cachedTag = k.GetValue("CachedUpdateTag") as string;
                        string cachedUrl = k.GetValue("CachedUpdateUrl") as string;
                        if (!string.IsNullOrEmpty(cachedTag) && IsVersionNewer(cachedTag, GetCurrentVersionString()))
                        {
                            AvailableUpdateTag = cachedTag;
                            AvailableUpdateUrl = (!string.IsNullOrEmpty(cachedUrl) && cachedUrl.StartsWith(AllowedReleaseUrlPrefix, StringComparison.OrdinalIgnoreCase))
                                ? cachedUrl
                                : ReleasesFallbackUrl;
                            UpdateStatus = "available";
                        }
                    }
                }
                using (RegistryKey run = Registry.CurrentUser.OpenSubKey(RegRunPath))
                {
                    if (run != null) LaunchAtLogin = run.GetValue("Vesper") != null;
                }
            }
            catch { }
        }

        private void SavePrefs()
        {
            try
            {
                using (RegistryKey k = Registry.CurrentUser.CreateSubKey(RegPrefsPath))
                {
                    if (k != null)
                    {
                        k.SetValue("SyncEnabled", SyncEnabled ? 1 : 0, RegistryValueKind.DWord);
                        k.SetValue("SunsetEnabled", SunsetEnabled ? 1 : 0, RegistryValueKind.DWord);
                    }
                }
            }
            catch { }
        }

        public void SetLaunchAtLogin(bool enable)
        {
            LaunchAtLogin = enable;
            try
            {
                using (RegistryKey run = Registry.CurrentUser.CreateSubKey(RegRunPath))
                {
                    if (run != null)
                    {
                        if (enable)
                        {
                            string exe = Assembly.GetExecutingAssembly().Location;
                            run.SetValue("Vesper", "\"" + exe + "\"");
                        }
                        else
                        {
                            run.DeleteValue("Vesper", false);
                        }
                    }
                }
            }
            catch { }
            Notify();
        }

        public void SetKeepAwake(bool enable)
        {
            KeepAwake = enable;
            if (enable)
            {
                NativeWin32.SetThreadExecutionState(NativeWin32.ES_CONTINUOUS | NativeWin32.ES_DISPLAY_REQUIRED | NativeWin32.ES_SYSTEM_REQUIRED);
            }
            else
            {
                NativeWin32.SetThreadExecutionState(NativeWin32.ES_CONTINUOUS);
            }
            Notify();
        }

        public void SetSync(bool enable)
        {
            SyncEnabled = enable;
            SavePrefs();
            if (enable)
            {
                if (BuiltInAvailable && !IsBuiltInBlackout && ExternalMonitors.Count > 0)
                {
                    foreach (ExternalMonitor m in ExternalMonitors)
                    {
                        SetExternalBrightness(m.Key, BuiltInBrightness, false, false);
                    }
                    _hud.ShowToast(Theme, Loc.Get("hud.sync.title"), BuiltInBrightness + "%", BuiltInBrightness / 100.0);
                }
                else if (ExternalMonitors.Count >= 2)
                {
                    int target = ExternalMonitors[0].Brightness;
                    for (int i = 1; i < ExternalMonitors.Count; i++)
                    {
                        SetExternalBrightness(ExternalMonitors[i].Key, target, false, false);
                    }
                }
            }
            Notify();
        }

        public void SetSunset(bool enable)
        {
            SunsetEnabled = enable;
            SavePrefs();
            if (enable)
            {
                ApplySunset(true);
            }
            else
            {
                _hud.ShowToast(Theme, Loc.Get("hud.sunset.off.title"), Loc.Get("hud.sunset.off.subtitle"), null);
            }
            Notify();
        }

        public void RefreshDisplays(bool probeCapabilities)
        {
            RefreshDisplays(probeCapabilities, null);
        }

        public void RefreshDisplays(bool probeCapabilities, Action onCompleted)
        {
            int gen = ++_refreshGeneration;

            Dictionary<string, CachedMonitorSnapshot> prevSnapshots = new Dictionary<string, CachedMonitorSnapshot>();
            foreach (KeyValuePair<string, CachedMonitorSnapshot> kv in _probedCache)
            {
                CachedMonitorSnapshot copy = new CachedMonitorSnapshot();
                copy.Name = kv.Value.Name;
                copy.HasProbedCaps = kv.Value.HasProbedCaps;
                copy.HasMccsModelName = kv.Value.HasMccsModelName;
                copy.SupportsContrast = kv.Value.SupportsContrast;
                copy.Inputs = kv.Value.Inputs != null ? new List<InputSourceItem>(kv.Value.Inputs) : null;
                copy.Brightness = kv.Value.Brightness;
                copy.IsDdc = kv.Value.IsDdc;
                prevSnapshots[kv.Key] = copy;
            }
            foreach (ExternalMonitor cur in ExternalMonitors)
            {
                CachedMonitorSnapshot snap;
                if (!prevSnapshots.TryGetValue(cur.Key, out snap))
                {
                    snap = new CachedMonitorSnapshot();
                    prevSnapshots[cur.Key] = snap;
                }
                snap.Name = cur.Name;
                snap.HasProbedCaps = cur.HasProbedCaps;
                snap.HasMccsModelName = cur.HasMccsModelName;
                snap.SupportsContrast = cur.SupportsContrast;
                snap.Inputs = cur.Inputs != null ? new List<InputSourceItem>(cur.Inputs) : null;
                snap.Brightness = cur.Brightness;
                snap.IsDdc = cur.IsDdc;
            }

            Dictionary<string, int> brGenSnap = new Dictionary<string, int>(_brightnessWriteGen);
            Dictionary<string, int> ctGenSnap = new Dictionary<string, int>(_contrastWriteGen);
            Dictionary<string, int> inGenSnap = new Dictionary<string, int>(_inputWriteGen);
            int biGenSnap = _builtInWriteGen;

            ThreadPool.QueueUserWorkItem(delegate
            {
                int biVal;
                bool biAvailable = WmiDisplayHelper.TryGetBuiltInBrightness(out biVal);
                List<string> wmiNames = WmiDisplayHelper.GetWmiMonitorNames();
                List<ExternalMonitor> discovered = new List<ExternalMonitor>();
                NativeWin32.RECT internalBounds = new NativeWin32.RECT();
                double internalScaleX = 1.0;
                double internalScaleY = 1.0;
                bool foundInternalBounds = false;
                int monitorIdx = 0;

                NativeWin32.EnumDisplayMonitors(IntPtr.Zero, IntPtr.Zero, delegate(IntPtr hMon, IntPtr hdc, ref NativeWin32.RECT rect, IntPtr data)
                {
                    NativeWin32.MONITORINFOEX mi = new NativeWin32.MONITORINFOEX();
                    mi.cbSize = Marshal.SizeOf(typeof(NativeWin32.MONITORINFOEX));
                    if (!NativeWin32.GetMonitorInfo(hMon, ref mi)) return true;

                    double dpiScaleX, dpiScaleY;
                    NativeWin32.GetMonitorDpiScale(hMon, out dpiScaleX, out dpiScaleY);

                    string devName = mi.szDevice ?? ("DISPLAY" + monitorIdx);
                    string friendly = ResolveFriendlyName(devName, wmiNames, monitorIdx);
                    monitorIdx++;

                    uint physCount;
                    if (NativeWin32.GetNumberOfPhysicalMonitorsFromHMONITOR(hMon, out physCount) && physCount > 0)
                    {
                        NativeWin32.PHYSICAL_MONITOR[] arr = new NativeWin32.PHYSICAL_MONITOR[physCount];
                        if (NativeWin32.GetPhysicalMonitorsFromHMONITOR(hMon, physCount, arr))
                        {
                            IntPtr handle = arr[0].hPhysicalMonitor;
                            int vct;
                            uint curBr, maxBr;
                            bool ddcOk = NativeWin32.GetVCPFeatureAndVCPFeatureReply(handle, 0x10, out vct, out curBr, out maxBr) && maxBr > 0;

                            // If this is the laptop built-in panel (no DDC and WMI built-in exists), record its bounds and skip duplicating as external
                            if (!ddcOk && biAvailable && IsLikelyInternalPanel(devName, arr[0].szPhysicalMonitorDescription))
                            {
                                internalBounds = mi.rcMonitor;
                                internalScaleX = dpiScaleX;
                                internalScaleY = dpiScaleY;
                                foundInternalBounds = true;
                                try { NativeWin32.DestroyPhysicalMonitors(physCount, arr); } catch { }
                                return true;
                            }

                            CachedMonitorSnapshot prev;
                            prevSnapshots.TryGetValue(devName, out prev);

                            ExternalMonitor em = new ExternalMonitor();
                            em.Key = devName;
                            em.Bounds = mi.rcMonitor;
                            em.DpiScaleX = dpiScaleX;
                            em.DpiScaleY = dpiScaleY;
                            em.RawArray = arr;
                            em.PhysicalHandle = handle;
                            em.Name = friendly;

                            if (ddcOk)
                            {
                                em.IsDdc = true;
                                em.BrightnessMax = maxBr;
                                em.Brightness = PerceptualFromDdcRaw(curBr, maxBr);

                                uint curCt, maxCt;
                                if (NativeWin32.GetVCPFeatureAndVCPFeatureReply(handle, 0x12, out vct, out curCt, out maxCt) && maxCt > 0)
                                {
                                    em.SupportsContrast = true;
                                    em.ContrastMax = maxCt;
                                    em.Contrast = (int)Math.Round(curCt * 100.0 / maxCt);
                                }
                                else if (prev != null && prev.IsDdc && prev.HasProbedCaps)
                                {
                                    em.SupportsContrast = prev.SupportsContrast;
                                }

                                uint curIn, maxIn;
                                if (NativeWin32.GetVCPFeatureAndVCPFeatureReply(handle, 0x60, out vct, out curIn, out maxIn))
                                {
                                    em.ActiveInput = curIn & 0xFF;
                                }

                                if (probeCapabilities || prev == null || !prev.HasProbedCaps)
                                {
                                    ProbeCapabilities(em);
                                    em.HasProbedCaps = true;
                                }
                                else
                                {
                                    em.HasProbedCaps = prev.HasProbedCaps;
                                    if (prev.HasMccsModelName && !string.IsNullOrEmpty(prev.Name))
                                    {
                                        em.Name = prev.Name;
                                        em.HasMccsModelName = true;
                                    }
                                    if (prev.Inputs != null && prev.Inputs.Count > 0)
                                    {
                                        em.Inputs = new List<InputSourceItem>(prev.Inputs);
                                    }
                                }
                                if (em.Inputs.Count == 0) em.Inputs = InputSourceItem.FallbackDefaults();
                            }
                            else
                            {
                                em.IsDdc = false;
                                // Preserve user's software-fallback brightness across routine refreshes
                                em.Brightness = (prev != null && !prev.IsDdc) ? prev.Brightness : 100;
                            }

                            discovered.Add(em);
                            return true;
                        }
                    }
                    return true;
                }, IntPtr.Zero);

                _uiDispatcher.BeginInvoke(new Action(delegate
                {
                    if (_isDisposed || gen != _refreshGeneration)
                    {
                        foreach (ExternalMonitor stale in discovered) stale.Dispose();
                        return;
                    }

                    lock (_ddcLock)
                    {
                        Dictionary<string, ExternalMonitor> oldByKey = new Dictionary<string, ExternalMonitor>();
                        foreach (ExternalMonitor old in ExternalMonitors) oldByKey[old.Key] = old;

                        foreach (ExternalMonitor em in discovered)
                        {
                            ExternalMonitor existing;
                            if (oldByKey.TryGetValue(em.Key, out existing))
                            {
                                int prevBrGen = 0, curBrGen = 0;
                                brGenSnap.TryGetValue(em.Key, out prevBrGen);
                                _brightnessWriteGen.TryGetValue(em.Key, out curBrGen);
                                if (curBrGen != prevBrGen)
                                {
                                    em.Brightness = existing.Brightness;
                                }

                                int prevCtGen = 0, curCtGen = 0;
                                ctGenSnap.TryGetValue(em.Key, out prevCtGen);
                                _contrastWriteGen.TryGetValue(em.Key, out curCtGen);
                                if (curCtGen != prevCtGen)
                                {
                                    em.Contrast = existing.Contrast;
                                }

                                int prevInGen = 0, curInGen = 0;
                                inGenSnap.TryGetValue(em.Key, out prevInGen);
                                _inputWriteGen.TryGetValue(em.Key, out curInGen);
                                if (curInGen != prevInGen)
                                {
                                    em.ActiveInput = existing.ActiveInput;
                                }
                            }
                        }

                        foreach (ExternalMonitor old in ExternalMonitors) old.Dispose();
                        ExternalMonitors.Clear();
                        ExternalMonitors.AddRange(discovered);
                    }

                    foreach (ExternalMonitor em in ExternalMonitors)
                    {
                        CachedMonitorSnapshot snap = new CachedMonitorSnapshot();
                        snap.Name = em.Name;
                        snap.HasProbedCaps = em.HasProbedCaps;
                        snap.HasMccsModelName = em.HasMccsModelName;
                        snap.SupportsContrast = em.SupportsContrast;
                        snap.Inputs = new List<InputSourceItem>(em.Inputs);
                        snap.Brightness = em.Brightness;
                        snap.IsDdc = em.IsDdc;
                        _probedCache[em.Key] = snap;
                    }

                    _hasBuiltInBounds = foundInternalBounds;
                    if (foundInternalBounds)
                    {
                        _builtInBounds = internalBounds;
                        _builtInDpiScaleX = internalScaleX;
                        _builtInDpiScaleY = internalScaleY;
                    }

                    BuiltInAvailable = biAvailable;
                    if (BuiltInAvailable && _builtInWriteGen == biGenSnap)
                    {
                        BuiltInBrightness = biVal;
                        _lastObservedBuiltIn = biVal;
                        if (biVal > 2)
                        {
                            SavedBuiltInBrightness = biVal;
                            IsBuiltInBlackout = false;
                        }
                        else
                        {
                            IsBuiltInBlackout = true;
                        }
                    }

                    if (BuiltInAvailable && ExternalMonitors.Count == 0 && IsBuiltInBlackout)
                    {
                        IsBuiltInBlackout = false;
                        int safe = Math.Max(35, SavedBuiltInBrightness);
                        WmiDisplayHelper.SetBuiltInBrightness(safe);
                        BuiltInBrightness = safe;
                        _lastObservedBuiltIn = safe;
                    }

                    if (string.IsNullOrEmpty(SelectedAdvancedKey) || FindMonitor(SelectedAdvancedKey) == null)
                    {
                        SelectedAdvancedKey = ExternalMonitors.Count > 0 ? ExternalMonitors[0].Key : null;
                    }

                    ApplyDimOverlays();
                    Notify();
                    if (onCompleted != null) onCompleted();
                }));
            });
        }

        private static bool IsLikelyInternalPanel(string deviceName, string desc)
        {
            NativeWin32.DISPLAY_DEVICE dd = new NativeWin32.DISPLAY_DEVICE();
            dd.cb = Marshal.SizeOf(typeof(NativeWin32.DISPLAY_DEVICE));
            if (NativeWin32.EnumDisplayDevices(deviceName, 0, ref dd, 0))
            {
                string id = (dd.DeviceID ?? "").ToUpperInvariant();
                if (id.Contains("LGD") || id.Contains("BOE") || id.Contains("AUO") || id.Contains("SHP") || id.Contains("SDC") || id.Contains("CMN") || id.Contains("INTERNAL"))
                {
                    return true;
                }
            }
            string d = (desc ?? "").ToLowerInvariant();
            return d.Contains("internal") || d.Contains("laptop");
        }

        private static string ResolveFriendlyName(string devName, List<string> wmiNames, int idx)
        {
            if (idx < wmiNames.Count && !string.IsNullOrEmpty(wmiNames[idx]))
            {
                return wmiNames[idx];
            }
            NativeWin32.DISPLAY_DEVICE dd = new NativeWin32.DISPLAY_DEVICE();
            dd.cb = Marshal.SizeOf(typeof(NativeWin32.DISPLAY_DEVICE));
            if (NativeWin32.EnumDisplayDevices(devName, 0, ref dd, 0))
            {
                if (!string.IsNullOrEmpty(dd.DeviceString) && dd.DeviceString != "Generic PnP Monitor")
                {
                    return dd.DeviceString;
                }
            }
            return Loc.Get("display.external.default") + " " + (idx + 1);
        }

        private static void ProbeCapabilities(ExternalMonitor em)
        {
            try
            {
                uint len;
                if (!NativeWin32.GetCapabilitiesStringLength(em.PhysicalHandle, out len) || len < 8 || len > 4096) return;
                StringBuilder sb = new StringBuilder((int)len);
                if (!NativeWin32.CapabilitiesRequestAndCapabilitiesReply(em.PhysicalHandle, sb, len)) return;
                string raw = sb.ToString();

                Match mModel = Regex.Match(raw, @"model\(([^)]+)\)");
                if (mModel.Success)
                {
                    string model = mModel.Groups[1].Value.Trim();
                    if (!string.IsNullOrEmpty(model) && (em.Name.StartsWith(Loc.Get("display.external.default")) || em.Name.Contains("Generic")))
                    {
                        em.Name = model;
                        em.HasMccsModelName = true;
                    }
                }

                Match mIn = Regex.Match(raw, @"(?<![0-9A-Fa-f])60\(([^)]+)\)");
                if (mIn.Success)
                {
                    List<uint> codes = new List<uint>();
                    string[] parts = mIn.Groups[1].Value.Split(new char[] { ' ', '\t', '\r', '\n' }, StringSplitOptions.RemoveEmptyEntries);
                    foreach (string p in parts)
                    {
                        uint v;
                        if (uint.TryParse(p, NumberStyles.HexNumber, CultureInfo.InvariantCulture, out v))
                        {
                            codes.Add(v);
                        }
                    }
                    em.Inputs = InputSourceItem.BuildFromCodes(codes);
                }
            }
            catch { }
        }

        public ExternalMonitor FindMonitor(string key)
        {
            foreach (ExternalMonitor m in ExternalMonitors)
            {
                if (m.Key == key) return m;
            }
            return null;
        }

        public void SetExternalBrightness(string key, int pct, bool showHud, bool propagate)
        {
            SetExternalBrightness(key, pct, showHud, propagate, true);
        }

        public void SetExternalBrightness(string key, int pct, bool showHud, bool propagate, bool clearPreset)
        {
            ExternalMonitor em = FindMonitor(key);
            if (em == null) return;
            int clamped = Math.Max(0, Math.Min(100, pct));
            em.Brightness = clamped;
            int prevGen = 0;
            _brightnessWriteGen.TryGetValue(key, out prevGen);
            _brightnessWriteGen[key] = prevGen + 1;
            if (clearPreset) ActivePresetId = null;

            CachedMonitorSnapshot snap;
            if (_probedCache.TryGetValue(key, out snap))
            {
                snap.Brightness = clamped;
            }

            if (em.IsDdc)
            {
                uint raw = DdcRawFromPerceptual(clamped, em.BrightnessMax);
                ScheduleDdcWrite("br:" + key, key, 0x10, raw);
            }
            else
            {
                ApplyDimOverlays();
            }

            if (propagate && SyncEnabled)
            {
                foreach (ExternalMonitor other in ExternalMonitors)
                {
                    if (other.Key != key) SetExternalBrightness(other.Key, clamped, false, false, false);
                }
                if (BuiltInAvailable && !IsBuiltInBlackout)
                {
                    int safeBi = Math.Max(6, clamped);
                    _builtInWriteGen++;
                    BuiltInBrightness = safeBi;
                    _lastObservedBuiltIn = safeBi;
                    SavedBuiltInBrightness = safeBi;
                    WmiDisplayHelper.SetBuiltInBrightness(safeBi);
                }
            }

            if (showHud)
            {
                string title = (SyncEnabled && TotalDisplayCount >= 2) ? Loc.Get("hud.sync.title") : em.Name;
                _hud.ShowToast(Theme, title, clamped + "%", clamped / 100.0);
            }
        }

        public void SetExternalContrast(string key, int pct)
        {
            SetExternalContrast(key, pct, true);
        }

        public void SetExternalContrast(string key, int pct, bool clearPreset)
        {
            ExternalMonitor em = FindMonitor(key);
            if (em == null || !em.IsDdc) return;
            int clamped = Math.Max(0, Math.Min(100, pct));
            em.Contrast = clamped;
            int prevGen = 0;
            _contrastWriteGen.TryGetValue(key, out prevGen);
            _contrastWriteGen[key] = prevGen + 1;
            if (clearPreset) ActivePresetId = null;
            uint raw = (uint)Math.Round(clamped * em.ContrastMax / 100.0);
            ScheduleDdcWrite("ct:" + key, key, 0x12, raw);
        }

        public void SetInputSource(string key, InputSourceItem src)
        {
            ExternalMonitor em = FindMonitor(key);
            if (em == null || !em.IsDdc) return;
            em.ActiveInput = src.Code;
            int prevGen = 0;
            _inputWriteGen.TryGetValue(key, out prevGen);
            _inputWriteGen[key] = prevGen + 1;
            uint code = src.Code;
            ThreadPool.QueueUserWorkItem(delegate
            {
                lock (_ddcLock)
                {
                    ExternalMonitor live = FindMonitor(key);
                    if (live != null && live.IsDdc && live.PhysicalHandle != IntPtr.Zero)
                    {
                        try { NativeWin32.SetVCPFeature(live.PhysicalHandle, 0x60, code); } catch { }
                    }
                }
            });
            _hud.ShowToast(Theme, Loc.Get("hud.input.title"), src.Label, null);
            Notify();
        }

        public void SetExtraDim(double dim)
        {
            SetExtraDim(dim, true);
        }

        public void SetExtraDim(double dim, bool clearPreset)
        {
            ExtraDim = Math.Max(0.0, Math.Min(0.55, dim));
            if (clearPreset) ActivePresetId = null;
            ApplyDimOverlays();
        }

        public void SetBuiltInBrightness(int pct, bool propagate)
        {
            SetBuiltInBrightness(pct, propagate, true);
        }

        public void SetBuiltInBrightness(int pct, bool propagate, bool clearPreset)
        {
            if (!BuiltInAvailable) return;
            int minFloor = CanBlackoutBuiltIn ? 0 : 5;
            int clamped = Math.Max(minFloor, Math.Min(100, pct));
            _builtInWriteGen++;
            BuiltInBrightness = clamped;
            _lastObservedBuiltIn = clamped;
            if (clearPreset) ActivePresetId = null;
            if (clamped > 2)
            {
                SavedBuiltInBrightness = clamped;
                IsBuiltInBlackout = false;
            }
            else
            {
                IsBuiltInBlackout = true;
            }
            WmiDisplayHelper.SetBuiltInBrightness(clamped);

            if (propagate && SyncEnabled && clamped > 2)
            {
                foreach (ExternalMonitor em in ExternalMonitors)
                {
                    SetExternalBrightness(em.Key, clamped, false, false, false);
                }
            }
        }

        public void ToggleBuiltInBlackout()
        {
            if (!CanBlackoutBuiltIn) return;
            _builtInWriteGen++;
            if (IsBuiltInBlackout)
            {
                int target;
                if (SunsetEnabled)
                {
                    target = Math.Max(6, ComputeSunsetTarget());
                }
                else if (SyncEnabled && ExternalMonitors.Count > 0)
                {
                    target = Math.Max(6, ExternalMonitors[0].Brightness);
                }
                else
                {
                    target = Math.Max(25, SavedBuiltInBrightness);
                }
                IsBuiltInBlackout = false;
                BuiltInBrightness = target;
                _lastObservedBuiltIn = target;
                WmiDisplayHelper.SetBuiltInBrightness(target);
                _hud.ShowToast(Theme, Loc.Get("hud.builtin.wake.title"), target + "%", target / 100.0);
            }
            else
            {
                if (BuiltInBrightness > 2) SavedBuiltInBrightness = BuiltInBrightness;
                IsBuiltInBlackout = true;
                BuiltInBrightness = 0;
                _lastObservedBuiltIn = 0;
                WmiDisplayHelper.SetBuiltInBrightness(0);
                _hud.ShowToast(Theme, Loc.Get("hud.builtin.off.title"), Loc.Get("hud.builtin.off.subtitle"), 0.0);
            }
            Notify();
        }

        public void StepBrightness(int delta)
        {
            if (ExtraDim > 0.01 && delta > 0)
            {
                SetExtraDim(Math.Max(0.0, ExtraDim - 0.10));
                _hud.ShowToast(Theme, Loc.Get("hud.dimmer.title"), Loc.Format("hud.dimmer.subtitle", (int)Math.Round(ExtraDim * 100)), 1.0 - ExtraDim / 0.55);
                Notify();
                return;
            }
            if (ExternalMonitors.Count == 0)
            {
                if (BuiltInAvailable)
                {
                    if (BuiltInBrightness <= 6 && delta < 0)
                    {
                        double nextDim = Math.Min(0.55, ExtraDim + 0.10);
                        SetExtraDim(nextDim);
                        _hud.ShowToast(Theme, Loc.Get("hud.dimmer.title"), Loc.Format("hud.dimmer.subtitle", (int)Math.Round(nextDim * 100)), nextDim / 0.55);
                        Notify();
                        return;
                    }
                    int target = Math.Max(6, Math.Min(100, BuiltInBrightness + delta));
                    SetBuiltInBrightness(target, false);
                    _hud.ShowToast(Theme, Loc.Get("display.builtin.default"), target + "%", target / 100.0);
                    Notify();
                }
                return;
            }
            ExternalMonitor primary = ExternalMonitors[0];
            if (primary.Brightness <= 0 && delta < 0)
            {
                double nextDim = Math.Min(0.55, ExtraDim + 0.10);
                SetExtraDim(nextDim);
                _hud.ShowToast(Theme, Loc.Get("hud.dimmer.title"), Loc.Format("hud.dimmer.subtitle", (int)Math.Round(nextDim * 100)), nextDim / 0.55);
                Notify();
                return;
            }
            if (SyncEnabled)
            {
                int nextBr = Math.Max(0, Math.Min(100, primary.Brightness + delta));
                SetExternalBrightness(primary.Key, nextBr, true, true);
            }
            else
            {
                for (int i = 0; i < ExternalMonitors.Count; i++)
                {
                    ExternalMonitor em = ExternalMonitors[i];
                    int nextBr = Math.Max(0, Math.Min(100, em.Brightness + delta));
                    SetExternalBrightness(em.Key, nextBr, i == 0, false);
                }
            }
            Notify();
        }

        public void ApplyPreset(ScenePreset preset)
        {
            ActivePresetId = preset.Id;
            if (ExternalMonitors.Count == 0)
            {
                if (BuiltInAvailable) SetBuiltInBrightness(Math.Max(6, preset.Brightness), false, false);
            }
            else
            {
                for (int i = 0; i < ExternalMonitors.Count; i++)
                {
                    ExternalMonitor em = ExternalMonitors[i];
                    SetExternalBrightness(em.Key, preset.Brightness, false, i == 0 && SyncEnabled, false);
                    if (em.IsDdc) SetExternalContrast(em.Key, preset.Contrast, false);
                }
            }
            SetExtraDim(preset.ExtraDim, false);

            bool hasDdc = false;
            foreach (ExternalMonitor m in ExternalMonitors) { if (m.IsDdc) hasDdc = true; }
            string sub = preset.ExtraDim > 0
                ? Loc.Format("hud.preset.night.subtitle", (int)Math.Round(preset.ExtraDim * 100))
                : (hasDdc ? Loc.Format("hud.preset.normal.subtitle", preset.Brightness, preset.Contrast) : Loc.Format("hud.preset.simple.subtitle", preset.Brightness));
            _hud.ShowToast(Theme, Loc.Format("hud.preset.title", Loc.Get(preset.NameKey)), sub, preset.Brightness / 100.0);
            Notify();
        }

        private int ComputeSunsetTarget()
        {
            DateTime now = DateTime.Now;
            double h = now.Hour + now.Minute / 60.0;
            if (h >= 8.0 && h < 16.5) return 75;
            if (h >= 16.5 && h < 20.5) return (int)Math.Round(75.0 - ((h - 16.5) / 4.0) * 43.0);
            if (h >= 20.5 || h < 6.5) return 32;
            return (int)Math.Round(32.0 + ((h - 6.5) / 1.5) * 43.0);
        }

        public void ApplySunset(bool showHud)
        {
            DateTime now = DateTime.Now;
            int target = ComputeSunsetTarget();

            foreach (ExternalMonitor em in ExternalMonitors)
            {
                SetExternalBrightness(em.Key, target, false, false);
            }
            if (BuiltInAvailable && !IsBuiltInBlackout)
            {
                SetBuiltInBrightness(target, false);
            }
            if (showHud)
            {
                string tStr = now.ToString("HH:mm");
                _hud.ShowToast(Theme, Loc.Get("hud.sunset.on.title"), Loc.Format("hud.sunset.on.subtitle", tStr, target), target / 100.0);
            }
            Notify();
        }

        private void PollBuiltInBrightness(object sender, EventArgs e)
        {
            if (!BuiltInAvailable || _builtInPollInFlight || _isDisposed) return;
            _builtInPollInFlight = true;
            int expectedGen = _builtInWriteGen;

            ThreadPool.QueueUserWorkItem(delegate
            {
                int cur;
                bool ok = WmiDisplayHelper.TryGetBuiltInBrightness(out cur);
                _uiDispatcher.BeginInvoke(new Action(delegate
                {
                    _builtInPollInFlight = false;
                    if (_isDisposed || !BuiltInAvailable || !ok || _builtInWriteGen != expectedGen) return;
                    if (Math.Abs(cur - _lastObservedBuiltIn) >= 2)
                    {
                        _lastObservedBuiltIn = cur;
                        BuiltInBrightness = cur;
                        if (cur > 2)
                        {
                            SavedBuiltInBrightness = cur;
                            IsBuiltInBlackout = false;
                            if (SyncEnabled && ExternalMonitors.Count > 0)
                            {
                                for (int i = 0; i < ExternalMonitors.Count; i++)
                                {
                                    SetExternalBrightness(ExternalMonitors[i].Key, cur, i == 0, false);
                                }
                            }
                        }
                        else
                        {
                            IsBuiltInBlackout = true;
                        }
                        Notify();
                    }
                }));
            });
        }

        private void ApplyDimOverlays()
        {
            HashSet<string> active = new HashSet<string>();
            if (ExternalMonitors.Count == 0 && BuiltInAvailable)
            {
                active.Add("BUILTIN");
                if (_hasBuiltInBounds)
                {
                    _dimmer.SetDim("BUILTIN", _builtInBounds, _builtInDpiScaleX, _builtInDpiScaleY, ExtraDim);
                }
                else
                {
                    Rect primaryDip = new Rect(0, 0, SystemParameters.PrimaryScreenWidth, SystemParameters.PrimaryScreenHeight);
                    _dimmer.SetDimDip("BUILTIN", primaryDip, ExtraDim);
                }
            }
            else
            {
                foreach (ExternalMonitor em in ExternalMonitors)
                {
                    active.Add(em.Key);
                    double dim = em.IsDdc ? ExtraDim : Math.Min(0.80, (1.0 - em.Brightness / 100.0) * 0.68 + ExtraDim);
                    _dimmer.SetDim(em.Key, em.Bounds, em.DpiScaleX, em.DpiScaleY, dim);
                }
            }
            _dimmer.Prune(active);
        }

        private void ScheduleDdcWrite(string timerKey, string monitorKey, byte vcp, uint value)
        {
            DispatcherTimer t;
            if (_ddcTimers.TryGetValue(timerKey, out t))
            {
                t.Stop();
            }
            t = new DispatcherTimer();
            t.Interval = TimeSpan.FromMilliseconds(35);
            t.Tick += delegate
            {
                t.Stop();
                ThreadPool.QueueUserWorkItem(delegate
                {
                    lock (_ddcLock)
                    {
                        ExternalMonitor live = FindMonitor(monitorKey);
                        if (live != null && live.IsDdc && live.PhysicalHandle != IntPtr.Zero)
                        {
                            try { NativeWin32.SetVCPFeature(live.PhysicalHandle, vcp, value); } catch { }
                        }
                    }
                });
            };
            _ddcTimers[timerKey] = t;
            t.Start();
        }

        public void ReconcileAfterWake()
        {
            RefreshDisplays(false, delegate
            {
                if (SunsetEnabled)
                {
                    ApplySunset(false);
                }
                else if (SyncEnabled)
                {
                    if (BuiltInAvailable && !IsBuiltInBlackout)
                    {
                        foreach (ExternalMonitor em in ExternalMonitors)
                        {
                            if (Math.Abs(em.Brightness - BuiltInBrightness) >= 2)
                            {
                                SetExternalBrightness(em.Key, BuiltInBrightness, false, false);
                            }
                        }
                    }
                    else if (ExternalMonitors.Count >= 2)
                    {
                        int target = ExternalMonitors[0].Brightness;
                        for (int i = 1; i < ExternalMonitors.Count; i++)
                        {
                            if (Math.Abs(ExternalMonitors[i].Brightness - target) >= 2)
                            {
                                SetExternalBrightness(ExternalMonitors[i].Key, target, false, false);
                            }
                        }
                    }
                    Notify();
                }
            });
        }

        public static string GetCurrentVersionString()
        {
            Version v = Assembly.GetExecutingAssembly().GetName().Version;
            if (v != null) return v.Major + "." + v.Minor + "." + v.Build;
            return "1.3.1";
        }

        private static long GetUnixNow()
        {
            return (long)(DateTime.UtcNow - new DateTime(1970, 1, 1, 0, 0, 0, DateTimeKind.Utc)).TotalSeconds;
        }

        private static string NormalizeVersion(string raw)
        {
            if (string.IsNullOrEmpty(raw)) return "";
            string s = raw.Trim();
            if (s.StartsWith("v") || s.StartsWith("V")) s = s.Substring(1);
            int dash = s.IndexOf('-');
            if (dash >= 0) s = s.Substring(0, dash);
            int plus = s.IndexOf('+');
            if (plus >= 0) s = s.Substring(0, plus);
            return s;
        }

        private static List<int> ParseVersionParts(string version)
        {
            List<int> list = new List<int>();
            string norm = NormalizeVersion(version);
            if (string.IsNullOrEmpty(norm)) return list;
            string[] parts = norm.Split('.');
            foreach (string p in parts)
            {
                int n;
                if (int.TryParse(p, NumberStyles.Integer, CultureInfo.InvariantCulture, out n))
                {
                    list.Add(n);
                }
            }
            return list;
        }

        public static bool IsVersionNewer(string remote, string current)
        {
            List<int> r = ParseVersionParts(remote);
            List<int> c = ParseVersionParts(current);
            if (r.Count == 0) return false;
            int count = Math.Max(r.Count, c.Count);
            for (int i = 0; i < count; i++)
            {
                int rv = i < r.Count ? r[i] : 0;
                int cv = i < c.Count ? c[i] : 0;
                if (rv != cv) return rv > cv;
            }
            return false;
        }

        private static string ExtractJsonStringField(string json, string field)
        {
            Match m = Regex.Match(json, "\"" + Regex.Escape(field) + "\"\\s*:\\s*\"([^\"]+)\"");
            return m.Success ? m.Groups[1].Value.Replace("\\/", "/") : null;
        }

        private static bool ExtractJsonBoolField(string json, string field)
        {
            Match m = Regex.Match(json, "\"" + Regex.Escape(field) + "\"\\s*:\\s*(true|false)", RegexOptions.IgnoreCase);
            return m.Success && string.Equals(m.Groups[1].Value, "true", StringComparison.OrdinalIgnoreCase);
        }

        private void SaveUpdateCache(long checkUnix, string tag, string url)
        {
            try
            {
                using (RegistryKey k = Registry.CurrentUser.CreateSubKey(RegPrefsPath))
                {
                    if (k != null)
                    {
                        k.SetValue("LastUpdateCheckUnix", checkUnix.ToString(CultureInfo.InvariantCulture), RegistryValueKind.String);
                        if (!string.IsNullOrEmpty(tag))
                        {
                            k.SetValue("CachedUpdateTag", tag, RegistryValueKind.String);
                            k.SetValue("CachedUpdateUrl", url ?? ReleasesFallbackUrl, RegistryValueKind.String);
                        }
                        else
                        {
                            k.DeleteValue("CachedUpdateTag", false);
                            k.DeleteValue("CachedUpdateUrl", false);
                        }
                    }
                }
            }
            catch { }
        }

        public void CheckForUpdates(bool manual)
        {
            if (_updateRequestInFlight) return;
            long now = GetUnixNow();
            if (!manual && _lastUpdateCheckUnix > 0 && (now - _lastUpdateCheckUnix) < UpdateCheckIntervalSeconds)
            {
                return;
            }

            _updateStatusClearTimer.Stop();
            _updateRequestInFlight = true;
            if (manual)
            {
                UpdateStatus = "checking";
                Notify();
            }

            string currentVer = GetCurrentVersionString();
            ThreadPool.QueueUserWorkItem(delegate
            {
                string foundTag = null;
                string foundUrl = null;
                bool ok = false;
                bool hasNewer = false;

                try
                {
                    // Ensure TLS 1.2 on .NET Framework 4.x
                    ServicePointManager.SecurityProtocol |= (SecurityProtocolType)3072;
                    HttpWebRequest req = (HttpWebRequest)WebRequest.Create(LatestReleaseApiUrl);
                    req.Method = "GET";
                    req.Accept = "application/vnd.github+json";
                    req.UserAgent = "Vesper/" + currentVer;
                    req.Timeout = 12000;
                    req.ReadWriteTimeout = 12000;

                    using (HttpWebResponse resp = (HttpWebResponse)req.GetResponse())
                    {
                        if (resp.StatusCode == HttpStatusCode.OK)
                        {
                            using (Stream stream = resp.GetResponseStream())
                            using (StreamReader reader = new StreamReader(stream, Encoding.UTF8))
                            {
                                string body = reader.ReadToEnd();
                                string tag = ExtractJsonStringField(body, "tag_name");
                                string htmlUrl = ExtractJsonStringField(body, "html_url");
                                bool isDraft = ExtractJsonBoolField(body, "draft");
                                bool isPre = ExtractJsonBoolField(body, "prerelease");

                                if (!string.IsNullOrEmpty(tag))
                                {
                                    ok = true;
                                    if (!isDraft && !isPre && IsVersionNewer(tag, currentVer))
                                    {
                                        hasNewer = true;
                                        foundTag = tag.Trim();
                                        foundUrl = (!string.IsNullOrEmpty(htmlUrl) && htmlUrl.StartsWith(AllowedReleaseUrlPrefix, StringComparison.OrdinalIgnoreCase))
                                            ? htmlUrl
                                            : ReleasesFallbackUrl;
                                    }
                                }
                            }
                        }
                    }
                }
                catch { }

                _uiDispatcher.BeginInvoke(new Action(delegate
                {
                    _updateRequestInFlight = false;
                    if (!ok)
                    {
                        if (manual)
                        {
                            UpdateStatus = "failed";
                            _updateStatusClearTimer.Start();
                            Notify();
                        }
                        return;
                    }

                    _lastUpdateCheckUnix = GetUnixNow();
                    if (hasNewer)
                    {
                        AvailableUpdateTag = foundTag;
                        AvailableUpdateUrl = foundUrl;
                        UpdateStatus = "available";
                        SaveUpdateCache(_lastUpdateCheckUnix, foundTag, foundUrl);
                    }
                    else
                    {
                        AvailableUpdateTag = null;
                        AvailableUpdateUrl = null;
                        SaveUpdateCache(_lastUpdateCheckUnix, null, null);
                        if (manual)
                        {
                            UpdateStatus = "uptodate";
                            _updateStatusClearTimer.Start();
                        }
                        else
                        {
                            UpdateStatus = "idle";
                        }
                    }
                    Notify();
                }));
            });
        }

        public void OpenUpdateUrl()
        {
            string url = !string.IsNullOrEmpty(AvailableUpdateUrl) && AvailableUpdateUrl.StartsWith(AllowedReleaseUrlPrefix, StringComparison.OrdinalIgnoreCase)
                ? AvailableUpdateUrl
                : ReleasesFallbackUrl;
            try
            {
                Process.Start(new ProcessStartInfo(url) { UseShellExecute = true });
            }
            catch { }
        }

        public void Cleanup()
        {
            _isDisposed = true;
            _refreshGeneration++;
            _sunsetTimer.Stop();
            _pollTimer.Stop();
            _updateAutoTimer.Stop();
            _updateStatusClearTimer.Stop();
            foreach (KeyValuePair<string, DispatcherTimer> kv in _ddcTimers)
            {
                kv.Value.Stop();
            }
            _ddcTimers.Clear();
            _dimmer.ClearAll();
            _hud.Close();
            if (KeepAwake) NativeWin32.SetThreadExecutionState(NativeWin32.ES_CONTINUOUS);
            lock (_ddcLock)
            {
                foreach (ExternalMonitor em in ExternalMonitors) em.Dispose();
                ExternalMonitors.Clear();
            }
        }
    }

    // =========================================================================
    // 10. Control Center Popover Window (Auto-Themed Light/Dark + System Accent)
    // =========================================================================
    internal sealed class PopoverWindow : Window
    {
        private readonly VesperController _ctrl;
        private readonly Border _shell;
        private readonly StackPanel _contentStack;
        private bool _showMore;
        public DateTime LastDeactivatedAt = DateTime.MinValue;

        public PopoverWindow(VesperController ctrl)
        {
            _ctrl = ctrl;
            WindowStyle = WindowStyle.None;
            AllowsTransparency = true;
            Background = Brushes.Transparent;
            Topmost = true;
            ShowInTaskbar = false;
            ResizeMode = ResizeMode.NoResize;
            Width = 332;
            SizeToContent = SizeToContent.Height;

            _contentStack = new StackPanel();
            _shell = new Border();
            _shell.CornerRadius = new CornerRadius(16);
            _shell.Padding = new Thickness(14);
            _shell.Margin = new Thickness(8);
            _shell.BorderThickness = new Thickness(1);
            _shell.Child = _contentStack;
            _shell.Effect = new DropShadowEffect { BlurRadius = 22, ShadowDepth = 6, Opacity = 0.28, Color = Colors.Black };
            Content = _shell;

            Deactivated += delegate
            {
                LastDeactivatedAt = DateTime.UtcNow;
                Hide();
            };

            _ctrl.StateChanged += delegate
            {
                if (IsVisible)
                {
                    RebuildUI();
                    RepositionNearTray();
                }
            };

            RebuildUI();
        }

        private void RepositionNearTray()
        {
            Rect wa = SystemParameters.WorkArea;
            Left = wa.Right - Width - 4;
            UpdateLayout();
            double h = ActualHeight > 20 ? ActualHeight : 380;
            Top = wa.Bottom - h - 4;
            if (Top < wa.Top + 4) Top = wa.Top + 4;
        }

        public void ShowNearTray()
        {
            _ctrl.Theme = SystemTheme.ReadCurrent();
            RebuildUI();

            Rect wa = SystemParameters.WorkArea;
            Left = wa.Right - Width - 4;
            Top = wa.Bottom - 420;
            Show();
            RepositionNearTray();
            Activate();
            _ctrl.RefreshDisplays(false);
        }

        public void RebuildUI()
        {
            SystemTheme th = _ctrl.Theme;
            _shell.Background = new SolidColorBrush(th.WindowBg);
            _shell.BorderBrush = new SolidColorBrush(th.CardBorder);
            _contentStack.Children.Clear();

            // 1. Header Bar
            DockPanel header = new DockPanel();
            header.Margin = new Thickness(2, 0, 2, 10);

            StackPanel rightBtns = new StackPanel { Orientation = Orientation.Horizontal };
            DockPanel.SetDock(rightBtns, Dock.Right);
            rightBtns.Children.Add(MakeIconCircleBtn("\uE72C", Loc.Get("refresh.help"), th, delegate { _ctrl.RefreshDisplays(true); }));
            Button quitBtn = MakeIconCircleBtn("\uE7E8", Loc.Get("quit.help"), th, delegate { Application.Current.Shutdown(); });
            quitBtn.Margin = new Thickness(6, 0, 0, 0);
            rightBtns.Children.Add(quitBtn);
            header.Children.Add(rightBtns);

            StackPanel brand = new StackPanel { Orientation = Orientation.Horizontal, VerticalAlignment = VerticalAlignment.Center };
            TextBlock moonIcon = new TextBlock
            {
                Text = "\uE708",
                FontFamily = new FontFamily("Segoe MDL2 Assets"),
                FontSize = 13.5,
                Foreground = new SolidColorBrush(th.TextSecondary),
                VerticalAlignment = VerticalAlignment.Center,
                Margin = new Thickness(0, 0, 6, 0)
            };
            Version ver = Assembly.GetExecutingAssembly().GetName().Version;
            string verLabel = ver != null ? ("v" + ver.Major + "." + ver.Minor + "." + ver.Build) : "v1.3.1";
            TextBlock titleTb = new TextBlock
            {
                Text = "Vesper",
                FontFamily = new FontFamily("Segoe UI Semibold"),
                FontSize = 13.5,
                Foreground = new SolidColorBrush(th.TextPrimary),
                VerticalAlignment = VerticalAlignment.Center
            };
            TextBlock verTb = new TextBlock
            {
                Text = verLabel,
                FontFamily = new FontFamily("Segoe UI"),
                FontSize = 10,
                Foreground = new SolidColorBrush(th.TextTertiary),
                VerticalAlignment = VerticalAlignment.Bottom,
                Margin = new Thickness(5, 0, 0, 1)
            };
            brand.Children.Add(moonIcon);
            brand.Children.Add(titleTb);
            brand.Children.Add(verTb);
            if (!string.IsNullOrEmpty(_ctrl.AvailableUpdateTag))
            {
                Button updBadge = MakePillButton("\u2191 " + _ctrl.AvailableUpdateTag, true, th, delegate { _ctrl.OpenUpdateUrl(); });
                updBadge.Margin = new Thickness(6, 0, 0, 0);
                updBadge.VerticalAlignment = VerticalAlignment.Center;
                updBadge.ToolTip = Loc.Format("update.available.help", _ctrl.AvailableUpdateTag);
                brand.Children.Add(updBadge);
            }
            header.Children.Add(brand);
            _contentStack.Children.Add(header);

            // 2. External Monitor Cards
            foreach (ExternalMonitor em in _ctrl.ExternalMonitors)
            {
                ExternalMonitor mon = em;
                StackPanel cardStack = new StackPanel();

                DockPanel rowTop = new DockPanel();
                rowTop.Margin = new Thickness(0, 0, 0, 8);

                StackPanel badge = new StackPanel { Orientation = Orientation.Horizontal, VerticalAlignment = VerticalAlignment.Center };
                DockPanel.SetDock(badge, Dock.Right);
                Ellipse dot = new Ellipse
                {
                    Width = 6,
                    Height = 6,
                    Fill = new SolidColorBrush(mon.IsDdc ? Color.FromRgb(48, 209, 88) : Color.FromRgb(48, 176, 199)),
                    Margin = new Thickness(0, 0, 4, 0)
                };
                TextBlock badgeTxt = new TextBlock
                {
                    Text = mon.IsDdc ? Loc.Get("backend.ddc") : Loc.Get("backend.soft"),
                    FontFamily = new FontFamily("Segoe UI"),
                    FontSize = 10.5,
                    Foreground = new SolidColorBrush(th.TextSecondary)
                };
                badge.Children.Add(dot);
                badge.Children.Add(badgeTxt);
                rowTop.Children.Add(badge);

                TextBlock nameTb = new TextBlock
                {
                    Text = mon.Name,
                    FontFamily = new FontFamily("Segoe UI Semibold"),
                    FontSize = 12,
                    Foreground = new SolidColorBrush(th.TextPrimary),
                    TextTrimming = TextTrimming.CharacterEllipsis
                };
                rowTop.Children.Add(nameTb);
                cardStack.Children.Add(rowTop);

                CapsuleSlider slider = null;
                slider = new CapsuleSlider("\uE706", 0, 100, mon.Brightness, mon.Brightness + "%", false, th, delegate(double v)
                {
                    int iv = (int)Math.Round(v);
                    slider.UpdateValue(iv, iv + "%");
                    _ctrl.SetExternalBrightness(mon.Key, iv, false, true);
                });
                cardStack.Children.Add(slider);
                _contentStack.Children.Add(MakeCard(cardStack, th));
            }

            // 3. Built-in Laptop Display Card
            if (_ctrl.BuiltInAvailable)
            {
                StackPanel biStack = new StackPanel();
                DockPanel rowTop = new DockPanel();
                rowTop.Margin = new Thickness(0, 0, 0, 8);

                if (_ctrl.CanBlackoutBuiltIn)
                {
                    Button boBtn = MakePillButton(
                        _ctrl.IsBuiltInBlackout ? Loc.Get("builtin.wake") : Loc.Get("builtin.blackout"),
                        _ctrl.IsBuiltInBlackout,
                        th,
                        delegate { _ctrl.ToggleBuiltInBlackout(); }
                    );
                    DockPanel.SetDock(boBtn, Dock.Right);
                    rowTop.Children.Add(boBtn);
                }

                TextBlock biName = new TextBlock
                {
                    Text = Loc.Get("display.builtin.default"),
                    FontFamily = new FontFamily("Segoe UI Semibold"),
                    FontSize = 12,
                    Foreground = new SolidColorBrush(th.TextPrimary),
                    VerticalAlignment = VerticalAlignment.Center
                };
                rowTop.Children.Add(biName);
                biStack.Children.Add(rowTop);

                string initTxt = _ctrl.IsBuiltInBlackout ? Loc.Get("builtin.off") : (_ctrl.BuiltInBrightness + "%");
                CapsuleSlider biSlider = null;
                biSlider = new CapsuleSlider("\uE7F8", 0, 100, _ctrl.BuiltInBrightness, initTxt, false, th, delegate(double v)
                {
                    int iv = (int)Math.Round(v);
                    biSlider.UpdateValue(iv, iv <= 2 && _ctrl.CanBlackoutBuiltIn ? Loc.Get("builtin.off") : (iv + "%"));
                    _ctrl.SetBuiltInBrightness(iv, true);
                });
                biStack.Children.Add(biSlider);
                _contentStack.Children.Add(MakeCard(biStack, th));
            }

            // 4. Unified Scene Strip (Outer 12 / Inner 8 Nested Radius + Restrained Accent Icon)
            Grid presetGrid = new Grid();
            for (int i = 0; i < VesperController.Presets.Length; i++)
            {
                presetGrid.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
                ScenePreset p = VesperController.Presets[i];
                bool active = _ctrl.ActivePresetId == p.Id;
                Button btn = MakeSceneChip(p.Glyph, Loc.Get(p.NameKey), active, th, delegate { _ctrl.ApplyPreset(p); });
                btn.Margin = new Thickness(i == 0 ? 0 : 2, 0, i == VesperController.Presets.Length - 1 ? 0 : 2, 0);
                Grid.SetColumn(btn, i);
                presetGrid.Children.Add(btn);
            }
            Border presetStrip = new Border
            {
                CornerRadius = new CornerRadius(12),
                Padding = new Thickness(4),
                Margin = new Thickness(0, 0, 0, 10),
                Background = new SolidColorBrush(th.CardBg),
                BorderBrush = new SolidColorBrush(th.CardBorder),
                BorderThickness = new Thickness(0.8),
                Child = presetGrid
            };
            _contentStack.Children.Add(presetStrip);

            // 5. Quick Toggle Pills (Sync / Sunset / Awake)
            Grid toggleGrid = new Grid();
            toggleGrid.Margin = new Thickness(0, 0, 0, 10);
            int colIdx = 0;
            if (_ctrl.TotalDisplayCount >= 2)
            {
                toggleGrid.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
                Button b = MakeQuickPill("\uE71B", Loc.Get("toggle.sync"), _ctrl.SyncEnabled, th, delegate { _ctrl.SetSync(!_ctrl.SyncEnabled); });
                b.Margin = new Thickness(0, 0, 3, 0);
                Grid.SetColumn(b, colIdx++);
                toggleGrid.Children.Add(b);
            }
            toggleGrid.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
            Button sunsetBtn = MakeQuickPill("\uE706", Loc.Get("toggle.sunset"), _ctrl.SunsetEnabled, th, delegate { _ctrl.SetSunset(!_ctrl.SunsetEnabled); });
            sunsetBtn.Margin = new Thickness(colIdx > 0 ? 3 : 0, 0, 3, 0);
            Grid.SetColumn(sunsetBtn, colIdx++);
            toggleGrid.Children.Add(sunsetBtn);

            toggleGrid.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
            Button awakeBtn = MakeQuickPill("\uEC32", Loc.Get("toggle.awake"), _ctrl.KeepAwake, th, delegate { _ctrl.SetKeepAwake(!_ctrl.KeepAwake); });
            awakeBtn.Margin = new Thickness(3, 0, 0, 0);
            Grid.SetColumn(awakeBtn, colIdx++);
            toggleGrid.Children.Add(awakeBtn);
            _contentStack.Children.Add(toggleGrid);

            // 6. Quiet Disclosure Toggle & Advanced Drawer
            bool hasDdc = false;
            foreach (ExternalMonitor m in _ctrl.ExternalMonitors) { if (m.IsDdc) hasDdc = true; }
            string drawerLabel = _showMore ? Loc.Get("more.hide") : (hasDdc ? Loc.Get("more.show") : Loc.Get("more.show.simple"));
            Button drawerBtn = MakeDrawerToggle(drawerLabel, _showMore, th, delegate
            {
                _showMore = !_showMore;
                RebuildUI();
            });
            _contentStack.Children.Add(drawerBtn);

            if (_showMore)
            {
                StackPanel advStack = new StackPanel();
                ExternalMonitor advMon = _ctrl.FindMonitor(_ctrl.SelectedAdvancedKey);
                if (advMon == null && _ctrl.ExternalMonitors.Count > 0) advMon = _ctrl.ExternalMonitors[0];

                List<ExternalMonitor> ddcMons = new List<ExternalMonitor>();
                foreach (ExternalMonitor m in _ctrl.ExternalMonitors) { if (m.IsDdc) ddcMons.Add(m); }
                if (ddcMons.Count >= 2)
                {
                    WrapPanel picker = new WrapPanel { Margin = new Thickness(0, 0, 0, 8) };
                    foreach (ExternalMonitor dm in ddcMons)
                    {
                        ExternalMonitor target = dm;
                        Button pb = MakePillButton(target.Name, advMon != null && advMon.Key == target.Key, th, delegate
                        {
                            _ctrl.SelectedAdvancedKey = target.Key;
                            RebuildUI();
                        });
                        pb.Margin = new Thickness(0, 0, 5, 4);
                        picker.Children.Add(pb);
                    }
                    advStack.Children.Add(picker);
                }

                if (advMon != null && advMon.IsDdc && advMon.SupportsContrast)
                {
                    ExternalMonitor target = advMon;
                    CapsuleSlider ctSlider = null;
                    ctSlider = new CapsuleSlider("\uE793", 0, 100, target.Contrast, Loc.Format("contrast.value", target.Contrast), false, th, delegate(double v)
                    {
                        int iv = (int)Math.Round(v);
                        ctSlider.UpdateValue(iv, Loc.Format("contrast.value", iv));
                        _ctrl.SetExternalContrast(target.Key, iv);
                    });
                    ctSlider.Margin = new Thickness(0, 0, 0, 8);
                    advStack.Children.Add(ctSlider);
                }

                string dimText = _ctrl.ExtraDim > 0.01 ? Loc.Format("dimmer.on", (int)Math.Round(_ctrl.ExtraDim * 100)) : Loc.Get("dimmer.off");
                CapsuleSlider dimSlider = null;
                dimSlider = new CapsuleSlider("\uE708", 0, 0.55, _ctrl.ExtraDim, dimText, true, th, delegate(double v)
                {
                    dimSlider.UpdateValue(v, v > 0.01 ? Loc.Format("dimmer.on", (int)Math.Round(v * 100)) : Loc.Get("dimmer.off"));
                    _ctrl.SetExtraDim(v);
                });
                dimSlider.Margin = new Thickness(0, 0, 0, 8);
                advStack.Children.Add(dimSlider);

                if (advMon != null && advMon.IsDdc && advMon.Inputs.Count > 0)
                {
                    ExternalMonitor target = advMon;
                    DockPanel inputRow = new DockPanel { Margin = new Thickness(0, 0, 0, 8) };
                    TextBlock inLbl = new TextBlock
                    {
                        Text = Loc.Get("input.label"),
                        FontFamily = new FontFamily("Segoe UI"),
                        FontSize = 11,
                        Foreground = new SolidColorBrush(th.TextSecondary),
                        VerticalAlignment = VerticalAlignment.Center,
                        Margin = new Thickness(0, 0, 10, 0)
                    };
                    DockPanel.SetDock(inLbl, Dock.Left);
                    inputRow.Children.Add(inLbl);

                    Grid segGrid = new Grid();
                    for (int i = 0; i < target.Inputs.Count; i++)
                    {
                        segGrid.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
                        InputSourceItem sItem = target.Inputs[i];
                        Button ib = MakeSegmentButton(sItem.Label, target.ActiveInput == sItem.Code, th, delegate { _ctrl.SetInputSource(target.Key, sItem); });
                        Grid.SetColumn(ib, i);
                        segGrid.Children.Add(ib);
                    }
                    Border segTrack = new Border
                    {
                        CornerRadius = new CornerRadius(8),
                        Padding = new Thickness(2),
                        Background = new SolidColorBrush(th.TrackBg),
                        BorderBrush = new SolidColorBrush(th.CardBorder),
                        BorderThickness = new Thickness(0.6),
                        Child = segGrid
                    };
                    inputRow.Children.Add(segTrack);
                    advStack.Children.Add(inputRow);
                }

                CheckBox loginCb = new CheckBox
                {
                    Content = Loc.Get("launch.at.login"),
                    IsChecked = _ctrl.LaunchAtLogin,
                    Foreground = new SolidColorBrush(th.TextPrimary),
                    FontFamily = new FontFamily("Segoe UI"),
                    FontSize = 11.5,
                    Margin = new Thickness(2, 2, 0, 6)
                };
                loginCb.Checked += delegate { _ctrl.SetLaunchAtLogin(true); };
                loginCb.Unchecked += delegate { _ctrl.SetLaunchAtLogin(false); };
                advStack.Children.Add(loginCb);

                // Quiet GitHub Releases Update Row
                DockPanel updRow = new DockPanel { Margin = new Thickness(2, 2, 0, 6) };
                if (!string.IsNullOrEmpty(_ctrl.AvailableUpdateTag))
                {
                    Button dlBtn = MakePillButton("\u2191 " + Loc.Format("update.download", _ctrl.AvailableUpdateTag), true, th, delegate { _ctrl.OpenUpdateUrl(); });
                    dlBtn.ToolTip = Loc.Format("update.available.help", _ctrl.AvailableUpdateTag);
                    DockPanel.SetDock(dlBtn, Dock.Right);
                    updRow.Children.Add(dlBtn);
                }
                else
                {
                    Button chkBtn = MakePillButton(Loc.Get("update.check"), false, th, delegate { _ctrl.CheckForUpdates(true); });
                    chkBtn.IsEnabled = (_ctrl.UpdateStatus != "checking");
                    if (!chkBtn.IsEnabled) chkBtn.Opacity = 0.55;
                    DockPanel.SetDock(chkBtn, Dock.Right);
                    updRow.Children.Add(chkBtn);
                }
                StackPanel updLeft = new StackPanel { Orientation = Orientation.Horizontal, VerticalAlignment = VerticalAlignment.Center };
                updLeft.Children.Add(new TextBlock
                {
                    Text = Loc.Get("update.label"),
                    FontFamily = new FontFamily("Segoe UI"),
                    FontSize = 11.5,
                    Foreground = new SolidColorBrush(th.TextPrimary),
                    VerticalAlignment = VerticalAlignment.Center
                });
                if (_ctrl.UpdateStatus == "checking" || _ctrl.UpdateStatus == "uptodate" || _ctrl.UpdateStatus == "failed")
                {
                    string stKey = _ctrl.UpdateStatus == "checking" ? "update.checking"
                        : (_ctrl.UpdateStatus == "uptodate" ? "update.uptodate" : "update.failed");
                    Color stColor = _ctrl.UpdateStatus == "uptodate"
                        ? (th.IsDark ? Color.FromRgb(71, 209, 122) : Color.FromRgb(41, 173, 92))
                        : th.TextSecondary;
                    updLeft.Children.Add(new TextBlock
                    {
                        Text = Loc.Get(stKey),
                        FontFamily = new FontFamily("Segoe UI"),
                        FontSize = 10,
                        Foreground = new SolidColorBrush(stColor),
                        VerticalAlignment = VerticalAlignment.Center,
                        Margin = new Thickness(6, 1, 0, 0)
                    });
                }
                updRow.Children.Add(updLeft);
                advStack.Children.Add(updRow);

                TextBlock hint = new TextBlock
                {
                    Text = _ctrl.CanBlackoutBuiltIn ? Loc.Get("hint.gestures") : Loc.Get("hint.gestures.single"),
                    FontFamily = new FontFamily("Segoe UI"),
                    FontSize = 10,
                    Foreground = new SolidColorBrush(th.TextTertiary),
                    Margin = new Thickness(2, 2, 0, 0)
                };
                advStack.Children.Add(hint);

                Border advCard = MakeCard(advStack, th);
                advCard.Margin = new Thickness(0, 8, 0, 0);
                _contentStack.Children.Add(advCard);
            }
        }

        private static Border MakeCard(UIElement child, SystemTheme th)
        {
            Border b = new Border();
            b.CornerRadius = new CornerRadius(12);
            b.Padding = new Thickness(11);
            b.Margin = new Thickness(0, 0, 0, 9);
            b.Background = new SolidColorBrush(th.CardBg);
            b.BorderBrush = new SolidColorBrush(th.CardBorder);
            b.BorderThickness = new Thickness(0.8);
            b.Child = child;
            return b;
        }

        private static Button MakeFlatButton(UIElement visual, Action onClick)
        {
            Button btn = new Button();
            btn.Content = visual;
            btn.BorderThickness = new Thickness(0);
            btn.Background = Brushes.Transparent;
            btn.Padding = new Thickness(0);
            btn.Cursor = Cursors.Hand;
            ControlTemplate tpl = new ControlTemplate(typeof(Button));
            FrameworkElementFactory cp = new FrameworkElementFactory(typeof(ContentPresenter));
            tpl.VisualTree = cp;
            btn.Template = tpl;
            btn.Click += delegate { if (onClick != null) onClick(); };
            return btn;
        }

        private static Button MakeIconCircleBtn(string glyph, string tooltip, SystemTheme th, Action onClick)
        {
            Border b = new Border
            {
                Width = 24,
                Height = 24,
                CornerRadius = new CornerRadius(6),
                Background = Brushes.Transparent
            };
            b.Child = new TextBlock
            {
                Text = glyph,
                FontFamily = new FontFamily("Segoe MDL2 Assets"),
                FontSize = 11.5,
                Foreground = new SolidColorBrush(th.TextSecondary),
                HorizontalAlignment = HorizontalAlignment.Center,
                VerticalAlignment = VerticalAlignment.Center
            };
            Button btn = MakeFlatButton(b, onClick);
            btn.ToolTip = tooltip;
            return btn;
        }

        private static Button MakeSegmentButton(string text, bool active, SystemTheme th, Action onClick)
        {
            Border b = new Border
            {
                CornerRadius = new CornerRadius(6),
                Padding = new Thickness(4, 4, 4, 4),
                Background = new SolidColorBrush(active ? th.SegmentThumb : Colors.Transparent),
                BorderBrush = new SolidColorBrush(active ? th.CardBorder : Colors.Transparent),
                BorderThickness = new Thickness(0.6)
            };
            b.Child = new TextBlock
            {
                Text = text,
                FontFamily = new FontFamily(active ? "Segoe UI Semibold" : "Segoe UI"),
                FontSize = 10.5,
                HorizontalAlignment = HorizontalAlignment.Center,
                Foreground = new SolidColorBrush(active ? th.TextPrimary : th.TextSecondary)
            };
            return MakeFlatButton(b, onClick);
        }

        private static Button MakePillButton(string text, bool active, SystemTheme th, Action onClick)
        {
            Border b = new Border
            {
                CornerRadius = new CornerRadius(6),
                Padding = new Thickness(8, 3.5, 8, 3.5),
                Background = new SolidColorBrush(active ? Color.FromArgb(44, th.Accent.R, th.Accent.G, th.Accent.B) : th.PillBg),
                BorderBrush = new SolidColorBrush(active ? Color.FromArgb(110, th.Accent.R, th.Accent.G, th.Accent.B) : Colors.Transparent),
                BorderThickness = new Thickness(0.6)
            };
            b.Child = new TextBlock
            {
                Text = text,
                FontFamily = new FontFamily("Segoe UI Semibold"),
                FontSize = 10,
                Foreground = new SolidColorBrush(active ? th.Accent : th.TextSecondary)
            };
            return MakeFlatButton(b, onClick);
        }

        private static Button MakeSceneChip(string glyph, string label, bool active, SystemTheme th, Action onClick)
        {
            Border b = new Border
            {
                CornerRadius = new CornerRadius(8),
                Padding = new Thickness(4, 8, 4, 8),
                Background = new SolidColorBrush(active ? th.SegmentThumb : Colors.Transparent),
                BorderBrush = new SolidColorBrush(active ? th.CardBorder : Colors.Transparent),
                BorderThickness = new Thickness(0.6)
            };
            StackPanel sp = new StackPanel { HorizontalAlignment = HorizontalAlignment.Center };
            sp.Children.Add(new TextBlock
            {
                Text = glyph,
                FontFamily = new FontFamily("Segoe MDL2 Assets"),
                FontSize = 13,
                Foreground = new SolidColorBrush(active ? th.Accent : th.TextSecondary),
                HorizontalAlignment = HorizontalAlignment.Center
            });
            sp.Children.Add(new TextBlock
            {
                Text = label,
                FontFamily = new FontFamily(active ? "Segoe UI Semibold" : "Segoe UI"),
                FontSize = 10.5,
                Foreground = new SolidColorBrush(active ? th.TextPrimary : th.TextSecondary),
                HorizontalAlignment = HorizontalAlignment.Center,
                Margin = new Thickness(0, 4, 0, 0)
            });
            b.Child = sp;
            return MakeFlatButton(b, onClick);
        }

        private static Button MakeQuickPill(string glyph, string label, bool active, SystemTheme th, Action onClick)
        {
            Border b = new Border
            {
                CornerRadius = new CornerRadius(12),
                Padding = new Thickness(8, 7, 8, 7),
                Background = new SolidColorBrush(active ? th.CardActiveBg : th.CardBg),
                BorderBrush = new SolidColorBrush(th.CardBorder),
                BorderThickness = new Thickness(0.8)
            };
            StackPanel sp = new StackPanel { Orientation = Orientation.Horizontal, VerticalAlignment = VerticalAlignment.Center };
            Border badge = new Border
            {
                Width = 22,
                Height = 22,
                CornerRadius = new CornerRadius(11),
                Background = new SolidColorBrush(active ? th.Accent : th.PillBg),
                Margin = new Thickness(0, 0, 7, 0)
            };
            badge.Child = new TextBlock
            {
                Text = glyph,
                FontFamily = new FontFamily("Segoe MDL2 Assets"),
                FontSize = 10,
                Foreground = new SolidColorBrush(active ? Colors.White : th.TextSecondary),
                HorizontalAlignment = HorizontalAlignment.Center,
                VerticalAlignment = VerticalAlignment.Center
            };
            sp.Children.Add(badge);
            sp.Children.Add(new TextBlock
            {
                Text = label,
                FontFamily = new FontFamily(active ? "Segoe UI Semibold" : "Segoe UI"),
                FontSize = 11,
                Foreground = new SolidColorBrush(active ? th.TextPrimary : th.TextSecondary),
                VerticalAlignment = VerticalAlignment.Center
            });
            b.Child = sp;
            return MakeFlatButton(b, onClick);
        }

        private static Button MakeDrawerToggle(string label, bool expanded, SystemTheme th, Action onClick)
        {
            Border b = new Border
            {
                CornerRadius = new CornerRadius(8),
                Padding = new Thickness(8, 6, 8, 6),
                Background = Brushes.Transparent
            };
            DockPanel dp = new DockPanel();
            TextBlock chev = new TextBlock
            {
                Text = expanded ? "\uE70E" : "\uE70D",
                FontFamily = new FontFamily("Segoe MDL2 Assets"),
                FontSize = 9.5,
                Foreground = new SolidColorBrush(th.TextSecondary),
                VerticalAlignment = VerticalAlignment.Center
            };
            DockPanel.SetDock(chev, Dock.Right);
            dp.Children.Add(chev);
            dp.Children.Add(new TextBlock
            {
                Text = label,
                FontFamily = new FontFamily("Segoe UI"),
                FontSize = 10.5,
                Foreground = new SolidColorBrush(th.TextSecondary),
                VerticalAlignment = VerticalAlignment.Center
            });
            b.Child = dp;
            return MakeFlatButton(b, onClick);
        }
    }

    // =========================================================================
    // 11. Hidden Global HotKey Listener + Tray Host + Single-Instance App Entry
    // =========================================================================
    internal sealed class HotKeyMessageWindow : Window
    {
        private readonly VesperController _ctrl;
        private HwndSource _source;

        public HotKeyMessageWindow(VesperController ctrl)
        {
            _ctrl = ctrl;
            Width = 0;
            Height = 0;
            WindowStyle = WindowStyle.None;
            ShowInTaskbar = false;
            ShowActivated = false;
            Left = -32000;
            Top = -32000;
            SourceInitialized += OnSourceInit;
        }

        private void OnSourceInit(object sender, EventArgs e)
        {
            IntPtr hwnd = new WindowInteropHelper(this).Handle;
            _source = HwndSource.FromHwnd(hwnd);
            if (_source != null) _source.AddHook(WndProc);
            uint mods = NativeWin32.MOD_CONTROL | NativeWin32.MOD_ALT;
            NativeWin32.RegisterHotKey(hwnd, 1, mods, NativeWin32.VK_UP);
            NativeWin32.RegisterHotKey(hwnd, 2, mods, NativeWin32.VK_DOWN);
            NativeWin32.RegisterHotKey(hwnd, 3, mods, NativeWin32.VK_B);
        }

        private IntPtr WndProc(IntPtr hwnd, int msg, IntPtr wParam, IntPtr lParam, ref bool handled)
        {
            if (msg == NativeWin32.WM_HOTKEY)
            {
                int id = wParam.ToInt32();
                if (id == 1) _ctrl.StepBrightness(10);
                else if (id == 2) _ctrl.StepBrightness(-10);
                else if (id == 3) _ctrl.ToggleBuiltInBlackout();
                handled = true;
            }
            return IntPtr.Zero;
        }

        public void UnregisterAll()
        {
            IntPtr hwnd = new WindowInteropHelper(this).Handle;
            if (hwnd != IntPtr.Zero)
            {
                NativeWin32.UnregisterHotKey(hwnd, 1);
                NativeWin32.UnregisterHotKey(hwnd, 2);
                NativeWin32.UnregisterHotKey(hwnd, 3);
            }
            if (_source != null) _source.RemoveHook(WndProc);
        }
    }

    internal static class Program
    {
        private static Mutex _singleInstanceMutex;

        [STAThread]
        public static void Main()
        {
            bool createdNew;
            _singleInstanceMutex = new Mutex(true, @"Global\VesperWindowsSingleInstance", out createdNew);
            if (!createdNew) return;

            NativeWin32.EnablePerMonitorDpi();

            Application app = new Application();
            app.ShutdownMode = ShutdownMode.OnExplicitShutdown;

            VesperController ctrl = new VesperController();
            PopoverWindow popover = new PopoverWindow(ctrl);
            HotKeyMessageWindow hkWin = new HotKeyMessageWindow(ctrl);
            hkWin.Show();
            hkWin.Hide();

            WinForms.NotifyIcon tray = new WinForms.NotifyIcon();
            tray.Text = "Vesper";
            tray.Visible = true;
            try
            {
                string exePath = Assembly.GetExecutingAssembly().Location;
                tray.Icon = Drawing.Icon.ExtractAssociatedIcon(exePath);
            }
            catch
            {
                tray.Icon = Drawing.SystemIcons.Application;
            }

            WinForms.ContextMenuStrip menu = new WinForms.ContextMenuStrip();
            menu.Items.Add(Loc.Get("tray.open"), null, delegate { popover.ShowNearTray(); });
            menu.Items.Add(Loc.Get("tray.blackout"), null, delegate { ctrl.ToggleBuiltInBlackout(); });
            menu.Items.Add(Loc.Get("tray.refresh"), null, delegate { ctrl.RefreshDisplays(true); });
            menu.Items.Add(new WinForms.ToolStripSeparator());
            menu.Items.Add(Loc.Get("tray.quit"), null, delegate { app.Shutdown(); });
            tray.ContextMenuStrip = menu;

            tray.MouseClick += delegate(object s, WinForms.MouseEventArgs e)
            {
                if (e.Button == WinForms.MouseButtons.Left)
                {
                    if (popover.IsVisible)
                    {
                        popover.Hide();
                    }
                    else if ((DateTime.UtcNow - popover.LastDeactivatedAt).TotalMilliseconds < 250)
                    {
                        return;
                    }
                    else
                    {
                        popover.ShowNearTray();
                    }
                }
            };

            UserPreferenceChangedEventHandler themeHandler = delegate
            {
                app.Dispatcher.BeginInvoke(new Action(delegate
                {
                    ctrl.Theme = SystemTheme.ReadCurrent();
                    if (popover.IsVisible) popover.RebuildUI();
                }));
            };
            SystemEvents.UserPreferenceChanged += themeHandler;

            EventHandler displayHandler = delegate
            {
                app.Dispatcher.BeginInvoke(new Action(delegate
                {
                    ctrl.RefreshDisplays(true);
                }));
            };
            SystemEvents.DisplaySettingsChanged += displayHandler;

            PowerModeChangedEventHandler powerHandler = delegate(object s, PowerModeChangedEventArgs e)
            {
                if (e.Mode == PowerModes.Resume)
                {
                    app.Dispatcher.BeginInvoke(new Action(delegate
                    {
                        DispatcherTimer t1 = new DispatcherTimer { Interval = TimeSpan.FromSeconds(2.5) };
                        t1.Tick += delegate { t1.Stop(); ctrl.ReconcileAfterWake(); };
                        t1.Start();
                        DispatcherTimer t2 = new DispatcherTimer { Interval = TimeSpan.FromSeconds(5.5) };
                        t2.Tick += delegate { t2.Stop(); ctrl.ReconcileAfterWake(); };
                        t2.Start();
                    }));
                }
            };
            SystemEvents.PowerModeChanged += powerHandler;

            app.Exit += delegate
            {
                SystemEvents.UserPreferenceChanged -= themeHandler;
                SystemEvents.DisplaySettingsChanged -= displayHandler;
                SystemEvents.PowerModeChanged -= powerHandler;
                tray.Visible = false;
                tray.Dispose();
                hkWin.UnregisterAll();
                hkWin.Close();
                ctrl.Cleanup();
                _singleInstanceMutex.ReleaseMutex();
                _singleInstanceMutex.Dispose();
            };

            app.Run();
        }
    }
}
