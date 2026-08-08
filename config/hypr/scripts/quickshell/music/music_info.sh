#!/usr/bin/env bash

# -----------------------------------------------------------------------------
# CACHING
# -----------------------------------------------------------------------------
source "$(dirname "${BASH_SOURCE[0]}")/../../caching.sh"
qs_ensure_cache "music"

TMP_DIR="$QS_RUN_MUSIC/covers"
STATE_FILE="$QS_STATE_MUSIC/last_state.json"

mkdir -p "$TMP_DIR"
PLACEHOLDER="$TMP_DIR/placeholder_blank.png"

# Prevent cold-boot D-Bus hangs from keeping the script alive.
# Scope every request to one selected player so Firefox's browser-integration
# player does not get mixed with Firefox itself, and Spotify can be selected
# when it is the active player.
playerctl_timed() {
    timeout 1.5 playerctl "$@"
}

PLAYER=""
STATUS="Stopped"
paused_fallback=""
while IFS= read -r candidate; do
    [ -z "$candidate" ] && continue
    candidate_status=$(playerctl_timed -p "$candidate" status 2>/dev/null || true)
    if [ "$candidate_status" = "Playing" ]; then
        PLAYER="$candidate"
        STATUS="Playing"
        break
    elif [ "$candidate_status" = "Paused" ] && [ -z "$paused_fallback" ]; then
        paused_fallback="$candidate"
    fi
done < <(playerctl_timed -l 2>/dev/null || true)

if [ -z "$PLAYER" ] && [ -n "$paused_fallback" ]; then
    PLAYER="$paused_fallback"
    STATUS="Paused"
fi

# --- 1. ENSURE PLACEHOLDER EXISTS ---
if [ ! -f "$PLACEHOLDER" ]; then
    convert -size 500x500 xc:"#313244" "$PLACEHOLDER"
fi

