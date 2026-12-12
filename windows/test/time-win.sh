#!/bin/bash
# windows/test/time-win.sh: per-key time of the installed package's engine and data on a Windows machine, measured
# as the PinyinLM paper measures it on Windows (PinyinLM experiments/scratch-c2b6707c/v29/win/time118-win.sh): the
# first 100 web test cases (test100-e20.tsv) typed key by key through PinyinLM's timing driver, which opts out of
# Windows' power throttling of background processes (WIN_NOTHROTTLE=1), pinned to logical processor 12
# (WIN_AFFINITY=1000); a run starts when the machine's CPU use is below LOADMAX percent.
# Each model runs on the rime.dll the installer puts in for it and on data/build.sh's Rime data with that model as
# pinyinlm.safetensors (the installed user directory, without the installer's theme).
# Needs PinyinLM's Windows setup (~/rime-118: run-clang/driver.exe, run/rank_eval.py, python.path) and, in $W:
#   rime/ (data/build.sh's), models/{standard,large}/, engine/{standard,large}/rime.dll.
# usage (Git bash on the Windows machine): bash time-win.sh [LOADMAX] -> $W/out/, time.log ends ALLDONE
W=${W:-$HOME/plime-time}
M=$HOME/rime-118
C=${CASES:-test100-e20.tsv}
MAX=${1:-15}
PY="$(cat $M/python.path)"
O=$W/out
mkdir -p $O
load() { powershell -NoProfile -Command '(Get-CimInstance Win32_Processor).LoadPercentage' | tr -d '\r'; }
for m in standard large; do
  [ -d $W/u-$m ] && continue
  mkdir -p $W/u-$m $W/run-$m
  cp -r $W/rime/. $W/u-$m/ && cp $W/models/$m/pinyinlm.safetensors $W/u-$m/ || exit 1
  cp $M/run-clang/driver.exe $W/engine/$m/rime.dll $W/run-$m/ || exit 1
done
for r in ${ROUNDS:-1 2}; do
  for m in standard large; do
    n=$m-$r
    grep -q "^$n ok" $O/time.log 2>/dev/null && continue
    while [ "$(load | awk -v x=$MAX '{print ($1 < x)}')" != 1 ]; do sleep 20; done
    b=$(load); rm -rf $O/out-$n $O/times-$n.tsv
    ( cd $W/run-$m && WIN_NOTHROTTLE=1 WIN_AFFINITY=1000 PYTHONUTF8=1 "$PY" $M/run/rank_eval.py run $W/u-$m $C \
      $O/out-$n --jobs 1 --top 1 --driver $W/run-$m/driver.exe --env DRIVER_KEY_TIMES=$O/times-$n.tsv \
      > $O/run-$n.log 2>&1 ); rc=$?
    a=$(load)
    if [ $rc != 0 ] || [ ! -s $O/out-$n/job0.log ]; then echo "FAIL $n (rc $rc)" >> $O/time.log; continue; fi
    echo "$n ok: CPU $b% before, $a% after $(date +%T)" >> $O/time.log
  done
done
echo ALLDONE >> $O/time.log
