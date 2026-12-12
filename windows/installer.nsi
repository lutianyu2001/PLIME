; PLIME's Windows installer: Weasel with rime-ice and PinyinLM, in one .exe.
; Built by windows/build.sh, which stages the files and passes STAGE, VERSION and VERSION4 (four numbers).
;
; What it does, in order:
;   1. stops a running Weasel server; moves aside what in %APPDATA%\Rime would override PLIME's data (asked first;
;      a silent install moves it without asking), and removes what an earlier PLIME left there;
;   2. runs Weasel's own installer silently (it installs Weasel, registers the input method and starts the server);
;   3. stops the server and puts in librime's rime.dll for the chosen model;
;   4. copies the Rime data, the model (as pinyinlm.safetensors) and the theme into Weasel's shared data directory,
;      and writes PLIME's uninstaller, which Settings → Apps lists in place of Weasel's;
;   5. deploys and starts the server.
; Silent install: /S, with /MODEL=standard (the default) or /MODEL=large.

Unicode true
SetCompressor /SOLID lzma
RequestExecutionLevel admin
ManifestDPIAware true

!include MUI2.nsh
!include LogicLib.nsh
!include FileFunc.nsh
!include StrFunc.nsh
!include x64.nsh
!include WinVer.nsh
!include nsDialogs.nsh

!ifndef STAGE
  !error "STAGE is not defined: build with windows/build.sh"
!endif
!include "${STAGE}\entries.nsh" ; PlimeEntries: what goes into the shared data directory

Name "PLIME"
OutFile "${OUTFILE}"
BrandingText "PLIME ${VERSION}"
VIProductVersion "${VERSION4}"
VIAddVersionKey /LANG=0 "ProductName" "PLIME"
VIAddVersionKey /LANG=0 "FileDescription" "PLIME"
VIAddVersionKey /LANG=0 "FileVersion" "${VERSION}"
VIAddVersionKey /LANG=0 "ProductVersion" "${VERSION}"
VIAddVersionKey /LANG=0 "LegalCopyright" "GPL-3.0"

!define REG_KEY "Software\PLIME"
!define UNINST_KEY "Software\Microsoft\Windows\CurrentVersion\Uninstall\PLIME"
!define WEASEL_UNINST_KEY "Software\Microsoft\Windows\CurrentVersion\Uninstall\Weasel"
!define UNINSTALLER "plime-uninstall.exe"

Var Model        ; standard | large
Var RimeDir      ; the Rime user directory
Var Shadowing    ; how many entries of the user directory would override PLIME's
Var BackupDir    ; where they go; empty when nothing is moved
Var BackupShown  ; the same, as the user can paste it into Explorer
Var Mode         ; for the Shadow macro: count | move
Var WeaselRoot
Var RadioStandard
Var RadioLarge

${StrLoc}

;--------------------------------
; Pages

!define MUI_ICON "${NSISDIR}\Contrib\Graphics\Icons\modern-install.ico"
!define MUI_UNICON "${NSISDIR}\Contrib\Graphics\Icons\modern-uninstall.ico"
!define MUI_ABORTWARNING
Page custom ModelPage ModelPageLeave
!insertmacro MUI_PAGE_INSTFILES
!define MUI_FINISHPAGE_TITLE "$(FinishTitle)"
!define MUI_FINISHPAGE_TEXT "$(FinishText)"
!insertmacro MUI_PAGE_FINISH
!insertmacro MUI_UNPAGE_CONFIRM
!insertmacro MUI_UNPAGE_INSTFILES

!insertmacro MUI_LANGUAGE "SimpChinese"
!insertmacro MUI_LANGUAGE "English"

; Chinese text in the face Windows itself uses for it (NSIS takes SimSun by default)
SetFont /LANG=${LANG_SIMPCHINESE} "Microsoft YaHei UI" 9

