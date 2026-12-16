# Fightcade Input Overlay portable launcher v1.0.0 (Windows PowerShell 5.1)
# No executable patches, process injection, keyboard hooks, or background service.
# Opens the stock Lua dialog with its Alt+L shortcut and uses its normal controls.
# Viewer sessions are checked by command-line mode and the standalone Lua guard.
# This script never writes to the Fightcade installation.
param([switch]$SelfTest)
$ErrorActionPreference = 'Stop'
$version = '1.0.0'
$marker = '[Input Overlay 1.0.0]'
$scriptPath = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot 'Input-Overlay.lua'))
Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing

Add-Type -TypeDefinition @'
using System;
using System.Text;
using System.Collections.Generic;
using System.Runtime.InteropServices;
public static class FightcadeOverlayUI {
    public const int PathId=20368, RunId=20366, StopId=20367, ConsoleId=20369;
    const uint WM_SYSKEYDOWN=0x0104, WM_SYSKEYUP=0x0105, WM_SETTEXT=0x000C, WM_GETTEXT=0x000D, WM_COMMAND=0x0111;
    const uint SMTO_ABORTIFHUNG=0x0002; const uint GW_OWNER=4;
    delegate bool EnumProc(IntPtr hwnd, IntPtr state);
    [DllImport("user32.dll")] static extern bool EnumWindows(EnumProc callback, IntPtr state);
    [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr hwnd, out uint pid);
    [DllImport("user32.dll", CharSet=CharSet.Unicode)] static extern int GetClassName(IntPtr hwnd, StringBuilder text, int max);
    [DllImport("user32.dll", CharSet=CharSet.Unicode)] static extern int GetWindowText(IntPtr hwnd, StringBuilder text, int max);
    [DllImport("user32.dll")] static extern IntPtr GetWindow(IntPtr hwnd, uint command);
    [DllImport("user32.dll", EntryPoint="GetDlgItem")] static extern IntPtr NativeGetDlgItem(IntPtr parent, int id);
    [DllImport("user32.dll")] static extern bool EnumChildWindows(IntPtr parent, EnumProc callback, IntPtr state);
    [DllImport("user32.dll")] static extern int GetDlgCtrlID(IntPtr hwnd);
    [DllImport("user32.dll")] static extern IntPtr GetParent(IntPtr hwnd);
    [DllImport("user32.dll", EntryPoint="GetWindowLongW")] static extern int GetWindowLong(IntPtr hwnd,int index);
    [DllImport("user32.dll")] public static extern bool IsWindow(IntPtr hwnd);
    [DllImport("user32.dll")] public static extern bool IsWindowEnabled(IntPtr hwnd);
    [DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr hwnd);
    [DllImport("user32.dll")] static extern bool IsIconic(IntPtr hwnd);
    [DllImport("user32.dll")] static extern bool ShowWindowAsync(IntPtr hwnd, int show);
    [DllImport("user32.dll")] static extern bool SetForegroundWindow(IntPtr hwnd);
    [DllImport("user32.dll", SetLastError=true)] static extern bool PostMessage(IntPtr hwnd, uint msg, IntPtr wp, IntPtr lp);
    [DllImport("user32.dll", EntryPoint="SendMessageTimeoutW", CharSet=CharSet.Unicode, SetLastError=true)]
    static extern IntPtr SendText(IntPtr hwnd, uint msg, UIntPtr wp, string lp, uint flags, uint ms, out UIntPtr result);
    [DllImport("user32.dll", EntryPoint="SendMessageTimeoutW", CharSet=CharSet.Unicode, SetLastError=true)]
    static extern IntPtr ReadText(IntPtr hwnd, uint msg, UIntPtr wp, StringBuilder lp, uint flags, uint ms, out UIntPtr result);
    [DllImport("shell32.dll", CharSet=CharSet.Unicode, SetLastError=true)] static extern IntPtr CommandLineToArgvW(string commandLine, out int argc);
    [DllImport("kernel32.dll")] static extern IntPtr LocalFree(IntPtr ptr);

