#!/usr/bin/env bash
set -eu

source "$(dirname "${BASH_SOURCE[0]}")/../../caching.sh"
qs_ensure_cache "music"

state_file="$QS_STATE_MUSIC/eq_state.json"
# EasyEffects 8.x stores user presets under XDG_DATA_HOME. Older releases
# accepted ~/.config/easyeffects/output and migrate that directory on startup.
preset_dir="${XDG_DATA_HOME:-$HOME/.local/share}/easyeffects/output"
preset_file="$preset_dir/Quickshell.json"
ee_socket="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}/EasyEffectsServer"
previous_sink_file="$QS_RUN_MUSIC/previous_default_sink"
if [ ! -f "$state_file" ]; then
  printf '%s\n' '{"b1":0,"b2":0,"b3":0,"b4":0,"b5":0,"b6":0,"b7":0,"b8":0,"b9":0,"b10":0,"preset":"Flat","pending":false}' > "$state_file"
fi

save_preset() {
  jq -n -c \
    --arg b1 "$1" --arg b2 "$2" --arg b3 "$3" --arg b4 "$4" \
    --arg b5 "$5" --arg b6 "$6" --arg b7 "$7" --arg b8 "$8" \
    --arg b9 "$9" --arg b10 "${10}" --arg preset "${11}" \
    '{b1:$b1,b2:$b2,b3:$b3,b4:$b4,b5:$b5,b6:$b6,b7:$b7,b8:$b8,b9:$b9,b10:$b10,preset:$preset,pending:false}' \
    > "$state_file"
}

write_preset() {
  mkdir -p "$preset_dir"
  local tmp_file="$preset_file.tmp"
  jq -n --slurpfile state "$state_file" \
    --argjson freqs '[32,64,125,250,500,1000,2000,4000,8000,16000]' '
    def channel:
      reduce range(0; 10) as $i ({};
        .["band" + ($i|tostring)] = {
          frequency: $freqs[$i],
          gain: (($state[0]["b" + (($i + 1)|tostring)] // "0") | tonumber),
          mode: "RLC (BT)",
          mute: false,
          q: 1.0,
          slope: "x1",
          solo: false,
          type: "Bell",
          width: 4.0
        });
    {
      output: {
        blocklist: [],
        "equalizer#0": {
          balance: 0.0,
          bypass: false,
          "input-gain": 0.0,
          left: channel,
          mode: "IIR",
          "num-bands": 10,
          "output-gain": -1.0,
          "pitch-left": 0.0,
          "pitch-right": 0.0,
          right: channel,
          "split-channels": false
        },
        "plugins_order": ["equalizer#0"]
      }
    }
  ' > "$tmp_file"
  mv "$tmp_file" "$preset_file"
}

load_live_preset() {
  write_preset

  # Normally EasyEffects is kept alive by the Hyprland user service. The
  # fallback makes the shell button useful immediately after a partial reload.
  if [ ! -S "$ee_socket" ] && command -v easyeffects >/dev/null 2>&1; then
    if ! pgrep -u "$(id -u)" -x easyeffects >/dev/null 2>&1; then
      easyeffects --service-mode >/dev/null 2>&1 &
    fi
    for _ in $(seq 1 30); do
      [ -S "$ee_socket" ] && break
      sleep 0.1
    done
  fi

  if [ -S "$ee_socket" ] && command -v socat >/dev/null 2>&1; then
    # EasyEffects may start with its global bypass flag enabled. Keep the
    # output pipeline live before loading the shell preset.
    printf '%s\n' 'global_bypass:0' 'load_preset:output:Quickshell' \
      | socat -T 2 - "UNIX-CONNECT:$ee_socket" >/dev/null 2>&1 || true
    return 0
  fi

  notify-send "Equalizer unavailable" "EasyEffects is not running yet." 2>/dev/null || true
  return 1
}

route_default_sink() {
  command -v wpctl >/dev/null 2>&1 || return 0
  ee_sink_id=$(wpctl status -n 2>/dev/null \
    | awk '$3 == "easyeffects_sink" { gsub(/\./, "", $2); print $2; exit }')
  [ -n "$ee_sink_id" ] || return 0

  # Keep the pre-EasyEffects default only once per Hyprland session. This is
  # deliberately session-local so Plasma keeps its own audio routing.
  if [ ! -s "$previous_sink_file" ]; then
    wpctl inspect @DEFAULT_AUDIO_SINK@ 2>/dev/null \
      | sed -n 's/^id \([0-9][0-9]*\),.*/\1/p' \
      | head -n 1 > "$previous_sink_file"
  fi
  wpctl set-default "$ee_sink_id" >/dev/null 2>&1 || true
}

restore_default_sink() {
  if [ -s "$previous_sink_file" ] && command -v wpctl >/dev/null 2>&1; then
    saved_sink=$(head -n 1 "$previous_sink_file")
    [ -n "$saved_sink" ] && wpctl set-default "$saved_sink" >/dev/null 2>&1 || true
  fi
  rm -f "$previous_sink_file"
}

case "${1:-get}" in
  get)
    cat "$state_file"
    ;;
  set_band)
    band="${2:-1}"
    value="${3:-0}"
    case "$band" in
      1|2|3|4|5|6|7|8|9|10) ;;
      *) exit 2 ;;
    esac
    jq -c --arg value "$value" ".b$band = \$value | .preset = \"Custom\" | .pending = true" \
      "$state_file" > "$state_file.tmp"
    mv "$state_file.tmp" "$state_file"
    ;;
  apply)
    jq -c '.pending = false' "$state_file" > "$state_file.tmp"
    mv "$state_file.tmp" "$state_file"
    load_live_preset
    ;;
  preset)
    case "${2:-Flat}" in
      Flat) save_preset 0 0 0 0 0 0 0 0 0 0 Flat ;;
      Bass) save_preset 5 7 5 2 1 0 0 0 1 2 Bass ;;
      Treble) save_preset -2 -1 0 1 2 3 4 5 6 6 Treble ;;
      Vocal) save_preset -2 -1 1 3 5 5 4 2 1 0 Vocal ;;
      Pop) save_preset 2 4 2 0 1 2 4 2 1 2 Pop ;;
      Rock) save_preset 5 4 2 -1 -2 -1 2 4 5 6 Rock ;;
      Jazz) save_preset 3 3 1 1 1 1 2 1 2 3 Jazz ;;
      Classic) save_preset 0 1 2 2 2 2 1 2 3 4 Classic ;;
      *) exit 2 ;;
    esac
    load_live_preset
    ;;
  bootstrap)
    # Called once by the user service after EasyEffects has opened its socket.
    route_default_sink
    load_live_preset || true
    ;;
  restore)
    restore_default_sink
    ;;
esac
