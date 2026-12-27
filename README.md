<p align="center">
  <img src="assets/icon.png" width="96" height="96" alt="Vesper Icon" />
</p>

<h1 align="center">Vesper</h1>

<p align="center">
  <strong>Native, lightweight display controller for macOS &amp; Windows.</strong><br/>
  Hardware DDC/CI brightness &amp; contrast, multi-monitor sync, dynamic HiDPI scaling, Sunset auto-dim, and Apple Control Center aesthetics.<br/>
  <sub>原生轻量级跨平台显示器控制工具 · 支持硬件 DDC/CI、多屏实时联动、动态 HiDPI 缩放、日落护眼与系统原生主题/语言跟随</sub>
</p>

<p align="center">
  <a href="https://github.com/ashenray/Vesper/releases/latest"><img src="https://img.shields.io/github/v/release/ashenray/Vesper?style=flat-square" alt="Latest Release" /></a>
  <img src="https://img.shields.io/badge/macOS-12%2B%20(Universal)-000000?style=flat-square&logo=apple" alt="macOS 12+ Universal" />
  <img src="https://img.shields.io/badge/Windows-10%20%2F%2011-0078D4?style=flat-square&logo=windows" alt="Windows 10/11" />
  <a href="LICENSE"><img src="https://img.shields.io/github/license/ashenray/Vesper?style=flat-square" alt="MIT License" /></a>
</p>

---

## Preview / 界面预览

| Dark Mode (EN) | Light Mode (EN) | Multi-Display (5K + 4K + MacBook Pro) | Dark Mode (简体中文) |
| :---: | :---: | :---: | :---: |
| <img src="assets/preview-dark.png" width="210" alt="Dark Mode" /> | <img src="assets/preview-light.png" width="210" alt="Light Mode" /> | <img src="assets/preview-dual-dark.png" width="210" alt="Multi-Display" /> | <img src="assets/preview-zh-dark.png" width="210" alt="Chinese Dark Mode" /> |

---

## Features / 核心特性

- **True Hardware Control across Any Display / 全类型显示器自动识别**
  - **Apple Silicon (`arm64`) & Intel (`x86_64`)**: Hardware DDC/CI via `IOAVService` (M1–M4) and `IOI2CInterface` (Intel Mac), with automatic `maxVal` scaling (`0–100`, `0–255`, `0–65535`).
  - **Native Apple Displays**: Auto-detects `DisplayServices` for Apple Studio Display, Pro Display XDR, and LG UltraFine 4K/5K (`Native` badge).
  - **Windows 10 / 11**: Hardware DDC/CI via Win32 `dxva2.dll` + WMI laptop panel brightness (`WmiMonitorBrightnessMethods`).
  - **Software Dimmer Fallback (`Soft`)**: Automatically falls back to a per-monitor click-through software dimmer on TVs, projectors, or non-DDC ports.
- **Dynamic MCCS Input Switching / 动态输入源探测 (`0xF3`)**: Reads monitor MCCS capabilities to show each monitor's actual physical inputs (`USB-C`, `DP 1/2`, `HDMI 1/2`, etc.).
- **Dynamic HiDPI Scaling (macOS) / 动态 HiDPI 分辨率一键切换**: Automatically discovers the best HiDPI presets for 4K, 5K, 2K, 21:9 ultrawides, portrait monitors, and notched MacBooks while preserving 120Hz/144Hz refresh rates.
- **Multi-Screen Sync & Sunset Auto-Dim / 多屏联动 & 日落自动护眼**: Bidirectional brightness sync across built-in and multiple external displays, plus a smooth dusk curve (`16:30 → 20:30`).
- **One-Click Laptop Blackout & Keep Awake / 一键熄灭副屏 & 防休眠**: Safely blacks out your built-in display while docked (automatically disabled when unplugged so you can never black out your only screen).
- **Native System Theme & Localization / 原生跟随系统外观与语言**: Automatically adapts to Light/Dark Mode, System Accent Color, and system language (**English**, **简体中文**, **繁體中文**).
- **Silent Update Notifications / 无打扰版本更新提示**: Checks GitHub Releases at most once every 24 hours with zero popups, surfacing a subtle header badge (`↑ vX.Y.Z`) only when a newer release is available.
- **Zero Dependencies & Tiny Footprint / 零第三方依赖**：Built purely on native system frameworks (`~0.1%` idle CPU).

---

## Download & Install / 下载安装

Download the latest binaries from [**GitHub Releases**](https://github.com/ashenray/Vesper/releases/latest):

### macOS (Apple Silicon & Intel, macOS 12+)
- **Homebrew (Recommended / 推荐，一行安装且自动跳过未签名弹窗)**:
  ```zsh
  brew install --cask --no-quarantine ashenray/tap/vesper
  ```
- **Manual Download**: Open `Vesper-v*-macOS-Universal.dmg` from [**GitHub Releases**](https://github.com/ashenray/Vesper/releases/latest) and drag **Vesper.app** into **Applications**.
- **First launch (manual DMG — macOS 15+ Gatekeeper)**:
  - **GUI**: Click **Done** on the Gatekeeper dialog → open **System Settings → Privacy & Security** → scroll to the bottom and click **Open Anyway** (**系统设置 → 隐私与安全性 → 仍要打开**).
  - **Terminal** (fastest):
    ```zsh
    xattr -cr /Applications/Vesper.app
    ```

### Windows 10 / 11 (`Vesper-Windows-x64.exe`)
- Download and run `Vesper-Windows-x64.exe` directly — no installer or runtime needed.
- Alternatively, download `Vesper-Windows/` and double-click **`Build-Vesper.bat`** to compile `Vesper.exe` offline in ~2 seconds using Windows's built-in `.NET Framework 4.x` compiler (`csc.exe`).
- Ensure **DDC/CI** is enabled in your external monitor's on-screen menu (OSD).

---

## Shortcuts & Gestures / 快捷操作

| Action | macOS | Windows |
| :--- | :--- | :--- |
| Open Control Center | Left-click menu bar icon | Left-click system tray icon |
| Quick Brightness | Scroll over menu bar icon / `⌃⌥↑` `⌃⌥↓` | `Ctrl+Alt+Up` / `Ctrl+Alt+Down` |
| Toggle Laptop Blackout | Right-click icon / `⌃⌥B` | Tray menu / `Ctrl+Alt+B` |

---

## Build from Source / 从源码编译

### macOS (Universal Binary `arm64` + `x86_64`)
Requires Xcode Command Line Tools (`xcode-select --install`):
```zsh
./build.sh
```

### Windows 10 / 11
No SDK or Visual Studio required — just run:
```bat
cd Vesper-Windows
Build-Vesper.bat
```

---

## License

[MIT](LICENSE) © 2026 [ashenray](https://github.com/ashenray)