# --- 2. CHECK STATUS ---
if [ "$STATUS" = "Playing" ] || [ "$STATUS" = "Paused" ]; then

    # --- 3. GET INFO ---
    rawUrl=$(playerctl_timed -p "$PLAYER" metadata mpris:artUrl 2>/dev/null || true)
    title=$(playerctl_timed -p "$PLAYER" metadata xesam:title 2>/dev/null || true)
    artist=$(playerctl_timed -p "$PLAYER" metadata xesam:artist 2>/dev/null || true)
    
    if [ -n "$rawUrl" ]; then
        trackHash=$(echo "$rawUrl" | md5sum | cut -d" " -f1)
    else
        idStr="${title:-unknown}-${artist:-unknown}"
        trackHash=$(echo "$idStr" | md5sum | cut -d" " -f1)
    fi
    
    finalArt="$TMP_DIR/${trackHash}_art.jpg"
    blurPath="$TMP_DIR/${trackHash}_blur.png"
    colorPath="$TMP_DIR/${trackHash}_grad.txt"
    textPath="$TMP_DIR/${trackHash}_text.txt"
    lockFile="$TMP_DIR/${trackHash}.lock"

    displayArt="$PLACEHOLDER"
    displayBlur="$PLACEHOLDER"
    displayGrad="linear-gradient(45deg, #cba6f7, #89b4fa, #f38ba8, #cba6f7)"
    displayText="#cdd6f4"

    # --- 4. ASYNC BACKGROUND LOGIC ---
    if [ -f "$finalArt" ] && [ -s "$finalArt" ]; then
        displayArt="$finalArt"
        if [ -f "$blurPath" ]; then displayBlur="$blurPath"; fi
        if [ -f "$colorPath" ]; then displayGrad=$(cat "$colorPath"); fi
        if [ -f "$textPath" ]; then displayText=$(cat "$textPath"); fi
    else
        if [ ! -f "$lockFile" ] && [ -n "$rawUrl" ]; then
            touch "$lockFile"
            # THE FIX: We redirect standard output/error to /dev/null
            # This severs the pipe to Quickshell, preventing the 30s Qt destructor lockup.
            (
                tempArt="$TMP_DIR/${trackHash}_temp_art.jpg"
                tempBlur="$TMP_DIR/${trackHash}_temp_blur.png"

                if [[ "$rawUrl" == http* ]]; then
                    curl -s -L --max-time 10 -o "$tempArt" "$rawUrl"
                else
                    cleanPath=$(echo "$rawUrl" | sed 's/file:\/\///g')
                    if [ -f "$cleanPath" ]; then
                        cp "$cleanPath" "$tempArt"
                    else
                        cp "$PLACEHOLDER" "$tempArt"
                    fi
                fi

                if [ ! -s "$tempArt" ]; then
                    cp "$PLACEHOLDER" "$tempArt"
                fi

                isPlaceholder=$(convert "$tempArt" -format "%[hex:u.p{0,0}]" info: 2>/dev/null | cut -c1-6)
                
                if [[ "$isPlaceholder" == "313244" ]] || [[ -z "$isPlaceholder" ]]; then
                    cp "$tempArt" "$tempBlur"
                else
                    convert "$tempArt" -blur 0x20 -brightness-contrast -30x-10 "$tempBlur" 2>/dev/null
                    
                    colors=$(convert "$tempArt" -resize 50x50 -alpha off +dither -quantize RGB -colors 3 -depth 8 -format "%c" histogram:info: 2>/dev/null | grep -E -o '#[0-9A-Fa-f]{6}' | head -n 3 | tr '\n' ' ')
                    read -r -a color_array <<< "$colors"
                    
                    c1=${color_array[0]:-#cba6f7}
                    c2=${color_array[1]:-$c1}
                    c3=${color_array[2]:-$c1}
                    
                    echo "linear-gradient(45deg, $c1, $c2, $c3, $c1)" > "$colorPath"
                    
                    opp_raw=$(convert xc:"$c1" -alpha off -negate -depth 8 -format "%[hex:u]" info: 2>/dev/null | grep -E -o '[0-9A-Fa-f]{6}' | head -n 1)
                    if [ -n "$opp_raw" ]; then
                        echo "#$opp_raw" > "$textPath"
                    else
                        echo "#cdd6f4" > "$textPath"
                    fi
                fi

                mv "$tempBlur" "$blurPath"
                mv "$tempArt" "$finalArt"

                rm "$lockFile"
                (cd "$TMP_DIR" && ls -1t | tail -n +21 | xargs -r rm 2>/dev/null)
            ) </dev/null >/dev/null 2>&1 & 
            # ^^^ This is the magic line that fixes the freeze.
        fi
    fi

    # --- 5. TIMING ---
    len_micro=$(playerctl_timed -p "$PLAYER" metadata mpris:length 2>/dev/null || true)
    case "$len_micro" in
        ''|*[!0-9]*) len_micro=1000000 ;;
        0) len_micro=1000000 ;;
    esac
    len_sec=$((len_micro / 1000000))
    len_str=$(printf "%02d:%02d" $((len_sec/60)) $((len_sec%60)))

    # MPRIS exposes the position in microseconds for both Playing and Paused.
    # The old implementation only read it while Playing and reset Paused to
    # zero, so the menu lost its progress as soon as playback was paused.
    pos_micro=$(playerctl_timed -p "$PLAYER" metadata --format '{{position}}' 2>/dev/null || true)
    case "$pos_micro" in
        ''|*[!0-9]*)
            if [ -f "$STATE_FILE" ]; then
                pos_sec=$(jq -r '.pos_sec // 0' "$STATE_FILE" 2>/dev/null || echo 0)
            else
                pos_sec=0
            fi
            ;;
        *) pos_sec=$((pos_micro / 1000000)) ;;
    esac

    if [ "$STATUS" = "Playing" ]; then
        jq -n -c \
            --argjson pos_sec "$pos_sec" \
            --argjson len_sec "$len_sec" \
            '{pos_sec: $pos_sec, len_sec: $len_sec}' \
            > "$STATE_FILE"
    fi

    percent=$((pos_sec * 100 / len_sec))
    [ "$percent" -lt 0 ] && percent=0
    [ "$percent" -gt 100 ] && percent=100
    pos_str=$(printf "%02d:%02d" $((pos_sec/60)) $((pos_sec%60)))
    time_str="${pos_str} / ${len_str}"

    # --- 6. DEVICE INFO ---
    player_raw="$PLAYER"
    player_nice="${player_raw^}"

    # THE FIX: Use native WirePlumber (wpctl) instead of pactl to prevent D-Bus deadlocks
    dev_icon="󰓃"; dev_name="Speaker"
    node_name=$(timeout 0.5 wpctl inspect @DEFAULT_AUDIO_SINK@ 2>/dev/null | awk -F'"' '/node\.name/ {print $2}')
    node_desc=$(timeout 0.5 wpctl inspect @DEFAULT_AUDIO_SINK@ 2>/dev/null | awk -F'"' '/node\.description/ {print $2}')

    if [[ "$node_name" == *"bluez"* ]]; then
        dev_icon="󰂯"
        [ -n "$node_desc" ] && dev_name="$node_desc" || dev_name="Bluetooth"
    elif [[ "$node_name" == *"usb"* ]]; then
        dev_icon="󰓃"; dev_name="USB Audio"
    elif [[ "$node_name" == *"pci"* ]]; then
        dev_icon="󰓃"; dev_name="System"
    elif [ -n "$node_desc" ]; then
        dev_name="$node_desc"
    fi

    # --- 7. JSON OUTPUT ---
    jq -n -c \
        --arg title "$title" \
        --arg artist "$artist" \
        --arg status "$STATUS" \
        --arg len "$len_sec" \
        --arg pos "$pos_sec" \
        --arg len_str "$len_str" \
        --arg pos_str "$pos_str" \
        --arg time_str "$time_str" \
        --arg percent "$percent" \
        --arg source "$player_nice" \
        --arg pname "$player_raw" \
        --arg blur "$displayBlur" \
        --arg grad "$displayGrad" \
        --arg txtColor "$displayText" \
        --arg devIcon "$dev_icon" \
        --arg devName "$dev_name" \
        --arg finalArt "$displayArt" \
        '{
            title: $title,
            artist: $artist,
            status: $status,
            length: $len,
            position: $pos,
            lengthStr: $len_str,
            positionStr: $pos_str,
            timeStr: $time_str,
            percent: $percent,
            source: $source,
            playerName: $pname,
            blur: $blur,
            grad: $grad,
            textColor: $txtColor,
            deviceIcon: $devIcon,
            deviceName: $devName,
            artUrl: $finalArt
        }'

