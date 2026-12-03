#!/usr/bin/env bash
# shellcheck disable=SC2016 # single-quoted ${color...} is literal conky markup
set -euo pipefail

# Summarizes the per-step status files written by evansync.sh.
#   evansync-status.sh          human-readable report
#   evansync-status.sh --conky  one line for conky
# In conky, each step is its first letter with a sign, like the GPG line:
# -x (red) if its most recent attempt failed,
# ?x (yellow) if it hasn't succeeded within $STALE seconds (e.g. skipped or not run),
# and +x (green) otherwise.

STATUS_DIR=~/.cache/evansync
STALE=$((3 * 3600)) # the timer runs every 90 minutes

BOLD_GREEN='\033[1;32m'
BOLD_YELLOW='\033[1;33m'
BOLD_RED='\033[1;31m'
RESET='\033[0m'
CONKY_GREEN='${color7}'
CONKY_YELLOW='${color e5c07b}'
CONKY_RED='${color ff5555}'
CONKY_GRAY='${color0}'
CONKY_BBB='${color bbbbbb}'

conky=0
if [[ ${1:-} == --conky ]]; then
  conky=1
fi

now=$(date +%s)

mtime() {
  if [[ -e $1 ]]; then stat -c %Y "$1"; else echo 0; fi
}

fmt_age() {
  local s=$(($1))
  if ((s < 3600)); then
    echo "$((s / 60))m"
  elif ((s < 86400)); then
    echo "$((s / 3600))h"
  else
    echo "$((s / 86400))d"
  fi
}

if [[ ! -e $STATUS_DIR/last-run ]]; then
  if ((conky)); then
    echo "${CONKY_BBB}Sync: never run"
  else
    echo -e "${BOLD_RED}evansync has never run${RESET}"
  fi
  exit 0
fi

last_run=$(mtime "$STATUS_DIR/last-run")
run_age=$((now - last_run))

# overall header: when did evansync last run at all, and was it able to do much
if ((run_age > STALE)); then
  run_color_conky=$CONKY_RED run_color=$BOLD_RED
else
  run_color_conky=$CONKY_GRAY run_color=""
fi
notes=()
[[ -e $STATUS_DIR/offline ]] && notes+=(offline)
[[ -e $STATUS_DIR/pass-locked ]] && notes+=("pass locked")
if ((! conky)); then
  echo -e "Last run: ${run_color}$(fmt_age "$run_age") ago${RESET}${notes[*]:+ (${notes[*]})}"
fi

# The conky line has to fit in 360px on the laptops, so it's terse:
# each step is a sign plus its first letter.
# (Whether pass is unlocked is left to the GPG line above it in conky.)
line="${CONKY_BBB}Sync: ${run_color_conky}$(fmt_age "$run_age")"
[[ -e $STATUS_DIR/offline ]] && line+=" ${CONKY_GRAY}offline"

any_failed=0
shopt -s nullglob
mapfile -t names < <(
  for f in "$STATUS_DIR"/*.ok "$STATUS_DIR"/*.fail; do
    basename "${f%.*}"
  done | sort -u
)
for name in "${names[@]}"; do
  ok=$(mtime "$STATUS_DIR/$name.ok")
  fail=$(mtime "$STATUS_DIR/$name.fail")

  if ((fail > ok)); then
    state=failed color_conky=$CONKY_RED color=$BOLD_RED sign=-
    any_failed=1
  elif ((now - ok > STALE)); then
    state=stale color_conky=$CONKY_YELLOW color=$BOLD_YELLOW sign="?"
  else
    state=ok color_conky=$CONKY_GREEN color=$BOLD_GREEN sign=+
  fi

  if ((conky)); then
    line+=" ${color_conky}${sign}${name:0:1}"
  else
    ok_desc=$( ((ok)) && echo "$(fmt_age $((now - ok))) ago" || echo never)
    printf "%-8s ${color}%-6s${RESET}  last ok: %s\n" "$name" "$state" "$ok_desc"
  fi
done

if ((conky)); then
  echo "$line"
  exit 0
fi

if ((any_failed)); then
  echo
  echo "For output, see: journalctl --user -u evansync"
fi
