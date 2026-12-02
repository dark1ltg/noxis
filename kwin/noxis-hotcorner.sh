#!/bin/sh
# Unified Control Center toggle for Noxis.
# Signals the panel plasmoid directly via PlasmaShell.evaluateScript (zero
# background polling); falls back to standalone plasmawindowed if no panel
# plasmoid instance exists.
set -e

RUNTIME="${XDG_RUNTIME_DIR:-/tmp}"
CMDDIR="$RUNTIME/noxis"
LOCKFILE="$CMDDIR/sideshell.lock"
FLOCKFILE="$CMDDIR/sideshell.flock"
UID_NUM="$(id -u)"
mkdir -p "$CMDDIR"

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

# Hold the lock across the entire toggle/launch decision so concurrent triggers
# cannot race and spawn duplicate plasmawindowed instances.
if command -v flock >/dev/null 2>&1; then
  exec 9>"$FLOCKFILE"
  flock -n 9 || exit 0
fi

check_debounce || exit 0

close_windowed() {
  if pgrep -u "$UID_NUM" -f '[p]lasmawindowed org.noxis.sideshell' >/dev/null 2>&1; then
    pkill -u "$UID_NUM" -f '[p]lasmawindowed org.noxis.sideshell' 2>/dev/null || true
    return 0
  fi
  return 1
}

# A standalone window is open: close it and do not also toggle the panel.
if close_windowed; then
  exit 0
fi

# Toggle the panel plasmoid instantaneously via PlasmaShell.evaluateScript.
QD=""
if command -v qdbus6 >/dev/null 2>&1; then
  QD=qdbus6
elif command -v qdbus >/dev/null 2>&1; then
  QD=qdbus
fi

if [ -n "$QD" ]; then
  TOGGLE_JS='
var ps = panels();
var hit = false;
for (var i = 0; i < ps.length && !hit; ++i) {
  var ws = ps[i].widgets();
  for (var j = 0; j < ws.length; ++j) {
    if (ws[j].type === "org.noxis.sideshell") {
      ws[j].currentConfigGroup = ["General"];
      var n = parseInt(ws[j].readConfig("toggleNonce", "0"), 10);
      if (isNaN(n)) n = 0;
      ws[j].writeConfig("toggleNonce", String(n + 1));
      print("toggled");
      hit = true;
      break;
    }
  }
}
'
  out="$("$QD" org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell.evaluateScript "$TOGGLE_JS" 2>/dev/null || true)"
  case "$out" in
    *toggled*) exit 0 ;;
  esac
fi

# Close lock fd before spawning long-lived standalone launcher.
exec 9>&- 2>/dev/null || true

if command -v noxis-sideshell-launch >/dev/null 2>&1; then
  exec noxis-sideshell-launch
fi
exec plasmawindowed org.noxis.sideshell
