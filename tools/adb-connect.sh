# Shared adb helpers for the laptop scripts. Source it after setting D="<ip>:5555".
# a/sh: adb with a timeout (override per call with T=<seconds>), so a dropped Wi-Fi link can't hang a script.
a() { timeout "${T:-60}" adb -s "$D" "$@"; }
sh() { a shell "$@"; }

unit_log() {  # <file on the unit> [logcat args]: (re)starts a background logcat there, so it survives adb dropping
  local f=$1; shift
  # own call and [l]: else pkill matches its own shell and kills it. The last run moves to /sdcard/prev_logs, unread maybe.
  sh "pkill -f '[l]ogcat .*-f $f'; mkdir -p /sdcard/prev_logs; for x in $f*; do [ -e \$x ] && mv \$x /sdcard/prev_logs/; done"
  sh "nohup logcat $* -f $f >/dev/null 2>&1 &"
}

scan_unit() {  # prints the first other host on the laptop's own /24 with adb's port open (all probed at once)
  local me net hit i
  me=$(ip -4 -o route get 1.1.1.1 2>/dev/null | grep -oE 'src [0-9.]+' | cut -d' ' -f2)
  [ -n "$me" ] || return 1
  net=${me%.*}
  hit=$(for i in $(seq 1 254); do
          [ "$net.$i" = "$me" ] || (timeout 1 bash -c "echo > /dev/tcp/$net.$i/5555" 2>/dev/null && echo "$net.$i") &
        done | head -1)
  [ -n "$hit" ] && echo "$hit"
}

connect() {  # waits up to 10 min for the unit, follows an IP change, returns 0 only with adbd running as root
  local n ip
  for n in $(seq 1 120); do
    if timeout 5 adb connect "$D" 2>&1 | grep -q 'connected to'; then
      # adb root restarts adbd; without a fresh connect the device stays "offline"
      timeout 10 adb -s "$D" root >/dev/null 2>&1 || true; sleep 3
      adb disconnect "$D" >/dev/null 2>&1 || true
      timeout 5 adb connect "$D" >/dev/null 2>&1 || true
      [ "$(T=10 sh id -u 2>/dev/null | tr -d '\r')" = 0 ] && return 0
    fi
    if (( n % 6 == 0 )) && ip=$(scan_unit) && [ "$ip:5555" != "$D" ]; then
      echo "Unit moved to $ip"; D="$ip:5555"; continue
    fi
    sleep 5
  done
  echo "Could not connect to the unit as root ($D)." >&2
  return 1
}
