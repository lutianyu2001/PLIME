# windows/test/type-demo.ps1: types pinyin into Notepad through Weasel and takes screenshots, to show the installed
# input method working. Run in the logged-in desktop session (desktop-run.sh).
# It gives up when someone used the keyboard or mouse in the last minute. Weasel stays the active input method.
# Writes into -Out: type.log, <n>-typed.png (the candidate window) and <n>-committed.png (after Space) per input,
# and with -Menu first 0-schema-menu.png, Rime's schema menu (F4), 0-switches.png, its switches unfolded, and
# 0-switch-notice.png, Weasel's notice when Ctrl+Shift+3 toggles the punctuation. -Toggle sends the given keys once
# before the inputs (SendKeys notation: "^+4" is Ctrl+Shift+4, which turns 简/繁) and takes 0-toggled.png. -Commit
# names the key that ends each input: SPACE (the default), ENTER, CTRL-ENTER, or SHIFT, the left Shift pressed and
# released alone, which SendKeys cannot send (Rime then switches to English letters, so the input is followed by
# Shift once more, back to Chinese). Names, not SendKeys notation, since desktop-run.sh passes the arguments inside
# single quotes and PowerShell reads a bare {ENTER} as a script block.
param([string]$Out = "$env:USERPROFILE\plime-demo", [string[]]$Keys = @("woxianghepengyouyiqiquchifan"),
      [int]$PaceMs = 120, [switch]$Menu, [string]$Toggle, [ValidateSet("SPACE", "ENTER", "CTRL-ENTER", "SHIFT")][string]$Commit = "SPACE")
$ErrorActionPreference = 'Stop'
New-Item -ItemType Directory -Force $Out | Out-Null
$log = Join-Path $Out "type.log"
Add-Type -AssemblyName System.Windows.Forms, System.Drawing, Microsoft.VisualBasic
Add-Type @"
using System; using System.Runtime.InteropServices;
public static class U {
  [StructLayout(LayoutKind.Sequential)] public struct LII { public uint cbSize; public uint dwTime; }
  [DllImport("user32.dll")] public static extern bool GetLastInputInfo(ref LII p);
  [DllImport("user32.dll")] public static extern bool SetProcessDPIAware();
  [DllImport("user32.dll")] public static extern void keybd_event(byte vk, byte scan, uint flags, UIntPtr extra);
  public static void Shift() { keybd_event(0xA0, 0x2A, 0, UIntPtr.Zero); System.Threading.Thread.Sleep(60);
    keybd_event(0xA0, 0x2A, 2, UIntPtr.Zero); }
  public static uint IdleMs() { var l = new LII(); l.cbSize = 8; GetLastInputInfo(ref l); return (uint)Environment.TickCount - l.dwTime; }
}
"@
[U]::SetProcessDPIAware() | Out-Null
"start $(Get-Date -Format HH:mm:ss), idle $([U]::IdleMs()) ms" | Set-Content $log
if ([U]::IdleMs() -lt 60000) { "someone is using the machine: not typing" | Add-Content $log; exit 3 }

function Shot($name) {
  $b = [System.Windows.Forms.Screen]::PrimaryScreen.Bounds
  $bmp = New-Object System.Drawing.Bitmap $b.Width, $b.Height
  $g = [System.Drawing.Graphics]::FromImage($bmp); $g.CopyFromScreen($b.Location, [System.Drawing.Point]::Empty, $b.Size)
  $bmp.Save((Join-Path $Out "$name.png"), [System.Drawing.Imaging.ImageFormat]::Png); $g.Dispose(); $bmp.Dispose()
}