LangString ModelTitle ${LANG_SIMPCHINESE} "选择模型"
LangString ModelTitle ${LANG_ENGLISH} "Choose a model"
LangString ModelSub ${LANG_SIMPCHINESE} "以后可以重新运行安装程序换模型"
LangString ModelSub ${LANG_ENGLISH} "Run the installer again to switch later"
LangString Standard ${LANG_SIMPCHINESE} "标准模型"
LangString Standard ${LANG_ENGLISH} "Standard"
LangString StandardNote ${LANG_SIMPCHINESE} "使用官方引擎，兼容性最好"
LangString StandardNote ${LANG_ENGLISH} "Runs on the official engine"
LangString Large ${LANG_SIMPCHINESE} "大模型"
LangString Large ${LANG_ENGLISH} "Large"
LangString LargeNote ${LANG_SIMPCHINESE} "选字更准"
LangString LargeNote ${LANG_ENGLISH} "More accurate"
LangString ConfigExists ${LANG_SIMPCHINESE} "Rime 用户文件夹里有旧的词库或设置，会盖住 PLIME 的。安装前先把它们挪到：$\n$\n$BackupShown$\n$\n继续安装吗？"
LangString ConfigExists ${LANG_ENGLISH} "The Rime user folder has old dictionaries or settings that would override PLIME's. They will be moved first to:$\n$\n$BackupShown$\n$\nContinue?"
LangString NeedWindows ${LANG_SIMPCHINESE} "需要 64 位的 Windows 8.1 或更新的版本"
LangString NeedWindows ${LANG_ENGLISH} "Needs 64-bit Windows 8.1 or later"
LangString WeaselFailed ${LANG_SIMPCHINESE} "小狼毫没有装好（错误码 $0）"
LangString WeaselFailed ${LANG_ENGLISH} "Weasel failed to install (error $0)"
LangString DllBusy ${LANG_SIMPCHINESE} "rime.dll 正被占用。关掉用到小狼毫的程序后点“重试”。"
LangString DllBusy ${LANG_ENGLISH} "rime.dll is in use. Close the programs using Weasel, then click Retry."
LangString BackupFailed ${LANG_SIMPCHINESE} "没能挪走 $RimeDir 里的旧文件。关掉正在用它们的程序后再试。"
LangString BackupFailed ${LANG_ENGLISH} "Could not move the old files in $RimeDir. Close the programs using them and try again."
LangString StepBackup ${LANG_SIMPCHINESE} "已把旧的词库和设置挪到 $BackupDir"
LangString StepBackup ${LANG_ENGLISH} "Old dictionaries and settings moved to $BackupDir"
LangString StepWeasel ${LANG_SIMPCHINESE} "正在安装小狼毫"
LangString StepWeasel ${LANG_ENGLISH} "Installing Weasel"
LangString StepData ${LANG_SIMPCHINESE} "正在复制词库和模型"
LangString StepData ${LANG_ENGLISH} "Copying dictionaries and model"
LangString StepDeploy ${LANG_SIMPCHINESE} "正在部署"
LangString StepDeploy ${LANG_ENGLISH} "Deploying"
LangString FinishTitle ${LANG_SIMPCHINESE} "安装好了"
LangString FinishTitle ${LANG_ENGLISH} "Installed"
LangString FinishText ${LANG_SIMPCHINESE} "按 Win+空格 切换到小狼毫，就能打字了。"
LangString FinishText ${LANG_ENGLISH} "Press Win+Space to switch to Weasel and start typing."

;--------------------------------
; Shared helpers

; A line in %TEMP%\plime-install.log, for when something goes wrong.
!macro Log text
  FileOpen $9 "$TEMP\plime-install.log" a
  FileSeek $9 0 END
  FileWrite $9 "${text}$\r$\n"
  FileClose $9
!macroend

; the line above the progress bar names the step alone; every action still goes into the details list
!macro Step text
  SetDetailsPrint both
  DetailPrint "${text}"
  SetDetailsPrint listonly
!macroend

