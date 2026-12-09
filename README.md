# Wajeeha USB Forensic Tools

A lightweight Windows GUI utility (PowerShell + WinForms) for cleaning up and
protecting USB flash drives from the classic "shortcut virus" / autorun-style
malware - the kind that hides your real files and drops a malicious
`autorun.inf` + hidden `.exe` on every drive you plug in.

<img width="714" height="696" alt="image" src="https://github.com/user-attachments/assets/ee08168d-994b-44b2-bef6-20ef157b18cc" />


![platform](https://img.shields.io/badge/platform-Windows-blue)
![powershell](https://img.shields.io/badge/PowerShell-5.1%2B-5391FE)
![license](https://img.shields.io/badge/license-MIT-green)

## Features

- **Auto-detects USB drives** - removable drives show up in a dropdown
  automatically, refreshing live as you plug/unplug (no manual typing of
  drive letters).
- **Disable / Restore AutoPlay & Autorun** - one click to turn off Windows
  AutoPlay and Autorun system-wide (the #1 way these viruses spread), and
  another to restore the Windows defaults.
- **Un-hide files (`attrib` fix)** - runs the classic
  `attrib -h -r -s /s /d <drive>\*.*` fix to restore files a virus hid with
  hidden/system/read-only attributes.
- **Scan for virus artifacts** - checks the drive for `autorun.inf` and any
  hidden `.exe/.vbs/.bat/.lnk/.scr/.cmd` files, lists what it finds, and asks
  before deleting anything.
- **USB write-protection toggle** - flips the Windows `WriteProtect` policy so
  removable drives mount read-only, stopping further infection while you
  clean them.
- **Enable/disable USB mass storage** - can fully block new USB storage
  devices from mounting at the OS level (with a confirmation prompt, since
  it's a blunt, system-wide tool).
- **Safe Eject** for the selected drive.
- **Activity log** with a "Save Log" button for keeping a record of what was
  done.

## Screenshot

*(add a screenshot of the GUI here once you've taken one)*

## Requirements

- Windows 10 or 11
- Windows PowerShell 5.1 (included with Windows - no install needed)
- Administrator rights (required for the registry/policy changes; the tool
  will prompt for elevation automatically)

## Getting started

### Option A - just run it (no build step)

1. Download `WajeehaUSBForensicTools.ps1` and `RunWajeehaUSBForensicTools.bat`
   and keep them in the **same folder**.
2. Double-click `RunWajeehaUSBForensicTools.bat`.
3. Approve the UAC (Administrator) prompt.

### Option B - build a standalone .exe (recommended for sharing)

If you want a normal double-click app with **no console/black window** and no
need to explain PowerShell to anyone:

1. Make sure `WajeehaUSBForensicTools.ps1` and `Build-Exe.bat` are in the same
   folder.
2. Double-click `Build-Exe.bat` **once**. It will:
   - install the free, open-source [`ps2exe`](https://www.powershellgallery.com/packages/ps2exe)
     PowerShell module (needs internet access the first time only), and
   - compile `WajeehaUSBForensicTools.ps1` into `WajeehaUSBForensicTools.exe`.
3. From then on, just share/double-click **`WajeehaUSBForensicTools.exe`**.
   It asks for Administrator automatically (UAC) and opens straight into the
   GUI - no console window, no extra files needed.

You only need to re-run `Build-Exe.bat` if you change the `.ps1` source and
want to refresh the `.exe`.

## How to use it

1. Plug in the USB drive you want to clean/protect.
2. Pick it from the **USB Drive** dropdown (it auto-detects; hit **Refresh**
   if it doesn't appear right away).
3. Click **Disable AutoPlay / Autorun** once per PC (system-wide setting - you
   don't need to repeat this for every drive).
4. Click **Run attrib -h -r -s /s /d** to un-hide any files the virus hid.
5. Click **Scan for autorun.inf + hidden suspicious files** to find and
   optionally delete leftover virus files.
6. Optionally use **Write-Protect USB** while cleaning, and **Safe Eject**
   when you're done.

## Notes & caveats

- Write-protection and USB-storage policy changes are system-wide Windows
  policies, not per-drive - they may need a drive replug or a reboot to take
  full effect (standard Windows behavior, not a bug here).
- This tool helps with the common "shortcut virus" / autorun family of
  infections. It is **not** a substitute for a real antivirus/anti-malware
  scanner - use both together.
- Always keep a backup of anything important before bulk-deleting files
  found by the scanner.

## Project structure

```
WajeehaUSBForensicTools.ps1     Main PowerShell + WinForms GUI source
RunWajeehaUSBForensicTools.bat  Elevated launcher for running the .ps1 directly
Build-Exe.bat                  One-click builder: compiles the .ps1 into a
                                console-free, self-elevating .exe
README.md                      This file
```

## License

MIT - see [LICENSE](LICENSE). Feel free to fork, modify, and reuse.

## Disclaimer

Provided as-is, with no warranty. Changing AutoPlay/Autorun, write-protection,
and USB-storage policies affects how Windows handles removable media
system-wide. Review what each button does (above) before using it on a
machine you don't fully control.
