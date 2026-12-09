#Requires -Version 5.0
<#
    Wajeeha USB Forensic Tools
    ---------------------------
    A PowerShell + WinForms GUI utility to help clean and protect USB
    flash drives from autorun-style viruses (the classic "shortcut virus"
    that hides your real files and drops a malicious autorun.inf + exe).

    Features:
      1. Auto-detects removable (USB) drives and lists them in a dropdown,
         with a manual Refresh button and an auto-refresh timer.
      2. Disable / Restore Windows AutoPlay & Autorun (system-wide).
      3. Un-hide files on a USB drive (the classic attrib -h -r -s /s /d fix).
      4. Scan a drive for autorun.inf + suspicious hidden EXE/VBS/BAT/LNK
         files and optionally quarantine/delete them.
      5. Toggle USB write-protection (read-only mode) to stop a drive
         from being infected further.
      6. Enable / Disable USB mass storage at the OS level (blocks new
         USB storage devices from mounting at all).
      7. Safely eject the selected drive.
      8. Activity log panel + "Save Log" button.

    Run this via the included RunWajeehaUSBForensicTools.bat launcher,
    which elevates to Administrator automatically (required for the
    registry / policy changes).
#>

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing

# ---------------------------------------------------------------------------
# Admin check (registry edits need elevation). The .bat launcher already
# elevates, but we double-check here in case the .ps1 is run directly.
# ---------------------------------------------------------------------------
function Test-IsAdmin {
    $id = [Security.Principal.WindowsIdentity]::GetCurrent()
    $p  = New-Object Security.Principal.WindowsPrincipal($id)
    return $p.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

if (-not (Test-IsAdmin)) {
    [System.Windows.Forms.MessageBox]::Show(
        "This tool needs to run as Administrator (to change AutoPlay/USB policies).`nPlease run RunWajeehaUSBForensicTools.bat instead, or right-click this script and 'Run as administrator'.",
        "Wajeeha USB Forensic Tools", "OK", "Warning") | Out-Null
    Start-Process powershell -Verb RunAs -ArgumentList "-NoProfile -ExecutionPolicy Bypass -File `"$PSCommandPath`""
    exit
}

# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------

function Get-UsbDrives {
    # DriveType 2 = Removable disk (covers virtually all USB flash drives)
    Get-CimInstance -ClassName Win32_LogicalDisk -Filter "DriveType=2" | ForEach-Object {
        $label = if ($_.VolumeName) { $_.VolumeName } else { "(No Label)" }
        $sizeGB = if ($_.Size) { [math]::Round($_.Size / 1GB, 2) } else { 0 }
        [PSCustomObject]@{
            Letter  = $_.DeviceID        # e.g. "E:"
            Display = "$($_.DeviceID)  [$label]  $sizeGB GB"
        }
    }
}

function Write-Log {
    param([string]$msg, [string]$color = "Black")
    $timestamp = Get-Date -Format "HH:mm:ss"
    $txtLog.SelectionStart = $txtLog.TextLength
    $txtLog.SelectionColor = [System.Drawing.Color]::$color
    $txtLog.AppendText("[$timestamp] $msg`r`n")
    $txtLog.ScrollToCaret()
}

function Invoke-Safely {
    # Wraps a button action so any unexpected error (missing function, COM
    # failure, etc.) is caught and shown in the Activity Log instead of
    # crashing out to a raw PowerShell console error.
    param([scriptblock]$Action, [string]$ActionName = "Action")
    try {
        & $Action
    } catch {
        Write-Log "$ActionName failed unexpectedly: $($_.Exception.Message)" "Red"
    }
}

function Get-SelectedDrive {
    if ($cmbDrives.SelectedItem -eq $null) {
        Write-Log "No USB drive selected." "Red"
        return $null
    }
    return ($cmbDrives.SelectedItem.ToString().Split(":")[0]) + ":"
}

function Refresh-Drives {
    $prevSelection = $null
    if ($cmbDrives.SelectedItem) { $prevSelection = $cmbDrives.SelectedItem.ToString() }

    $drives = @(Get-UsbDrives)
    $cmbDrives.Items.Clear()
    foreach ($d in $drives) { [void]$cmbDrives.Items.Add($d.Display) }

    if ($drives.Count -eq 0) {
        $lblStatus.Text = "No USB drives detected."
        $lblStatus.ForeColor = [System.Drawing.Color]::DarkRed
    } else {
        $lblStatus.Text = "$($drives.Count) USB drive(s) detected."
        $lblStatus.ForeColor = [System.Drawing.Color]::DarkGreen
        if ($prevSelection -and $cmbDrives.Items.Contains($prevSelection)) {
            $cmbDrives.SelectedItem = $prevSelection
        } else {
            $cmbDrives.SelectedIndex = 0
        }
    }
}

# ---------------------------------------------------------------------------
# Core actions
# ---------------------------------------------------------------------------

function Disable-AutoplayAutorun {
    try {
        $expPath = "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Explorer"
        if (-not (Test-Path $expPath)) { New-Item -Path $expPath -Force | Out-Null }
        Set-ItemProperty -Path $expPath -Name "NoDriveTypeAutoRun" -Value 0xFF -Type DWord
        Set-ItemProperty -Path $expPath -Name "NoAutorun" -Value 1 -Type DWord

        $expPathCU = "HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Explorer"
        if (-not (Test-Path $expPathCU)) { New-Item -Path $expPathCU -Force | Out-Null }
        Set-ItemProperty -Path $expPathCU -Name "NoDriveTypeAutoRun" -Value 0xFF -Type DWord

        $cdromPath = "HKLM:\SYSTEM\CurrentControlSet\Services\Cdrom"
        if (Test-Path $cdromPath) {
            Set-ItemProperty -Path $cdromPath -Name "AutoRun" -Value 0 -Type DWord
        }
        Write-Log "AutoPlay and Autorun DISABLED system-wide (all drive types)." "DarkGreen"
    } catch {
        Write-Log "Failed to disable AutoPlay: $($_.Exception.Message)" "Red"
    }
}

function Enable-AutoplayAutorun {
    try {
        $expPath = "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Explorer"
        if (Test-Path $expPath) {
            Set-ItemProperty -Path $expPath -Name "NoDriveTypeAutoRun" -Value 0x91 -Type DWord
            Set-ItemProperty -Path $expPath -Name "NoAutorun" -Value 0 -Type DWord
        }
        $expPathCU = "HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Explorer"
        if (Test-Path $expPathCU) {
            Set-ItemProperty -Path $expPathCU -Name "NoDriveTypeAutoRun" -Value 0x91 -Type DWord
        }
        $cdromPath = "HKLM:\SYSTEM\CurrentControlSet\Services\Cdrom"
        if (Test-Path $cdromPath) {
            Set-ItemProperty -Path $cdromPath -Name "AutoRun" -Value 1 -Type DWord
        }
        Write-Log "AutoPlay and Autorun RESTORED to Windows defaults." "DarkGreen"
    } catch {
        Write-Log "Failed to restore AutoPlay: $($_.Exception.Message)" "Red"
    }
}

function Invoke-UnhideFiles {
    param($drive)
    if (-not $drive) { return }
    try {
        Write-Log "Running: attrib -h -r -s /s /d $drive\*.*"
        $psi = Start-Process -FilePath "attrib.exe" -ArgumentList "-h -r -s /s /d `"$drive\*.*`"" -Wait -PassThru -WindowStyle Hidden
        # Also clear attributes on the root folder itself
        Start-Process -FilePath "attrib.exe" -ArgumentList "-h -r -s `"$drive\`"" -Wait -WindowStyle Hidden
        if ($psi.ExitCode -eq 0) {
            Write-Log "Un-hide complete on $drive - hidden/system/read-only attributes cleared." "DarkGreen"
        } else {
            Write-Log "attrib finished with exit code $($psi.ExitCode) on $drive." "DarkOrange"
        }
    } catch {
        Write-Log "Un-hide failed: $($_.Exception.Message)" "Red"
    }
}

function Invoke-ScanSuspicious {
    param($drive)
    if (-not $drive) { return }
    Write-Log "Scanning $drive for autorun.inf and suspicious hidden files..."
    $found = @()

    $autorun = Join-Path $drive "autorun.inf"
    if (Test-Path $autorun) {
        $found += $autorun
        Write-Log "FOUND: $autorun (classic autorun-virus marker)" "Red"
    }

    try {
        $suspects = Get-ChildItem -Path $drive -Force -ErrorAction SilentlyContinue |
            Where-Object {
                (-not $_.PSIsContainer) -and
                ($_.Attributes -match "Hidden|System") -and
                ($_.Extension -match "\.exe$|\.vbs$|\.bat$|\.lnk$|\.scr$|\.cmd$")
            }
        foreach ($s in $suspects) {
            $found += $s.FullName
            Write-Log "FOUND (hidden+suspicious): $($s.FullName)" "Red"
        }
    } catch {
        Write-Log "Scan error: $($_.Exception.Message)" "Red"
    }

    if ($found.Count -eq 0) {
        Write-Log "No obvious autorun-virus artifacts found on $drive." "DarkGreen"
        return
    }

    $msg = "Found $($found.Count) suspicious item(s):`n`n" + ($found -join "`n") + "`n`nDelete them now?"
    $result = [System.Windows.Forms.MessageBox]::Show($msg, "Suspicious files found", "YesNo", "Warning")
    if ($result -eq "Yes") {
        foreach ($f in $found) {
            try {
                Remove-Item -Path $f -Force -ErrorAction Stop
                Write-Log "Deleted: $f" "DarkGreen"
            } catch {
                Write-Log "Could not delete $f : $($_.Exception.Message)" "Red"
            }
        }
    } else {
        Write-Log "User chose not to delete the flagged items." "DarkOrange"
    }
}

function Set-UsbWriteProtect {
    param([bool]$enable)
    try {
        $path = "HKLM:\SYSTEM\CurrentControlSet\Control\StorageDevicePolicies"
        if (-not (Test-Path $path)) { New-Item -Path $path -Force | Out-Null }
        Set-ItemProperty -Path $path -Name "WriteProtect" -Value ([int]$enable) -Type DWord
        if ($enable) {
            Write-Log "USB WRITE-PROTECTION ENABLED - all removable drives are now read-only. Replug the USB drive." "DarkGreen"
        } else {
            Write-Log "USB write-protection DISABLED - removable drives are writable again. Replug the USB drive." "DarkGreen"
        }
    } catch {
        Write-Log "Failed to change write-protection: $($_.Exception.Message)" "Red"
    }
}

function Set-UsbStorageEnabled {
    param([bool]$enable)
    try {
        $path = "HKLM:\SYSTEM\CurrentControlSet\Services\USBSTOR"
        $val = if ($enable) { 3 } else { 4 }   # 3 = Start on demand, 4 = Disabled
        Set-ItemProperty -Path $path -Name "Start" -Value $val -Type DWord
        if ($enable) {
            Write-Log "USB mass storage ENABLED. (A reboot or USB replug may be needed.)" "DarkGreen"
        } else {
            Write-Log "USB mass storage DISABLED at the OS level - no new USB drives can mount. (A reboot may be needed.)" "DarkGreen"
        }
    } catch {
        Write-Log "Failed to change USB storage policy: $($_.Exception.Message)" "Red"
    }
}

function Invoke-SafeEject {
    param($drive)
    if (-not $drive) { return }
    try {
        $shell = New-Object -ComObject Shell.Application
        $ns = $shell.Namespace(17)  # 17 = My Computer
        $item = $ns.ParseName($drive)
        if ($item) {
            $item.InvokeVerb("Eject")
            Write-Log "Eject command sent for $drive. Wait for the 'safe to remove' notice before unplugging." "DarkGreen"
        } else {
            Write-Log "Could not locate $drive to eject." "Red"
        }
    } catch {
        Write-Log "Eject failed: $($_.Exception.Message)" "Red"
    }
}

# ---------------------------------------------------------------------------
# Startup self-check: confirm every core function actually loaded. If this
# fires, it means the running .ps1 file is damaged/truncated or is not the
# file you think it is - it is NOT a sign of a bug in the logic below.
# ---------------------------------------------------------------------------
$requiredFunctions = @(
    "Get-UsbDrives","Refresh-Drives","Disable-AutoplayAutorun","Enable-AutoplayAutorun",
    "Invoke-UnhideFiles","Invoke-ScanSuspicious","Set-UsbWriteProtect",
    "Set-UsbStorageEnabled","Invoke-SafeEject"
)
$missing = $requiredFunctions | Where-Object { -not (Get-Command $_ -ErrorAction SilentlyContinue) }
if ($missing.Count -gt 0) {
    [System.Windows.Forms.MessageBox]::Show(
        "This script file failed to load correctly - the following function(s) are missing:`n`n" +
        ($missing -join "`n") +
        "`n`nThis means the .ps1 file on disk is an old, incomplete, or corrupted copy.`n" +
        "Please delete it from Downloads completely and save the file again from the chat.`n`nFile in use:`n$PSCommandPath",
        "Wajeeha USB Forensic Tools - Startup Check Failed", "OK", "Error") | Out-Null
    exit
}

# ---------------------------------------------------------------------------
# GUI layout
# ---------------------------------------------------------------------------

$form = New-Object System.Windows.Forms.Form
$form.Text = "Wajeeha USB Forensic Tools (v2.0)"
$form.ClientSize = New-Object System.Drawing.Size(700, 660)
$form.StartPosition = "CenterScreen"
$form.FormBorderStyle = "FixedDialog"
$form.MaximizeBox = $false
$form.Font = New-Object System.Drawing.Font("Segoe UI", 9)

$lblTitle = New-Object System.Windows.Forms.Label
$lblTitle.Text = "Wajeeha USB Forensic Tools"
$lblTitle.Font = New-Object System.Drawing.Font("Segoe UI", 14, [System.Drawing.FontStyle]::Bold)
$lblTitle.AutoSize = $true
$lblTitle.Location = New-Object System.Drawing.Point(20, 15)
$form.Controls.Add($lblTitle)

# --- Drive selection group ---
$grpDrive = New-Object System.Windows.Forms.GroupBox
$grpDrive.Text = "USB Drive"
$grpDrive.Location = New-Object System.Drawing.Point(20, 55)
$grpDrive.Size = New-Object System.Drawing.Size(660, 80)
$form.Controls.Add($grpDrive)

$cmbDrives = New-Object System.Windows.Forms.ComboBox
$cmbDrives.Location = New-Object System.Drawing.Point(15, 30)
$cmbDrives.Size = New-Object System.Drawing.Size(370, 25)
$cmbDrives.DropDownStyle = "DropDownList"
$grpDrive.Controls.Add($cmbDrives)

$btnRefresh = New-Object System.Windows.Forms.Button
$btnRefresh.Text = "Refresh"
$btnRefresh.Location = New-Object System.Drawing.Point(400, 29)
$btnRefresh.Size = New-Object System.Drawing.Size(100, 27)
$grpDrive.Controls.Add($btnRefresh)

$btnEject = New-Object System.Windows.Forms.Button
$btnEject.Text = "Safe Eject"
$btnEject.Location = New-Object System.Drawing.Point(515, 29)
$btnEject.Size = New-Object System.Drawing.Size(130, 27)
$btnEject.Enabled = $false
$grpDrive.Controls.Add($btnEject)

$lblStatus = New-Object System.Windows.Forms.Label
$lblStatus.Text = "Detecting USB drives..."
$lblStatus.AutoSize = $true
$lblStatus.Location = New-Object System.Drawing.Point(15, 58)
$grpDrive.Controls.Add($lblStatus)

# --- Autorun / AutoPlay group ---
$grpAuto = New-Object System.Windows.Forms.GroupBox
$grpAuto.Text = "Step 1: AutoPlay / Autorun Protection (system-wide)"
$grpAuto.Location = New-Object System.Drawing.Point(20, 145)
$grpAuto.Size = New-Object System.Drawing.Size(660, 70)
$form.Controls.Add($grpAuto)

$btnDisableAutoplay = New-Object System.Windows.Forms.Button
$btnDisableAutoplay.Text = "Disable AutoPlay / Autorun"
$btnDisableAutoplay.Location = New-Object System.Drawing.Point(15, 28)
$btnDisableAutoplay.Size = New-Object System.Drawing.Size(300, 30)
$grpAuto.Controls.Add($btnDisableAutoplay)

$btnEnableAutoplay = New-Object System.Windows.Forms.Button
$btnEnableAutoplay.Text = "Restore Default AutoPlay"
$btnEnableAutoplay.Location = New-Object System.Drawing.Point(330, 28)
$btnEnableAutoplay.Size = New-Object System.Drawing.Size(300, 30)
$grpAuto.Controls.Add($btnEnableAutoplay)

# --- Attrib / unhide group ---
$grpAttrib = New-Object System.Windows.Forms.GroupBox
$grpAttrib.Text = "Step 2: Un-hide Files on Selected Drive (attrib fix)"
$grpAttrib.Location = New-Object System.Drawing.Point(20, 225)
$grpAttrib.Size = New-Object System.Drawing.Size(660, 70)
$form.Controls.Add($grpAttrib)

$btnUnhide = New-Object System.Windows.Forms.Button
$btnUnhide.Text = "Run attrib -h -r -s /s /d  (unhide all files)"
$btnUnhide.Location = New-Object System.Drawing.Point(15, 28)
$btnUnhide.Size = New-Object System.Drawing.Size(630, 30)
$grpAttrib.Controls.Add($btnUnhide)

# --- Scan group ---
$grpScan = New-Object System.Windows.Forms.GroupBox
$grpScan.Text = "Step 3: Scan Drive for Virus Artifacts"
$grpScan.Location = New-Object System.Drawing.Point(20, 305)
$grpScan.Size = New-Object System.Drawing.Size(660, 70)
$form.Controls.Add($grpScan)

$btnScan = New-Object System.Windows.Forms.Button
$btnScan.Text = "Scan for autorun.inf + hidden suspicious EXE/VBS/BAT/LNK"
$btnScan.Location = New-Object System.Drawing.Point(15, 28)
$btnScan.Size = New-Object System.Drawing.Size(630, 30)
$grpScan.Controls.Add($btnScan)

# --- Extra protection group ---
$grpProtect = New-Object System.Windows.Forms.GroupBox
$grpProtect.Text = "Extra USB Protection Tools"
$grpProtect.Location = New-Object System.Drawing.Point(20, 385)
$grpProtect.Size = New-Object System.Drawing.Size(660, 100)
$form.Controls.Add($grpProtect)

$btnWPOn = New-Object System.Windows.Forms.Button
$btnWPOn.Text = "Write-Protect USB (Read-Only)"
$btnWPOn.Location = New-Object System.Drawing.Point(15, 25)
$btnWPOn.Size = New-Object System.Drawing.Size(300, 30)
$grpProtect.Controls.Add($btnWPOn)

$btnWPOff = New-Object System.Windows.Forms.Button
$btnWPOff.Text = "Remove Write-Protection"
$btnWPOff.Location = New-Object System.Drawing.Point(330, 25)
$btnWPOff.Size = New-Object System.Drawing.Size(300, 30)
$grpProtect.Controls.Add($btnWPOff)

$btnUSBOff = New-Object System.Windows.Forms.Button
$btnUSBOff.Text = "Disable USB Storage (block new drives)"
$btnUSBOff.Location = New-Object System.Drawing.Point(15, 60)
$btnUSBOff.Size = New-Object System.Drawing.Size(300, 30)
$grpProtect.Controls.Add($btnUSBOff)

$btnUSBOn = New-Object System.Windows.Forms.Button
$btnUSBOn.Text = "Enable USB Storage"
$btnUSBOn.Location = New-Object System.Drawing.Point(330, 60)
$btnUSBOn.Size = New-Object System.Drawing.Size(300, 30)
$grpProtect.Controls.Add($btnUSBOn)

# --- Log panel ---
$lblLog = New-Object System.Windows.Forms.Label
$lblLog.Text = "Activity Log:"
$lblLog.AutoSize = $true
$lblLog.Location = New-Object System.Drawing.Point(20, 495)
$form.Controls.Add($lblLog)

$txtLog = New-Object System.Windows.Forms.RichTextBox
$txtLog.Location = New-Object System.Drawing.Point(20, 515)
$txtLog.Size = New-Object System.Drawing.Size(575, 95)
$txtLog.ReadOnly = $true
$txtLog.BackColor = [System.Drawing.Color]::White
$txtLog.Font = New-Object System.Drawing.Font("Consolas", 8.5)
$form.Controls.Add($txtLog)

$btnSaveLog = New-Object System.Windows.Forms.Button
$btnSaveLog.Text = "Save Log"
$btnSaveLog.Location = New-Object System.Drawing.Point(605, 515)
$btnSaveLog.Size = New-Object System.Drawing.Size(75, 95)
$form.Controls.Add($btnSaveLog)

# ---------------------------------------------------------------------------
# Event wiring
# ---------------------------------------------------------------------------

$btnRefresh.Add_Click({ Invoke-Safely -ActionName "Refresh" -Action { Refresh-Drives } })

$cmbDrives.Add_SelectedIndexChanged({
    $btnEject.Enabled = ($cmbDrives.SelectedItem -ne $null)
})

$btnDisableAutoplay.Add_Click({ Invoke-Safely -ActionName "Disable AutoPlay" -Action { Disable-AutoplayAutorun } })
$btnEnableAutoplay.Add_Click({ Invoke-Safely -ActionName "Restore AutoPlay" -Action { Enable-AutoplayAutorun } })

$btnUnhide.Add_Click({
    Invoke-Safely -ActionName "Un-hide files" -Action {
        $d = Get-SelectedDrive
        if ($d) { Invoke-UnhideFiles -drive $d }
    }
})

$btnScan.Add_Click({
    Invoke-Safely -ActionName "Scan" -Action {
        $d = Get-SelectedDrive
        if ($d) { Invoke-ScanSuspicious -drive $d }
    }
})

$btnWPOn.Add_Click({ Invoke-Safely -ActionName "Write-protect on" -Action { Set-UsbWriteProtect -enable $true } })
$btnWPOff.Add_Click({ Invoke-Safely -ActionName "Write-protect off" -Action { Set-UsbWriteProtect -enable $false } })
$btnUSBOff.Add_Click({
    Invoke-Safely -ActionName "Disable USB storage" -Action {
        $r = [System.Windows.Forms.MessageBox]::Show(
            "This blocks ALL new USB storage devices (not just the selected one) until re-enabled. Continue?",
            "Confirm", "YesNo", "Warning")
        if ($r -eq "Yes") { Set-UsbStorageEnabled -enable $false }
    }
})
$btnUSBOn.Add_Click({ Invoke-Safely -ActionName "Enable USB storage" -Action { Set-UsbStorageEnabled -enable $true } })

$btnEject.Add_Click({
    Invoke-Safely -ActionName "Eject" -Action {
        $d = Get-SelectedDrive
        if ($d) { Invoke-SafeEject -drive $d }
    }
})

$btnSaveLog.Add_Click({
    $sfd = New-Object System.Windows.Forms.SaveFileDialog
    $sfd.Filter = "Text file (*.txt)|*.txt"
    $sfd.FileName = "WajeehaUSBForensicTools-Log-$(Get-Date -Format yyyyMMdd-HHmmss).txt"
    if ($sfd.ShowDialog() -eq "OK") {
        [System.IO.File]::WriteAllText($sfd.FileName, $txtLog.Text)
        Write-Log "Log saved to $($sfd.FileName)" "DarkGreen"
    }
})

# Auto-refresh the USB drive list every 3 seconds so plug/unplug is detected live
$timer = New-Object System.Windows.Forms.Timer
$timer.Interval = 3000
$timer.Add_Tick({ Refresh-Drives })
$timer.Start()

$form.Add_Shown({
    Write-Log "Wajeeha USB Forensic Tools v2.0 started. Running as Administrator: $(Test-IsAdmin)" "Black"
    Write-Log "Script file in use: $PSCommandPath" "Black"
    Refresh-Drives
})

[System.Windows.Forms.Application]::EnableVisualStyles()
[void]$form.ShowDialog()
$timer.Stop()