; $R0 a file, $R1 a string of ASCII -> $R2 "1" when a line of the file contains it, else ""
Function FileContains
  StrCpy $R2 ""
  ClearErrors
  FileOpen $R3 $R0 r
  IfErrors done
  loop:
    FileRead $R3 $R4
    IfErrors close
    ${StrLoc} $R5 $R4 $R1 ">"
    StrCmp $R5 "" loop
    StrCpy $R2 "1"
  close:
    FileClose $R3
  done:
FunctionEnd

;--------------------------------
; Installer

; Once for each user directory (marked by the file .plime-emoji there, which stays with user.yaml when PLIME is
; uninstalled): takes var/option/emoji out of the directory's user.yaml. rime-ice turned emoji on at every start, so a saved "on" there is rime-ice's, not the
; user's; PLIME starts with emoji off and keeps the user's own choice after this. Nothing else in user.yaml changes.
Function ClearSavedEmoji
  IfFileExists "$RimeDir\.plime-emoji" done
  IfFileExists "$RimeDir\user.yaml" 0 mark
  ClearErrors
  FileOpen $R0 "$RimeDir\user.yaml" r
  IfErrors mark
  FileOpen $R1 "$RimeDir\user.yaml.plime" w
  StrCpy $R3 0 ; inside var/option
  StrCpy $R4 0 ; lines taken out
  loop:
    FileRead $R0 $R2
    IfErrors close
    StrCpy $R5 $R2 9
    ${If} $R5 == "  option:"
      StrCpy $R3 1
    ${Else}
      StrCpy $R5 $R2 4
      ${If} $R5 != "    "
        StrCpy $R3 0
      ${EndIf}
    ${EndIf}
    StrCpy $R5 $R2 11
    ${If} $R3 == 1
    ${AndIf} $R5 == "    emoji: "
      IntOp $R4 $R4 + 1
      Goto loop
    ${EndIf}
    FileWrite $R1 $R2
    Goto loop
  close:
    FileClose $R0
    FileClose $R1
    ${If} $R4 > 0
      Delete "$RimeDir\user.yaml"
      Rename "$RimeDir\user.yaml.plime" "$RimeDir\user.yaml"
      !insertmacro Log "took the saved emoji option out of user.yaml"
    ${Else}
      Delete "$RimeDir\user.yaml.plime"
    ${EndIf}
  mark:
    CreateDirectory "$RimeDir"
    FileOpen $R1 "$RimeDir\.plime-emoji" w
    FileWrite $R1 "PLIME took rime-ice's saved emoji option out of user.yaml once; a choice made since stays.$\r$\n"
    FileClose $R1
  done:
FunctionEnd

Function .onInit
  ${IfNot} ${RunningX64}
  ${OrIfNot} ${AtLeastWin8.1}
    IfSilent +2
    MessageBox MB_OK|MB_ICONSTOP "$(NeedWindows)"
    Abort
  ${EndIf}
  SetShellVarContext current
  StrCpy $RimeDir "$APPDATA\Rime"
  ; the model: /MODEL=, else the one installed last, else standard
  ReadRegStr $Model HKCU "${REG_KEY}" "Model"
  ${GetParameters} $0
  ClearErrors
  ${GetOptions} $0 "/MODEL=" $1
  ${IfNot} ${Errors}
    StrCpy $Model $1
  ${EndIf}
  ${If} $Model != "large"
    StrCpy $Model "standard"
  ${EndIf}
FunctionEnd

Function ModelPage
  !insertmacro MUI_HEADER_TEXT "$(ModelTitle)" "$(ModelSub)"
  nsDialogs::Create 1018
  Pop $0
  ${NSD_CreateRadioButton} 0 8u 100% 12u "$(Standard)"
  Pop $RadioStandard
  ${NSD_AddStyle} $RadioStandard ${WS_GROUP}
  ${NSD_CreateLabel} 12u 21u 100% 10u "$(StandardNote)"
  Pop $0
  SetCtlColors $0 0x6E6E6E transparent
  ${NSD_CreateRadioButton} 0 42u 100% 12u "$(Large)"
  Pop $RadioLarge
  ${NSD_CreateLabel} 12u 55u 100% 10u "$(LargeNote)"
  Pop $0
  SetCtlColors $0 0x6E6E6E transparent
  ${If} $Model == "large"
    ${NSD_Check} $RadioLarge
  ${Else}
    ${NSD_Check} $RadioStandard
  ${EndIf}
  nsDialogs::Show