# Weasel's input profile (zh-CN), made the active input method of the session through TSF, as Win+Space would
$tsf = @"
using System; using System.Runtime.InteropServices;
[ComImport, Guid("71C6E74C-0F28-11D8-A82A-00065B84435C"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
public interface ITfInputProcessorProfileMgr {
  void ActivateProfile(uint type, ushort langid, ref Guid clsid, ref Guid profile, IntPtr hkl, uint flags);
  void DeactivateProfile(uint type, ushort langid, ref Guid clsid, ref Guid profile, IntPtr hkl, uint flags);
  void GetProfile(uint type, ushort langid, ref Guid clsid, ref Guid profile, IntPtr hkl, IntPtr p);
  void EnumProfiles(ushort langid, out IntPtr e);
  void ReleaseInputProcessor(ref Guid clsid, uint flags);
  void RegisterProfile(); void UnregisterProfile();
  void GetActiveProfile(ref Guid catid, out TF_INPUTPROCESSORPROFILE p);
}
[StructLayout(LayoutKind.Sequential)] public struct TF_INPUTPROCESSORPROFILE {
  public uint dwProfileType; public ushort langid; public Guid clsid; public Guid guidProfile; public Guid catid;
  public IntPtr hklSubstitute; public uint dwCaps; public IntPtr hkl; public uint dwFlags; }
public static class Tsf {
  static ITfInputProcessorProfileMgr M() { return (ITfInputProcessorProfileMgr)Activator.CreateInstance(Type.GetTypeFromCLSID(new Guid("33C53A50-F456-4884-B049-85FD643ECFED"))); }
  public static void Activate(string clsid, string profile) { var c = new Guid(clsid); var p = new Guid(profile);
    M().ActivateProfile(1, 0x0804, ref c, ref p, IntPtr.Zero, 0x20000000); } // TF_IPPMF_FORSESSION
  public static string Active() { var cat = new Guid("34745C63-B2F0-4784-8B67-5E12C8701A31"); TF_INPUTPROCESSORPROFILE p;
    M().GetActiveProfile(ref cat, out p); return p.langid.ToString("x4") + " " + p.clsid.ToString("B"); } // keyboard category
}
"@
Add-Type $tsf
$weasel = "{A3F4CDED-B1E9-41EE-9CA6-7B4D0DE6CB0A}"
"active input method before: $([Tsf]::Active())" | Add-Content $log
try {
  $p = Start-Process notepad -PassThru; Start-Sleep 3
  [Microsoft.VisualBasic.Interaction]::AppActivate($p.Id); Start-Sleep 1
  [Tsf]::Activate($weasel, "{3D02CAB6-2B8E-4781-BA20-1C9267529467}"); Start-Sleep 1
  "active input method: $([Tsf]::Active())" | Add-Content $log
  if ($Menu) {
    # Rime's schema menu (F4): it names the schema
    [System.Windows.Forms.SendKeys]::SendWait("{F4}"); Start-Sleep -Milliseconds 1500; Shot "0-schema-menu"
    # its second item, the folded switches, unfolds them
    [System.Windows.Forms.SendKeys]::SendWait("2"); Start-Sleep -Milliseconds 1500; Shot "0-switches"
    [System.Windows.Forms.SendKeys]::SendWait("{ESC}"); Start-Sleep -Milliseconds 500
    # Weasel's notice of a switch toggled by its key (Ctrl+Shift+3, punctuation), then the switch back
    [System.Windows.Forms.SendKeys]::SendWait("^+3"); Start-Sleep -Milliseconds 300; Shot "0-switch-notice"
    Start-Sleep -Milliseconds 1500; [System.Windows.Forms.SendKeys]::SendWait("^+3"); Start-Sleep -Milliseconds 1500
  }
  if ($Toggle) {
    [System.Windows.Forms.SendKeys]::SendWait($Toggle); Start-Sleep -Milliseconds 300; Shot "0-toggled"
    Start-Sleep -Milliseconds 1500; "toggled $Toggle" | Add-Content $log
  }
  $n = 0
  foreach ($k in $Keys) {
    $n++
    foreach ($c in $k.ToCharArray()) { [System.Windows.Forms.SendKeys]::SendWait([string]$c); Start-Sleep -Milliseconds $PaceMs }
    Start-Sleep -Milliseconds 1500; Shot "$n-typed"
    if ($Commit -eq "SHIFT") { [U]::Shift(); Start-Sleep -Milliseconds 800; Shot "$n-shifted"; [U]::Shift() }
    else { [System.Windows.Forms.SendKeys]::SendWait(@{ "SPACE" = " "; "ENTER" = "{ENTER}"; "CTRL-ENTER" = "^{ENTER}" }[$Commit]) }
    Start-Sleep -Milliseconds 800
    [System.Windows.Forms.SendKeys]::SendWait("{ENTER}"); Start-Sleep -Milliseconds 500; Shot "$n-committed"
    "typed $k $(Get-Date -Format HH:mm:ss)" | Add-Content $log
  }
  Stop-Process -Id $p.Id -Force
} catch { "error: $_" | Add-Content $log; throw }
finally { "end $(Get-Date -Format HH:mm:ss)" | Add-Content $log }
