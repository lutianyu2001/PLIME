# windows/test/ui-demo.ps1: runs the installer as a user would, clicking through with the keyboard, and takes a
# screenshot of each page. Run it elevated in the desktop session (desktop-run.sh, RUNLEVEL Highest: then no UAC
# prompt, and its keys reach the elevated installer). It gives up when the keyboard
# or mouse was used in the last minute.
# -Confirm: the installer is expected to ask about an existing configuration after the model page.
# Writes into -Out: ui.log and 1-model.png, 2-confirm.png (with -Confirm), 3-progress.png, 4-finish.png.
param([Parameter(Mandatory)][string]$Installer, [string]$Out = "$env:USERPROFILE\plime-ui", [switch]$Confirm)
$ErrorActionPreference = 'Stop'
New-Item -ItemType Directory -Force $Out | Out-Null
$log = Join-Path $Out "ui.log"
Add-Type -AssemblyName System.Windows.Forms, System.Drawing, Microsoft.VisualBasic
Add-Type @"
using System; using System.Runtime.InteropServices;
public static class U {
  [StructLayout(LayoutKind.Sequential)] public struct LII { public uint cbSize; public uint dwTime; }
  [DllImport("user32.dll")] public static extern bool GetLastInputInfo(ref LII p);
  [DllImport("user32.dll")] public static extern bool SetProcessDPIAware();
  public static uint IdleMs() { var l = new LII(); l.cbSize = 8; GetLastInputInfo(ref l); return (uint)Environment.TickCount - l.dwTime; }
}
"@
[U]::SetProcessDPIAware() | Out-Null
"start $(Get-Date -Format HH:mm:ss), idle $([U]::IdleMs()) ms" | Set-Content $log
if ([U]::IdleMs() -lt 60000) { "someone is using the machine: not running" | Add-Content $log; exit 3 }

function Shot($name) {
  $b = [System.Windows.Forms.Screen]::PrimaryScreen.Bounds
  $bmp = New-Object System.Drawing.Bitmap $b.Width, $b.Height
  $g = [System.Drawing.Graphics]::FromImage($bmp); $g.CopyFromScreen($b.Location, [System.Drawing.Point]::Empty, $b.Size)
  $bmp.Save((Join-Path $Out "$name.png"), [System.Drawing.Imaging.ImageFormat]::Png); $g.Dispose(); $bmp.Dispose()
}
function Key($k) { [System.Windows.Forms.SendKeys]::SendWait($k) }

$p = Start-Process $Installer -PassThru
Start-Sleep 4
[Microsoft.VisualBasic.Interaction]::AppActivate($p.Id); Start-Sleep 1
Shot "1-model"; "model page $(Get-Date -Format HH:mm:ss)" | Add-Content $log
Key "{ENTER}"; Start-Sleep 2
if ($Confirm) {
  Shot "2-confirm"; "confirm box $(Get-Date -Format HH:mm:ss)" | Add-Content $log
  Key "{ENTER}"; Start-Sleep 1
}
Start-Sleep 5; Shot "3-progress"
$t0 = Get-Date
# the finish page: the installer's window title stays, so wait for the log's last line
while (((Get-Date) - $t0).TotalSeconds -lt 180) {
  $l = Get-Content "$env:TEMP\plime-install.log" -Tail 1 -ErrorAction SilentlyContinue
  if ($l -like "done *") { break }
  Start-Sleep 1
}
Start-Sleep 2
[Microsoft.VisualBasic.Interaction]::AppActivate($p.Id); Start-Sleep 1
Shot "4-finish"; "finish page $(Get-Date -Format HH:mm:ss)" | Add-Content $log
Key "{ENTER}"
$p.WaitForExit(30000) | Out-Null
"installer exit code $($p.ExitCode) $(Get-Date -Format HH:mm:ss)" | Add-Content $log
