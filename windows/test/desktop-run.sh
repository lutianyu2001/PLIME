#!/usr/bin/env bash
# windows/test/desktop-run.sh: runs a program on a Windows machine over ssh, but inside the logged-in user's desktop
# session and elevated by default (a scheduled task), waits for it to end and prints its exit code.
# Over ssh alone a program runs in the ssh session, where an input method's server started by the installer would
# not reach the desktop.
# usage: [RUNLEVEL=Limited] desktop-run.sh <HOST> <WINDOWS_PATH_OF_PROGRAM> ['<ARGUMENTS>']   (the arguments as one word)
# RUNLEVEL: Highest (the default, elevated, as an installer runs) or Limited (as the user's own programs run).
set -euo pipefail
host=$1 prog=$2 args=${3:-} level=${RUNLEVEL:-Highest}
ps=$(cat <<PS
\$ErrorActionPreference = 'Stop'
\$ProgressPreference = 'SilentlyContinue'
\$name = 'PLIME-desktop-run'
Unregister-ScheduledTask -TaskName \$name -Confirm:\$false -ErrorAction SilentlyContinue
\$a = New-ScheduledTaskAction -Execute '$prog' $( [ -n "$args" ] && printf -- "-Argument '%s'" "$args" )
\$p = New-ScheduledTaskPrincipal -UserId \$env:USERNAME -LogonType Interactive -RunLevel $level
\$s = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -ExecutionTimeLimit (New-TimeSpan -Hours 1) -Priority 4
Register-ScheduledTask -TaskName \$name -Action \$a -Principal \$p -Settings \$s | Out-Null
Start-ScheduledTask -TaskName \$name
Start-Sleep -Seconds 2
while ((Get-ScheduledTask -TaskName \$name).State -eq 'Running') { Start-Sleep -Seconds 2 }
\$r = (Get-ScheduledTaskInfo -TaskName \$name).LastTaskResult
Unregister-ScheduledTask -TaskName \$name -Confirm:\$false
"exit code \$r"
PS
)
# shellcheck disable=SC2029 # expanded here on purpose: the encoded command is sent whole
ssh "$host" "powershell -NoProfile -EncodedCommand $(printf '%s' "$ps" | iconv -f UTF-8 -t UTF-16LE | base64 -w0)" < /dev/null
