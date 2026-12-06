#!/bin/sh
# Unified Control Center toggle for Noxis.
# Signals the panel plasmoid directly via PlasmaShell.evaluateScript (zero
# background polling); falls back to standalone plasmawindowed if no panel
# plasmoid instance exists.
set -e

UID_NUM="$(id -u)"
# Always UID-scope locks — never share /tmp/noxis across users.
RUNTIME="${XDG_RUNTIME_DIR:-/tmp/noxis-$UID_NUM}"
CMDDIR="$RUNTIME/noxis"
LOCKFILE="$CMDDIR/sideshell.lock"
FLOCKFILE="$CMDDIR/sideshell.flock"
LOCKDIR="$CMDDIR/sideshell.lockdir"

ensure_cmddir() {
  # Refuse a pre-created foreign-owned sticky-tmp dir BEFORE mkdir.
  case "$RUNTIME" in
    /tmp/noxis-*)
      if [ -e "$RUNTIME" ]; then
        owner="$(stat -c %u "$RUNTIME" 2>/dev/null || echo)"
        if [ -n "$owner" ] && [ "$owner" != "$UID_NUM" ]; then
          echo "noxis-hotcorner: refusing foreign-owned $RUNTIME" >&2
          exit 1
        fi
      else
        mkdir -m 700 "$RUNTIME" || exit 1
      fi
      chmod 700 "$RUNTIME" 2>/dev/null || true
      ;;
  esac
  if [ ! -d "$CMDDIR" ]; then
    mkdir -m 700 -p "$CMDDIR" || exit 1
  fi
  chmod 700 "$CMDDIR" 2>/dev/null || true
}
ensure_cmddir

# Millisecond timestamp compatible with both GNU date and uutils date (Ubuntu 26.04).
now_ms() {
  raw="$(date +%s.%N 2>/dev/null || date +%s)"
  sec="${raw%%.*}"
  if [ "$raw" != "$sec" ]; then
    frac="${raw#*.}"
    case "$frac" in
      [0-9]*)
        ms3="$(printf '%.3s' "${frac}000")"
        printf '%s%s\n' "$sec" "$ms3"
        return
        ;;
    esac
  fi
  printf '%s000\n' "$sec"
}

# Atomic 300ms debounce so rapid double-fires don't bounce while intentional clicks pass.
check_debounce() {
  now="$(now_ms)"
  last=0
  if [ -f "$LOCKFILE" ]; then
    last="$(cat "$LOCKFILE" 2>/dev/null || echo 0)"
  fi
  case "$last" in
    ''|*[!0-9]*) last=0 ;;
  esac
  if [ "$((now - last))" -lt 300 ] && [ "$now" -ge "$last" ]; then
    return 1
  fi
  printf '%s\n' "$now" > "$LOCKFILE"
  return 0
}

release_lockdir() {
  rmdir "$LOCKDIR" 2>/dev/null || true
}

release_all_locks() {
  if [ "${HAVE_FLOCK:-0}" -eq 1 ]; then
    exec 9>&- 2>/dev/null || true
    HAVE_FLOCK=0
  fi
  if [ "${HAVE_LOCKDIR:-0}" -eq 1 ]; then
    release_lockdir
    HAVE_LOCKDIR=0
  fi
}

# Hold the lock across the entire toggle/launch decision so concurrent triggers
# cannot race and spawn duplicate plasmawindowed instances.
HAVE_FLOCK=0
HAVE_LOCKDIR=0
# Unlock on EXIT only; INT/TERM/HUP must exit so EXIT runs (dash continues otherwise).
trap release_all_locks EXIT
trap 'exit 130' INT
trap 'exit 143' TERM HUP

if command -v flock >/dev/null 2>&1; then
  exec 9>"$FLOCKFILE"
  flock -n 9 || exit 0
  HAVE_FLOCK=1
