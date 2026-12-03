#!/usr/bin/env bash

set -u

# turn off commit signatures for automated commits, in case GPG key locked
export GIT_CONFIG_COUNT=1
export GIT_CONFIG_KEY_0=commit.gpgsign
export GIT_CONFIG_VALUE_0=false

is_active_host() {
  [ "$(hostname)" = "$(cat ~/secrets/active-host)" ]
}

# Touches <step>.{ok,fail} per step, for evansync-status.sh (and thus conky).
STATUS_DIR=~/.cache/evansync
mkdir -p "$STATUS_DIR"
touch "$STATUS_DIR/last-run"

# general runner that captures the status in ~/.cache
failed=()
run_step() {
  local name=$1
  shift
  echo "== $name =="
  # (subshell, so e.g. a cd inside a step won't leak out)
  if ("$@"); then
    touch "$STATUS_DIR/$name.ok"
  else
    touch "$STATUS_DIR/$name.fail"
    echo "!! $name failed" >&2
    failed+=("$name")
  fi
}

# snapshot the dijo/pyjo habit data at most daily
# This is local-only, so it runs before the Internet check.
snapshot_dijo() {
  cd ~/.local/share/dijo/ || return 1
  if [ "$(git log -1 --format=%cd --date=short)" != "$(date +%Y-%m-%d)" ] &&
    ! git diff --exit-code --quiet; then
    git commit -a -m "$(date), snapshot taken on $(hostname)"
  fi
}
if is_active_host && [ "$(whoami)" = "evan" ]; then
  run_step dijo snapshot_dijo
fi

# Check if we have Internet connection
# as the rest of evansync is kind of pointless without it
if ! wget -q --spider https://web.evanchen.cc; then
  echo "No Internet"
  touch "$STATUS_DIR/offline"
  [ ${#failed[@]} -eq 0 ]
  exit
fi
rm -f "$STATUS_DIR/offline"

# also check if the password store is like actually unlocked
if PASSWORD_STORE_GPG_OPTS="--pinentry-mode error" pass show hello >/dev/null 2>&1; then
  PASS_UNLOCKED=1
  rm -f "$STATUS_DIR/pass-locked"
else
  PASS_UNLOCKED=0
  touch "$STATUS_DIR/pass-locked"
fi
echo "PASS_UNLOCKED = $PASS_UNLOCKED"

# This piece of software is not written by me.
# It's a program that'll read the next 14 days of my calendar
# and output the results under ~/.cache/agenda.json
# where it can be consumed by e.g. conky
if command -v gcalendar >/dev/null; then
  run_step cal ~/dotfiles/sh-scripts/get-cal.sh
fi

# This command grabs all the OTIS stuff: problem sets, petitions, suggestions
# and processes all of them through venueQ
if is_active_host && [ "$PASS_UNLOCKED" = 1 ]; then
  run_step otis /usr/bin/python3 ~/dotfiles/py-scripts/venueQ/otis.py
fi

## SYNC TASKWARRIOR
if [ "$(whoami)" = "evan" ]; then
  run_step task ~/dotfiles/sh-scripts/task-sync.sh
fi

if command -v pacman >/dev/null && [ -d ~/Sync/pacman ]; then
  run_step pacsnap ~/dotfiles/sh-scripts/pacsnap.sh
fi

## MBSYNC + MUTT
# Syncing mailboxes for use with mutt
if command -v mbsync >/dev/null && [ "$PASS_UNLOCKED" = 1 ]; then
  run_step mail mbsync -q personal-inbox work-inbox records-inbox
fi

if [ ${#failed[@]} -gt 0 ]; then
  echo "Failed steps: ${failed[*]}" >&2
  exit 1
fi