else
    # --- FALLBACK (Stopped) ---
    if [ -f "$STATE_FILE" ]; then
        last_pos_sec=$(jq -r '.pos_sec' "$STATE_FILE")
        last_len_sec=$(jq -r '.len_sec' "$STATE_FILE")
    else
        last_pos_sec=0; last_len_sec=0
    fi

    if [ -z "$last_pos_sec" ] || [ "$last_pos_sec" = "null" ]; then last_pos_sec=0; fi
    if [ -z "$last_len_sec" ] || [ "$last_len_sec" = "null" ] || [ "$last_len_sec" -eq 0 ]; then last_len_sec=1; fi

    last_percent=$((last_pos_sec * 100 / last_len_sec))
    last_pos_str=$(printf "%02d:%02d" $((last_pos_sec/60)) $((last_pos_sec%60)))
    last_len_str=$(printf "%02d:%02d" $((last_len_sec/60)) $((last_len_sec%60)))
    last_time_str="${last_pos_str} / ${last_len_str}"

    jq -n -c \
    --arg placeholder "$PLACEHOLDER" \
    --arg pos_str "$last_pos_str" \
    --arg len_str "$last_len_str" \
    --arg time_str "$last_time_str" \
    --arg percent "$last_percent" \
    '{
        title: "Not Playing",
        artist: "",
        status: "Stopped",
        percent: $percent,
        lengthStr: $len_str,
        positionStr: $pos_str,
        timeStr: $time_str,
        source: "Offline",
        playerName: "",
        blur: $placeholder,
        grad: "linear-gradient(45deg, #cba6f7, #89b4fa, #f38ba8, #cba6f7)",
        textColor: "#cdd6f4",
        deviceIcon: "󰓃",
        deviceName: "Speaker",
        artUrl: $placeholder
    }'
fi