FunctionEnd

Function ModelPageLeave
  ${NSD_GetState} $RadioLarge $0
  ${If} $0 == ${BST_CHECKED}
    StrCpy $Model "large"
  ${Else}
    StrCpy $Model "standard"
  ${EndIf}
  Call CheckConfig
  ${If} $BackupDir != ""
    MessageBox MB_OKCANCEL|MB_ICONQUESTION "$(ConfigExists)" IDOK +2
    Abort
  ${EndIf}
FunctionEnd

; One entry of PLIME's data, in the user directory: Rime takes the user directory's copy before the shared one, so a
; copy there (an older rime-ice, an earlier PLIME's data) would override PLIME's. custom_phrase.txt holds the
; user's own phrases and stays. Counts it (Mode count) or moves it into BackupDir (Mode move).
!macro Shadow name kind
  !if "${name}" != "custom_phrase.txt"
    ${If} ${FileExists} "$RimeDir\${name}"
      ${If} $Mode == "move"
        !if "${kind}" == "file"
          ${GetParent} "$BackupDir\${name}" $R6
          CreateDirectory $R6
        !endif
        ClearErrors
        Rename "$RimeDir\${name}" "$BackupDir\${name}"
        ${If} ${Errors}
          !insertmacro Log "moving ${name} failed"
          MessageBox MB_OK|MB_ICONSTOP "$(BackupFailed)" /SD IDOK
          Abort
        ${EndIf}
      ${Else}
        IntOp $Shadowing $Shadowing + 1
      ${EndIf}
    ${EndIf}
  !endif
!macroend

; Counts or moves (Mode) what in the user directory would override PLIME's data: the entries of PlimeEntries, and a
; default.custom.yaml whose schema list leaves rime_ice out.
Function Shadowed
  !insertmacro PlimeEntries Shadow
  StrCpy $R0 "$RimeDir\default.custom.yaml"
  ${If} ${FileExists} $R0
    StrCpy $R1 "schema_list"
    Call FileContains
    ${If} $R2 == "1"
      StrCpy $R1 "rime_ice"
      Call FileContains
      ${If} $R2 == ""
        !insertmacro Shadow "default.custom.yaml" "file"
      ${EndIf}
    ${EndIf}
  ${EndIf}
FunctionEnd

; Sets BackupDir when something in the user directory would override PLIME's data.
Function CheckConfig
  StrCpy $BackupDir ""
  StrCpy $Shadowing 0
  StrCpy $Mode "count"
  Call Shadowed
  ${If} $Shadowing > 0
    ${GetTime} "" "L" $0 $1 $2 $3 $4 $5 $6
    StrCpy $BackupDir "$RimeDir.backup-$2$1$0-$4$5$6"
    StrCpy $BackupShown "%APPDATA%\Rime.backup-$2$1$0-$4$5$6"
  ${EndIf}
FunctionEnd

; Asks a running Weasel server to quit. It returns at once when none runs, also when one is still starting (Weasel's
; own installer starts the server without waiting for it), so whoever needs the server gone calls it again.
Function StopServer
  ReadRegStr $WeaselRoot HKLM "Software\Rime\Weasel" "WeaselRoot"
  ${If} $WeaselRoot != ""
  ${AndIf} ${FileExists} "$WeaselRoot\WeaselServer.exe"
    nsExec::Exec '"$WeaselRoot\WeaselServer.exe" /quit'
    Pop $R9
  ${EndIf}
FunctionEnd

; One entry of PLIME's data, removed from the shared data directory (before a new copy, and on uninstall).
!macro RemoveEntry name kind
  !if "${kind}" == "dir"
    RMDir /r "$WeaselRoot\data\${name}"
  !else
    Delete "$WeaselRoot\data\${name}"
  !endif
!macroend

Section "PLIME"
  SetDetailsPrint listonly
  SetShellVarContext current
  ${If} ${Silent}
    Call CheckConfig
  ${EndIf}
  ${GetTime} "" "L" $0 $1 $2 $3 $4 $5 $6
  !insertmacro Log "PLIME ${VERSION}, $2-$1-$0 $4:$5:$6, model $Model, user directory $RimeDir"

  ; 1. what would override PLIME's data goes into the backup; an earlier PLIME's own patches go
  Call StopServer
  ${If} $BackupDir != ""
    Sleep 500
    CreateDirectory "$BackupDir"
    StrCpy $Mode "move"
    Call Shadowed
    RMDir "$RimeDir\opencc" ; left empty when its files were rime-ice's
    !insertmacro Step "$(StepBackup)"
    !insertmacro Log "moved $Shadowing entries to $BackupDir"
  ${EndIf}
  StrCpy $R0 "$RimeDir\rime_ice.custom.yaml"
  StrCpy $R1 "sentence_maker/model: pinyinlm.safetensors"
  Call FileContains
  ${If} $R2 == "1"
    Delete $R0
    !insertmacro Log "removed an earlier PLIME's rime_ice.custom.yaml"
  ${EndIf}
  StrCpy $R0 "$RimeDir\weasel.custom.yaml"
  StrCpy $R1 "# Windows 11 style for Weasel, from Weasel's wiki"
  Call FileContains
  ${If} $R2 == "1"
    Delete $R0
    !insertmacro Log "removed an earlier PLIME's weasel.custom.yaml"
  ${EndIf}

  ; 2. Weasel
  !insertmacro Step "$(StepWeasel)"
  InitPluginsDir
  SetOutPath "$PLUGINSDIR"
  File "${STAGE}\weasel-installer.exe"
  SetDetailsPrint textonly ; the extraction's own progress took the line above the bar
  DetailPrint "$(StepWeasel)"
  SetDetailsPrint listonly
  ; nsExec rather than ExecWait, which writes the command line above the progress bar
  nsExec::Exec '"$PLUGINSDIR\weasel-installer.exe" /S'
  Pop $0
  Delete "$PLUGINSDIR\weasel-installer.exe"
  ReadRegStr $WeaselRoot HKLM "Software\Rime\Weasel" "WeaselRoot"
  !insertmacro Log "Weasel's installer: exit code $0, WeaselRoot $WeaselRoot"
  ${If} $0 != 0
  ${OrIf} $WeaselRoot == ""
  ${OrIfNot} ${FileExists} "$WeaselRoot\WeaselServer.exe"
    MessageBox MB_OK|MB_ICONSTOP "$(WeaselFailed)" /SD IDOK
    Abort
  ${EndIf}

  ; 3. the engine for the chosen model: the server is asked to quit until its rime.dll can be deleted
  StrCpy $1 0
  ${Do}
    Call StopServer
    ClearErrors
    Delete "$WeaselRoot\rime.dll"
    ${IfNot} ${Errors}
    ${AndIfNot} ${FileExists} "$WeaselRoot\rime.dll"
      ${Break}
    ${EndIf}
    IntOp $1 $1 + 1
    ${If} $1 >= 30
      !insertmacro Log "rime.dll still in use"
      MessageBox MB_RETRYCANCEL|MB_ICONEXCLAMATION "$(DllBusy)" /SD IDCANCEL IDRETRY +2
      Abort
      StrCpy $1 0
    ${EndIf}
    Sleep 500
  ${Loop}
  SetOutPath "$WeaselRoot"
  ${If} $Model == "large"
    File "/oname=rime.dll" "${STAGE}\engine\large\rime.dll"
  ${Else}
    File "/oname=rime.dll" "${STAGE}\engine\standard\rime.dll"
  ${EndIf}
  !insertmacro Log "rime.dll replaced after $1 tries"
  Call ClearSavedEmoji ; the server is stopped, so it does not write user.yaml meanwhile

  ; 4. the Rime data, the model and the theme, in place of an earlier PLIME's; the uninstaller
  !insertmacro Step "$(StepData)"
  !insertmacro PlimeEntries RemoveEntry
  SetOutPath "$WeaselRoot\data"
  File /r "${STAGE}\rime\*.*"
  ${If} $Model == "large"
    File "/oname=pinyinlm.safetensors" "${STAGE}\models\large\pinyinlm.safetensors"
  ${Else}
    File "/oname=pinyinlm.safetensors" "${STAGE}\models\standard\pinyinlm.safetensors"
  ${EndIf}
  ; the plugin's kernel cache in the user directory belongs to the model before
  ReadRegStr $0 HKCU "${REG_KEY}" "Model"
  ${If} $0 != $Model
    Delete "$RimeDir\pinyinlm.safetensors.cache"
  ${EndIf}
  WriteRegStr HKCU "${REG_KEY}" "Model" $Model
  WriteRegStr HKCU "${REG_KEY}" "Version" "${VERSION}"
  WriteUninstaller "$WeaselRoot\${UNINSTALLER}"
  WriteRegStr HKLM "${UNINST_KEY}" "DisplayName" "PLIME"
  WriteRegStr HKLM "${UNINST_KEY}" "DisplayVersion" "${VERSION}"
  WriteRegStr HKLM "${UNINST_KEY}" "DisplayIcon" "$WeaselRoot\WeaselServer.exe"
  WriteRegStr HKLM "${UNINST_KEY}" "UninstallString" '"$WeaselRoot\${UNINSTALLER}"'
  WriteRegStr HKLM "${UNINST_KEY}" "QuietUninstallString" '"$WeaselRoot\${UNINSTALLER}" /S'
  WriteRegDWORD HKLM "${UNINST_KEY}" "NoModify" 1
  WriteRegDWORD HKLM "${UNINST_KEY}" "NoRepair" 1
  ; one entry in Settings → Apps: PLIME's uninstaller removes Weasel too
  WriteRegDWORD HKLM "${WEASEL_UNINST_KEY}" "SystemComponent" 1

  ; 5. deploy, then start the server
  !insertmacro Step "$(StepDeploy)"
  nsExec::Exec '"$WeaselRoot\WeaselDeployer.exe" /deploy'
  Pop $0
  !insertmacro Log "WeaselDeployer /deploy: exit code $0"
  Exec '"$WeaselRoot\WeaselServer.exe"'
  ${GetTime} "" "L" $0 $1 $2 $3 $4 $5 $6
  !insertmacro Log "done $4:$5:$6"
SectionEnd

;--------------------------------
; Uninstaller: PLIME's data out of Weasel's shared data directory, then Weasel's own uninstaller, which removes only
; the files at the top of data\ and so would leave PLIME's folders behind. The user directory stays, as Weasel
; leaves it.

Section "Uninstall"
  SetDetailsPrint listonly
  ReadRegStr $WeaselRoot HKLM "Software\Rime\Weasel" "WeaselRoot"
  ${If} $WeaselRoot == ""
    StrCpy $WeaselRoot $INSTDIR
  ${EndIf}
  nsExec::Exec '"$WeaselRoot\WeaselServer.exe" /quit'
  Pop $0
  !insertmacro PlimeEntries RemoveEntry
  Delete "$WeaselRoot\${UNINSTALLER}"
  DeleteRegKey HKLM "${UNINST_KEY}"
  SetShellVarContext current
  DeleteRegKey HKCU "${REG_KEY}"
  ${If} ${FileExists} "$WeaselRoot\uninstall.exe"
    ; _?= keeps Weasel's uninstaller in place, so that ExecWait waits for it; it is deleted after
    ExecWait '"$WeaselRoot\uninstall.exe" /S _?=$WeaselRoot' $0
    Delete "$WeaselRoot\uninstall.exe"
    RMDir "$WeaselRoot"
    ${GetParent} $WeaselRoot $0
    RMDir $0 ; Program Files\Rime, when nothing else is in it
  ${EndIf}
SectionEnd