    public static bool IsViewerCommandLine(string commandLine) {
        if (String.IsNullOrEmpty(commandLine)) return false;
        int count; IntPtr argv=CommandLineToArgvW(commandLine,out count);
        if(argv==IntPtr.Zero) return false;
        try {
            // Never output, store or transmit the replay URL or full command line.
            bool viewer=false;
            for(int i=1;i<count;i++) {
                string value=Marshal.PtrToStringUni(Marshal.ReadIntPtr(argv,i*IntPtr.Size));
                if(String.IsNullOrEmpty(value)) continue;
                if(value.StartsWith("quark:replay,",StringComparison.OrdinalIgnoreCase) || value.StartsWith("quark:stream,",StringComparison.OrdinalIgnoreCase)) viewer=true;
                else if(value.StartsWith("quark:",StringComparison.OrdinalIgnoreCase)) return false;
            }
            return viewer;
        } finally { LocalFree(argv); }
    }
    public static uint ProcessId(IntPtr hwnd) { uint id; GetWindowThreadProcessId(hwnd,out id); return id; }
    static string ClassName(IntPtr hwnd) { var text=new StringBuilder(256); GetClassName(hwnd,text,text.Capacity); return text.ToString(); }
    public static string Title(IntPtr hwnd) { var text=new StringBuilder(1024); GetWindowText(hwnd,text,text.Capacity); return text.ToString(); }
    public static IntPtr[] GameWindows(uint pid) {
        var result=new List<IntPtr>();
        EnumWindows(delegate(IntPtr h,IntPtr unused) {
            if(ProcessId(h)==pid && IsWindowVisible(h) && ClassName(h)=="FinalBurn Neo" && Title(h).StartsWith("Fightcade FBNeo",StringComparison.OrdinalIgnoreCase)) result.Add(h);
            return true;
        },IntPtr.Zero);
        return result.ToArray();
    }
    static bool RoleMatches(IntPtr h,int role,uint pid) {
        if(h==IntPtr.Zero || ProcessId(h)!=pid) return false;
        string cls=ClassName(h);
        if(role==PathId || role==ConsoleId) {
            if(!String.Equals(cls,"Edit",StringComparison.OrdinalIgnoreCase) && !cls.StartsWith("RichEdit",StringComparison.OrdinalIgnoreCase)) return false;
            bool multiline=(GetWindowLong(h,-16)&4)!=0; // GWL_STYLE / ES_MULTILINE
            return role==ConsoleId ? multiline : !multiline;
        }
        if(!String.Equals(cls,"Button",StringComparison.OrdinalIgnoreCase)) return false;
        try {
            string text=Text(h).Replace("&","").Trim();
            if(role==RunId) return text=="Run" || text=="Restart";
            if(role==StopId) return text=="Stop";
        } catch { return false; }
        return false;
    }
    public static IntPtr GetDlgItem(IntPtr dialog,int role) {
        uint pid=ProcessId(dialog);
        IntPtr original=NativeGetDlgItem(dialog,role);
        if(RoleMatches(original,role,pid)) return original;
        // A released emulator can use different resource IDs or a nested
        // control layout. Fall back to identifying the exact control role.
        var matches=new List<IntPtr>();
        EnumChildWindows(dialog,delegate(IntPtr h,IntPtr unused) {
            if(RoleMatches(h,role,pid)) matches.Add(h);
            return true;
        },IntPtr.Zero);
        return matches.Count==1 ? matches[0] : IntPtr.Zero;
    }
    static bool ControlMatches(IntPtr dialog,int role,string cls,uint pid) {
        return RoleMatches(GetDlgItem(dialog,role),role,pid);
    }
    public static IntPtr[] LuaDialogs(IntPtr game,uint pid) {
        var result=new List<IntPtr>();
        if(!IsWindow(game) || ProcessId(game)!=pid) return result.ToArray();
        EnumWindows(delegate(IntPtr h,IntPtr unused) {
            // The Lua console may not report the game as its Win32 owner.
            // Require the SAME verified emulator PID, recognizable Lua title,
            // and all four distinct stock control roles instead.
            if(ProcessId(h)!=pid || !Title(h).StartsWith("Lua Script",StringComparison.OrdinalIgnoreCase)) return true;
            IntPtr path=GetDlgItem(h,PathId), output=GetDlgItem(h,ConsoleId), run=GetDlgItem(h,RunId), stop=GetDlgItem(h,StopId);
            if(path!=IntPtr.Zero && output!=IntPtr.Zero && run!=IntPtr.Zero && stop!=IntPtr.Zero && path!=output && run!=stop) result.Add(h);
            return true;
        },IntPtr.Zero);
        return result.ToArray();
    }
    public static string DescribeWindows(uint pid) {
        var report=new StringBuilder();
        EnumWindows(delegate(IntPtr h,IntPtr unused) {
            if(ProcessId(h)!=pid) return true;
            report.AppendLine("Window class="+ClassName(h)+" title="+Title(h)+" owner="+GetWindow(h,GW_OWNER));
            if(Title(h).StartsWith("Lua Script",StringComparison.OrdinalIgnoreCase)) {
                EnumChildWindows(h,delegate(IntPtr child,IntPtr ignored) {
                    if(ProcessId(child)!=pid) return true;
                    string cls=ClassName(child), label="";
                    if(String.Equals(cls,"Button",StringComparison.OrdinalIgnoreCase)) { try { label=" label="+Text(child); } catch {} }
                    report.AppendLine("  id="+GetDlgCtrlID(child)+" class="+cls+" style=0x"+GetWindowLong(child,-16).ToString("x")+label);
                    return true;
                },IntPtr.Zero);
            }
            return true;
        },IntPtr.Zero);
        return report.ToString();
    }
    public static bool OpenLuaDialog(IntPtr game,uint pid) {
        // Send only the emulator's documented Alt+L command to the exact
        // verified viewer window; never inject global keyboard/game input.
        if(!IsWindow(game) || ProcessId(game)!=pid || ClassName(game)!="FinalBurn Neo") return false;
        if(IsIconic(game)) ShowWindowAsync(game,9);
        if(!PostMessage(game,WM_SYSKEYDOWN,new IntPtr(0x4c),new IntPtr(0x20000001))) return false;
        PostMessage(game,WM_SYSKEYUP,new IntPtr(0x4c),new IntPtr(unchecked((int)0xe0000001)));
        return true;
    }
    public static string Text(IntPtr control) {
        if(!IsWindow(control)) throw new InvalidOperationException("Lua dialog control no longer exists.");
        var text=new StringBuilder(65536); UIntPtr result;
        if(ReadText(control,WM_GETTEXT,new UIntPtr((uint)text.Capacity),text,SMTO_ABORTIFHUNG,1500,out result)==IntPtr.Zero)
            throw new InvalidOperationException("The Lua dialog did not respond. Switch to Fightcade and check for an open dialog.");
        return text.ToString();
    }
    public static bool SetPath(IntPtr dialog,uint pid,string path) {
        if(!IsWindow(dialog) || ProcessId(dialog)!=pid || !ControlMatches(dialog,PathId,"Edit",pid)) return false;
        IntPtr control=GetDlgItem(dialog,PathId); UIntPtr result;
        return IsWindowEnabled(control) && SendText(control,WM_SETTEXT,UIntPtr.Zero,path,SMTO_ABORTIFHUNG,1500,out result)!=IntPtr.Zero && result!=UIntPtr.Zero;
    }
    public static bool Click(IntPtr dialog,uint pid,int id) {
        // Send the normal BN_CLICKED notification from an existing, enabled
        // Run or Stop button, not an internal/emulator-only command.
        if(id!=RunId && id!=StopId) return false;
        if(!IsWindow(dialog) || ProcessId(dialog)!=pid || !ControlMatches(dialog,id,"Button",pid)) return false;
        IntPtr button=GetDlgItem(dialog,id);
        if(!IsWindowEnabled(button) || !IsWindowEnabled(dialog)) return false;
        int actualId=GetDlgCtrlID(button);
        IntPtr parent=GetParent(button);
        if(actualId<=0 || parent==IntPtr.Zero || ProcessId(parent)!=pid) return false;
        return PostMessage(parent,WM_COMMAND,new IntPtr(actualId),button);
    }
    public static void Present(IntPtr game,IntPtr dialog,bool hideDialog) {
        if(hideDialog && IsWindow(dialog)) ShowWindowAsync(dialog,6); // minimize, do not close: close stops Lua
        else if(IsWindow(dialog)) { ShowWindowAsync(dialog,9); SetForegroundWindow(dialog); return; }
        if(IsWindow(game)) { if(IsIconic(game)) ShowWindowAsync(game,9); SetForegroundWindow(game); }
    }
}
'@