else
  # Portable mutex via mkdir. Clear stale lockdirs older than 30s.
  if [ -d "$LOCKDIR" ]; then
    age=9999
    if age_s="$(stat -c %Y "$LOCKDIR" 2>/dev/null)"; then
      now_s="$(date +%s)"
      age=$((now_s - age_s))
    fi
    if [ "$age" -lt 0 ] || [ "$age" -gt 30 ]; then
      rmdir "$LOCKDIR" 2>/dev/null || rm -rf "$LOCKDIR" 2>/dev/null || true
    fi
  fi
  if ! mkdir "$LOCKDIR" 2>/dev/null; then
    exit 0
  fi
  HAVE_LOCKDIR=1
fi

check_debounce || exit 0

close_windowed() {
  if ! pgrep -u "$UID_NUM" -f '[p]lasmawindowed org.noxis.sideshell' >/dev/null 2>&1; then
    return 1
  fi
  pkill -u "$UID_NUM" -f '[p]lasmawindowed org.noxis.sideshell' 2>/dev/null || true
  # Wait briefly for the process to actually die before declaring closed.
  i=0
  while [ "$i" -lt 10 ]; do
    if ! pgrep -u "$UID_NUM" -f '[p]lasmawindowed org.noxis.sideshell' >/dev/null 2>&1; then
      return 0
    fi
    i=$((i + 1))
    sleep 0.05 2>/dev/null || sleep 1
  done
  # Still alive after soft kill — force, then confirm.
  pkill -9 -u "$UID_NUM" -f '[p]lasmawindowed org.noxis.sideshell' 2>/dev/null || true
  sleep 0.05 2>/dev/null || true
  if pgrep -u "$UID_NUM" -f '[p]lasmawindowed org.noxis.sideshell' >/dev/null 2>&1; then
    return 1
  fi
  return 0
}

# A standalone window is open: close it and do not also toggle the panel.
# If SIGKILL could not reap it (e.g. D-state), refuse to spawn a second copy.
if pgrep -u "$UID_NUM" -f '[p]lasmawindowed org.noxis.sideshell' >/dev/null 2>&1; then
  if close_windowed; then
    exit 0
  fi
  echo "noxis-hotcorner: plasmawindowed still alive after SIGKILL; not launching another" >&2
  exit 1
fi

# Toggle the panel plasmoid instantaneously via PlasmaShell.evaluateScript.
QD=""
if command -v qdbus6 >/dev/null 2>&1; then
  QD=qdbus6
elif command -v qdbus >/dev/null 2>&1; then
  QD=qdbus
fi

if [ -n "$QD" ]; then
  # Only panel instances can toggle via nonce (Dock). Desktop planar widgets are
  # always visible — treating them as a hit prevented the windowed fallback.
  TOGGLE_JS='
function bump(widget) {
  widget.currentConfigGroup = ["General"];
  var n = parseInt(widget.readConfig("toggleNonce", "0"), 10);
  if (isNaN(n)) n = 0;
  widget.writeConfig("toggleNonce", String(n + 1));
  print("toggled");
  return true;
}
var hit = false;
var ps = panels();
for (var i = 0; i < ps.length && !hit; ++i) {
  var ws = ps[i].widgets();
  for (var j = 0; j < ws.length; ++j) {
    if (ws[j].type === "org.noxis.sideshell" && bump(ws[j])) { hit = true; break; }
  }
}
'
  out="$("$QD" org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell.evaluateScript "$TOGGLE_JS" 2>/dev/null || true)"
  case "$out" in
    *toggled*) exit 0 ;;
  esac
fi

# Keep the mutex while handing off to the launcher so concurrent toggles cannot
# both pass pgrep and spawn duplicate plasmawindowed.
export NOXIS_SIDESHELL_LOCK_HELD=1

if command -v noxis-sideshell-launch >/dev/null 2>&1; then
  # Do not exec — keep flock fd open until launch returns; then EXIT releases.
  noxis-sideshell-launch
  exit $?
fi

# No launcher: release locks before exec so plasmawindowed does not inherit
# flock fd 9 for the window lifetime (that blocked all later toggles).
release_all_locks
trap - EXIT INT TERM HUP
exec plasmawindowed org.noxis.sideshell
