# Windows 7 SP1 Privacy Lockdown & Optimization Script (v5)

A lightweight, safe batch script designed to remove telemetry, disable unnecessary background services, and permanently hide Windows Update on **Windows 7 SP1 x64**—while keeping standard built-in apps, offline games, and core system stability intact.

Ideal for legacy laptops and HDD-based setups where background tracking and update processes cause disk bottlenecks and micro-stutters.

## Key Features

* **Built-in Safety Net:** Automatically creates a System Restore point, backs up registry branches (`Policies`, `Services`), and saves a copy of your `hosts` file before applying tweaks. Logs all actions to `privacy_log.txt`.
* **Telemetry & GWX Removal:** Uninstalls known Windows 7 tracking and "Get Windows 10" updates (`KB3035583`, `KB2952664`, `KB3068708`, `KB3022345`, etc.) and disables diagnostic services (`DiagTrack`, `WerSvc`, `PcaSvc`).
* **Registry & Task Cleanup:** Disables CEIP, Application Experience, and error reporting scheduled tasks, and blocks `CompatTelRunner.exe` via registry policies.
* **Network & Firewall Blocking:** Blocks Microsoft telemetry domains in the `hosts` file, adds Windows Firewall outbound block rules, and disables legacy IPv6 transition tunnels (`Teredo`, `6to4`, `ISATAP`).
* **Safe Service Optimization:** Disables non-essential services (HomeGroup, Remote Registry, Tablet PC input, Smart Cards, Windows Media Center) without breaking audio, networking, or built-in offline games.
* **Windows Update Lockdown:** Disables `wuauserv`, sets `BITS` to manual, disables update tasks, and hides Windows Update from the Control Panel.

## Important Before Running

1. **Install Drivers & Updates First:** Since this script permanently disables Windows Update, install all hardware drivers, SHA-2 updates, root certificates, and Visual C++ / .NET runtimes **before** running it.
2. **Run as Administrator:** Right-click the `.bat` file and select **Run as administrator**.
3. **Optional End Prompts:**
   * **Disable connectivity probe (`msftncsi.com`):** Press **N** to avoid a false yellow "no internet" warning icon in the system tray.
   * **Switch NTP to `pool.ntp.org`:** Press **Y** for reliable time synchronization.

## Usage

1. Download the `.bat` file from this repository (click the file → **Download raw file**).
2. Right-click the downloaded file and select **Run as administrator**.
3. Follow the `[Y/N]` prompts and reboot your PC when finished.

## Compatibility

* **OS:** Windows 7 SP1 (x64)
* **Dependencies:** None (uses native Windows command-line tools)