function Show-Notice([string]$Text) {
    [void][System.Windows.Forms.MessageBox]::Show($Text, 'Fightcade Input Overlay', [System.Windows.Forms.MessageBoxButtons]::OK, [System.Windows.Forms.MessageBoxIcon]::Information)
}
function Ask-Replace {
    $selection = [System.Windows.Forms.MessageBox]::Show("Another Lua script is selected. Starting our overlay will stop any existing Lua script in this replay, including Training Mode if it is running.`n`nContinue?", 'Fightcade Input Overlay', [System.Windows.Forms.MessageBoxButtons]::YesNo, [System.Windows.Forms.MessageBoxIcon]::Question, [System.Windows.Forms.MessageBoxDefaultButton]::Button2)
    return $selection -eq [System.Windows.Forms.DialogResult]::Yes
}
function Same-Path([string]$A, [string]$B) {
    if ([string]::IsNullOrWhiteSpace($A) -or ![IO.Path]::IsPathRooted($A)) { return $false }
    try { return [string]::Equals([IO.Path]::GetFullPath($A), [IO.Path]::GetFullPath($B), [StringComparison]::OrdinalIgnoreCase) } catch { return $false }
}
function Get-RunningStateFromLabel([string]$Label) {
    # In stock FBNeo the initial Stop button may be enabled before any
    # script starts. WinLuaOnStart changes Run -> Restart, and WinLuaOnStop
    # changes Restart -> Run. Prefer that explicit state over Stop enablement.
    $name = $Label.Replace('&','').Trim()
    if($name -ieq 'Restart'){return $true}
    if($name -ieq 'Run'){return $false}
    throw "Unrecognized Lua Run button label: $name. Open the stock Lua dialog and retry."
}
function Get-RunningState([IntPtr]$RunControl) {
    return (Get-RunningStateFromLabel ([FightcadeOverlayUI]::Text($RunControl)))
}
function Get-Action([string]$SelectedPath, [bool]$Running, [string]$Log, [string]$DesiredPath) {
    $same = Same-Path $SelectedPath $DesiredPath
    $ours = $same -and $Log.Contains($marker)
    if($Running -and $ours) { return 'Stop' }
    if($Running -or (!$same -and ![string]::IsNullOrWhiteSpace($SelectedPath))) { return 'ConfirmRun' }
    return 'Run'
}
function Test-Viewer([uint32]$TargetId) {
    $process = Get-CimInstance Win32_Process -Filter "ProcessId = $TargetId" -ErrorAction Stop
    return $null -ne $process -and $process.Name -ieq 'fcadefbneo.exe' -and [FightcadeOverlayUI]::IsViewerCommandLine($process.CommandLine)
}
function Get-Dialog([IntPtr]$Game, [uint32]$TargetId) {
    $dialogs = @([FightcadeOverlayUI]::LuaDialogs($Game,$TargetId))
    if($dialogs.Count -gt 1) { throw 'More than one Lua dialog was detected. Close extra script windows and try again.' }
    if($dialogs.Count -eq 1) { return $dialogs[0] }
    return [IntPtr]::Zero
}
function Wait-For([scriptblock]$Probe, [int]$Milliseconds) {
    $clock = [Diagnostics.Stopwatch]::StartNew()
    do { $value = & $Probe; if($value) { return $value }; Start-Sleep -Milliseconds 100 } while($clock.ElapsedMilliseconds -lt $Milliseconds)
    return $null
}
function Select-Game($Candidates) {
    if($Candidates.Count -eq 1) { return $Candidates[0] }
    $form = New-Object System.Windows.Forms.Form
    $form.Text = 'Choose a Fightcade replay'; $form.StartPosition = 'CenterScreen'; $form.ClientSize = [System.Drawing.Size]::new(680,250); $form.FormBorderStyle='FixedDialog'; $form.MaximizeBox=$false; $form.MinimizeBox=$false
    $label = New-Object System.Windows.Forms.Label; $label.Text='Multiple replay or spectator windows are open. Select one:'; $label.SetBounds(12,12,650,22)
    $list = New-Object System.Windows.Forms.ListBox; $list.SetBounds(12,42,655,156)
    foreach($c in $Candidates) { [void]$list.Items.Add(('{0} (PID {1})' -f $c.Title,$c.Id)) }
    $list.SelectedIndex=0
    $ok=New-Object System.Windows.Forms.Button; $ok.Text='Open overlay'; $ok.SetBounds(440,208,112,28); $ok.DialogResult=[System.Windows.Forms.DialogResult]::OK
    $cancel=New-Object System.Windows.Forms.Button; $cancel.Text='Cancel'; $cancel.SetBounds(560,208,107,28); $cancel.DialogResult=[System.Windows.Forms.DialogResult]::Cancel
    foreach($control in @($label,$list,$ok,$cancel)){ $form.Controls.Add($control) }; $form.AcceptButton=$ok; $form.CancelButton=$cancel
    try { if($form.ShowDialog() -eq [System.Windows.Forms.DialogResult]::OK -and $list.SelectedIndex -ge 0) { return $Candidates[$list.SelectedIndex] } } finally { $form.Dispose() }
    return $null
}

