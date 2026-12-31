# Contributing to Vesper

Contributions, bug reports, and external monitor compatibility notes are welcome!

## Reporting Issues & Monitor Compatibility

- **Bug reports:** Use the [Bug Report](https://github.com/ashenray/Vesper/issues/new?template=bug_report.yml) template and include your macOS/Windows version, Mac chip (Apple Silicon or Intel), and monitor model + cable type (USB-C / DisplayPort / HDMI).
- **Questions & Monitor DDC reports:** Use [GitHub Discussions](https://github.com/ashenray/Vesper/discussions).

## Building Locally

### macOS (Apple Silicon & Intel Universal, macOS 12+)
Requires Xcode Command Line Tools (`xcode-select --install`):
```zsh
./build.sh
```

### Windows 10 / 11
Double-click `Vesper-Windows\Build-Vesper.bat` (compiles offline with Windows's built-in `.NET Framework 4.x csc.exe`, zero SDK required).

## Design Principles

1. **Zero sensitive permissions:** Do not introduce features that require Camera, Screen Recording, or Accessibility permissions.
2. **Zero third-party dependencies:** Keep both macOS (Swift / SwiftUI / AppKit / IOKit) and Windows (single-file C# WPF / Win32) builds dependency-free.
3. **Localization parity:** Keep `Resources/en.lproj`, `Resources/zh-Hans.lproj`, and `Resources/zh-Hant.lproj` keys in sync.
4. **Verify before opening a PR:** Run `./build.sh` and `plutil -lint Info.plist Resources/*/Localizable.strings` locally; CI checks both macOS and Windows builds automatically on every pull request.
