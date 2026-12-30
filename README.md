# 🧹 KernelSweep System Service

**KernelSweep** is an ultra-lightweight, native Windows background service written **100% in pure x86/x64 Assembly (NASM)** with zero external dependencies. Designed specifically for low-storage devices (such as 32 GB eMMC laptops and compact VMs), it automatically performs deep system cleanup cycles every 15 minutes while running silently as `NT AUTHORITY\SYSTEM`.

## ✨ Key Features
* **100% Pure Assembly (NASM):** Compiled directly with NASM and GoLink into native Win32 binaries (`< 10 KB` footprint, near-zero RAM/CPU usage).
* **Safe Two-Phase Cleanup Engine:** Scans target directories recursively into a dynamic heap-allocated linked list (`LIFO` order) *before* deleting files and empty subdirectories.
* **Dynamic System Drive Detection:** Automatically queries `%SystemDrive%` at startup (`C:`, `D:`, `E:`, etc.), ensuring compatibility across custom Windows installations.
* **Windows Update Safe-Guard:** Checks `HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\WindowsUpdate\Auto Update\RebootRequired` before touching `SoftwareDistribution\Download`.
* **Anti-Cheat & Secure Boot Friendly:** Runs as a native `SERVICE_WIN32_OWN_PROCESS` under `LocalSystem`—no `testsigning` mode required and fully compatible with Secure Boot and modern anti-cheat engines.
* **Dual Architecture Support:** Native 64-bit (`x64`) and 32-bit (`x86`) builds packaged into standard Windows Installer (`.msi`) packages.

## 🎯 What It Cleans (Every 15 Minutes)
1. `%SystemDrive%\Windows\Temp` *(recursive)*
2. `%SystemDrive%\Users\<AllUsers>\AppData\Local\Temp` *(recursive)*
3. `%SystemDrive%\Windows\Prefetch` *(recursive)*
4. `%SystemDrive%\Users\<AllUsers>\AppData\Local\Microsoft\Windows\Explorer` *(`thumbcache_*` and `iconcache_*` only)*
5. `%SystemDrive%\Windows\SoftwareDistribution\Download` *(recursive, skipped when a system reboot is pending)*

## 📦 Installation & Uninstallation
Download `KernelSweep-x64.msi` (64-bit) or `KernelSweep-x86.msi` (32-bit) from **Releases**, double-click to install, or uninstall anytime from **Settings → Apps**.

## 🛠️ Building from Source
1. Install [NASM](https://nasm.us), [GoLink](http://godevtool.com), and [WiX Toolset v7](https://wixtoolset.org).
2. Run `wix extension add -g WixToolset.UI.wixext` once.
3. Run `build_service64.bat`, `build_service32.bat`, and `build_wix.bat`.

## 📄 License
MIT License — see `LICENSE`.