if($SelfTest) {
    # Tests on Windows only; none opens or modifies an emulator.
    $sample='"C:\Games\Fightcade\emulator\fbneo\fcadefbneo.exe" '
    foreach($arg in @('"quark:replay,https://example.invalid/replay"','"quark:stream,ssf2xjr1,token,8000"')) { if(![FightcadeOverlayUI]::IsViewerCommandLine($sample+$arg)){throw 'Viewer detection failed'} }
    foreach($arg in @('','ssf2xjr1','quark:served,ssf2xjr1,token,8000,0,1','quark:training,ssf2xjr1,token,8000,0','quark:direct,foo','"C:\fake quark:replay,file"','quark:served,foo quark:replay,bar')) { if([FightcadeOverlayUI]::IsViewerCommandLine($sample+$arg)){throw 'Non-viewer detection failed'} }
    if((Get-Action $scriptPath $true "$marker VIEWING" $scriptPath) -ne 'Stop'){throw 'Toggle failed'}
    if((Get-Action $scriptPath $false '' $scriptPath) -ne 'Run'){throw 'Restart failed'}
    if((Get-Action 'fbneo-training-mode/fbneo-training-mode.lua' $false '' $scriptPath) -ne 'ConfirmRun'){throw 'Replacement confirmation failed'}
    if((Get-Action $scriptPath $true 'unrelated log' $scriptPath) -ne 'ConfirmRun'){throw 'Unverified running script accepted'}
    if((Get-Action '' $false '' $scriptPath) -ne 'Run'){throw 'Empty script path failed'}
    # Regression: initial native dialog has Run label, blank path and may
    # have an enabled Stop button. This is NOT an occupied Lua engine.
    if((Get-RunningStateFromLabel 'Run') -ne $false){throw 'Fresh native dialog state failed'}
    if((Get-Action '' (Get-RunningStateFromLabel 'Run') '' $scriptPath) -ne 'Run'){throw 'Fresh dialog must not prompt'}
    if((Get-RunningStateFromLabel 'Restart') -ne $true){throw 'Running script state failed'}
    if((Get-Action $scriptPath (Get-RunningStateFromLabel 'Restart') "$marker VIEWING" $scriptPath) -ne 'Stop'){throw 'Running overlay must toggle off'}
    if((Get-Action 'fbneo-training-mode/fbneo-training-mode.lua' (Get-RunningStateFromLabel 'Run') '' $scriptPath) -ne 'ConfirmRun'){throw 'Possibly active hidden Training Mode must still prompt'}
    Write-Host 'PASS: viewer/session selection and toggle decision tests (no emulator interaction).'
    exit 0
}

$mutex = [System.Threading.Mutex]::new($false, 'Local\FightcadeInputOverlayPortableLauncher056')
$locked=$false
try {
    $locked=$mutex.WaitOne(0)
    if(!$locked) { Show-Notice 'The overlay launcher is already running. Please wait a moment.'; exit 0 }
    if(!(Test-Path -LiteralPath $scriptPath -PathType Leaf)){throw 'Input-Overlay.lua is missing. Extract all files into one folder.'}
    if($scriptPath.Length -ge 260){throw 'The overlay folder path is too long for the current Fightcade Lua dialog. Move the extracted folder to a shorter path.'}
    $ansi=[Text.Encoding]::Default
    if($ansi.GetString($ansi.GetBytes($scriptPath)) -cne $scriptPath){throw 'The overlay path contains characters unsupported by the current ANSI Lua dialog. Move the extracted folder to a simple path.'}
    $candidates = @(
        foreach($process in @(Get-CimInstance Win32_Process -Filter "Name = 'fcadefbneo.exe'")) {
            if(![FightcadeOverlayUI]::IsViewerCommandLine($process.CommandLine)){continue}
            foreach($window in @([FightcadeOverlayUI]::GameWindows([uint32]$process.ProcessId))) {
                [pscustomobject]@{Id=[uint32]$process.ProcessId; Game=$window; Title=[FightcadeOverlayUI]::Title($window)}
            }
        }
    )
    if($candidates.Count -eq 0){Show-Notice "No eligible Fightcade replay or spectator window was found.`n`nOpen a Super Turbo replay or watch a live match, then double-click the launcher again. Ordinary online matches and offline games are intentionally ignored."; exit 0}
    $target=Select-Game $candidates
    if($null -eq $target){exit 0}
    $game=[IntPtr]$target.Game; $targetId=[uint32]$target.Id
    if(!(Test-Viewer $targetId)){throw 'The selected replay or spectator process is no longer available.'}
    $dialog=Get-Dialog $game $targetId
    if($dialog -eq [IntPtr]::Zero){
        if(![FightcadeOverlayUI]::OpenLuaDialog($game,$targetId)){throw 'Could not open the Lua window. Run Fightcade and the launcher at normal permissions.'}
        $dialog=Wait-For { $d=Get-Dialog $game $targetId; if($d -ne [IntPtr]::Zero){$d} } 6000
        if(!$dialog){
            Write-Host 'Window diagnostics (no Lua contents or replay credentials):'
            Write-Host ([FightcadeOverlayUI]::DescribeWindows($targetId))
            throw 'The launcher could not recognize the built-in Lua window. If it is visible, send the Command Prompt diagnostics; otherwise press Alt+L manually and try again.'
        }
    }
    $pathControl=[FightcadeOverlayUI]::GetDlgItem($dialog,[FightcadeOverlayUI]::PathId)
    $runControl=[FightcadeOverlayUI]::GetDlgItem($dialog,[FightcadeOverlayUI]::RunId)
    $stopControl=[FightcadeOverlayUI]::GetDlgItem($dialog,[FightcadeOverlayUI]::StopId)
    $logControl=[FightcadeOverlayUI]::GetDlgItem($dialog,[FightcadeOverlayUI]::ConsoleId)
    if(@($pathControl,$runControl,$stopControl,$logControl) -contains [IntPtr]::Zero){throw 'One or more Lua controls changed. Reopen the Lua window and retry.'}
    $selectedPath=[FightcadeOverlayUI]::Text($pathControl)
    $running=Get-RunningState $runControl
    $log=[FightcadeOverlayUI]::Text($logControl)
    $action=Get-Action $selectedPath $running $log $scriptPath
    if($action -eq 'ConfirmRun' -and !(Ask-Replace)){exit 0}
    if(!(Test-Viewer $targetId)){throw 'The selected viewer is no longer available.'}
    if($action -eq 'Stop'){
        # Recheck identity directly before stopping; never stop an unverified script.
        if((Get-Action ([FightcadeOverlayUI]::Text($pathControl)) (Get-RunningState $runControl) ([FightcadeOverlayUI]::Text($logControl)) $scriptPath) -ne 'Stop'){throw 'The selected Lua script changed. Try again.'}
        if(![FightcadeOverlayUI]::Click($dialog,$targetId,[FightcadeOverlayUI]::StopId)){throw 'The Lua Stop button is unavailable.'}
        if(!(Wait-For { !(Get-RunningState $runControl) } 4000)){throw 'Fightcade did not confirm that the overlay stopped. Check the Lua window.'}
        [FightcadeOverlayUI]::Present($game,$dialog,$true)
        Write-Host 'Overlay stopped.'
        exit 0
    }
    if([FightcadeOverlayUI]::Text($pathControl) -cne $selectedPath -or (Get-RunningState $runControl) -ne $running){throw 'The selected Lua script changed while waiting. Try again.'}
    if(![FightcadeOverlayUI]::IsWindowEnabled($runControl)){throw 'The Lua Run button is unavailable.'}
    if(![FightcadeOverlayUI]::SetPath($dialog,$targetId,$scriptPath)){throw 'Could not set the Lua file path.'}
    if(!(Same-Path ([FightcadeOverlayUI]::Text($pathControl)) $scriptPath)){throw 'Fightcade did not accept the overlay file path.'}
    if(![FightcadeOverlayUI]::Click($dialog,$targetId,[FightcadeOverlayUI]::RunId)){throw 'The Lua Run button could not be activated.'}
    $result=Wait-For {
        $current=[FightcadeOverlayUI]::Text($logControl)
        if($current.Contains("$marker BLOCKED")){'Blocked'}
        elseif($current.Contains("$marker VIEWING") -and (Get-RunningState $runControl) -and [FightcadeOverlayUI]::IsWindowEnabled($stopControl)){'Viewing'}
    } 5500
    if($result -eq 'Viewing'){
        [FightcadeOverlayUI]::Present($game,$dialog,$true)
        Write-Host 'Overlay is running in a verified ST viewer.'
        exit 0
    }
    [FightcadeOverlayUI]::Present($game,$dialog,$false)
    if($result -eq 'Blocked'){
        # Stop only the just-loaded, independently identified overlay.
        if((Get-Action ([FightcadeOverlayUI]::Text($pathControl)) (Get-RunningState $runControl) ([FightcadeOverlayUI]::Text($logControl)) $scriptPath) -eq 'Stop'){
            if([FightcadeOverlayUI]::Click($dialog,$targetId,[FightcadeOverlayUI]::StopId)){[void](Wait-For { !(Get-RunningState $runControl) } 3000)}
        }
        Show-Notice 'The Lua overlay declined to read inputs because the current session or game is unsupported. No overlay is shown. Check the Lua console.'; exit 0
    }
    Show-Notice 'Fightcade did not yet confirm that the overlay is viewing an ST replay. The Lua window has been left open for diagnosis. If the replay is paused, resume playback first; otherwise send the console output.'
    exit 0
} catch {
    $errorText=$_.Exception.Message
    Write-Host "Launcher: $errorText"
    Show-Notice "$errorText`n`nNo further automatic action was attempted. You may still load Input-Overlay.lua manually through Fightcade."
    exit 1
} finally {
    if($locked){$mutex.ReleaseMutex()}
    $mutex.Dispose()
}
