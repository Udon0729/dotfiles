#!/usr/bin/env bash

source "$(dirname "${BASH_SOURCE[0]}")/../../caching.sh"
qs_ensure_cache "music"

# File to store the latest seek request
SEEK_FILE="$QS_RUN_MUSIC/seek_data"

# Arg mapping
command=${1:-play-pause}
arg=${2:-}
len_sec=${3:-}
player_name=${4:-}

# Fallback for player name
if [ -z "$player_name" ]; then
    paused_fallback=""
    while IFS= read -r candidate; do
        [ -z "$candidate" ] && continue
        candidate_status=$(playerctl -p "$candidate" status 2>/dev/null || true)
        if [ "$candidate_status" = "Playing" ]; then
            player_name="$candidate"
            break
        elif [ "$candidate_status" = "Paused" ] && [ -z "$paused_fallback" ]; then
            paused_fallback="$candidate"
        fi
    done < <(playerctl -l 2>/dev/null || true)
    [ -z "$player_name" ] && player_name="$paused_fallback"
fi
if [ -z "$player_name" ]; then exit 0; fi

case $command in
    "seek")
        # 1. WRITE: Save the latest target data to a file immediately.
        #    This overwrites any previous pending request.
        printf '%s\t%s\t%s\n' "$arg" "$len_sec" "$player_name" > "$SEEK_FILE"

        # 2. CHECK: Is a worker already running?
        #    We check for a specific marker we create below.
        lock_file="$QS_RUN_MUSIC/seek.lock"
        
        # If the lock file exists, a worker is already waiting to execute.
        # We just exit and let that worker pick up our new value from step 1.
        if [ -f "$lock_file" ]; then
            exit 0
        fi

        # 3. WORKER: Create the lock and run in background
        touch "$lock_file"
        
        (
            # Wait a tiny bit to gather rapid updates (Debounce)
            sleep 0.05
            
            # Read the LATEST value from the file (Step 1)
            IFS=$'\t' read -r final_arg final_len final_player < "$SEEK_FILE"
            
            # Perform the Seek Logic
            if [ -n "$final_len" ] && [ "$final_len" != "0" ]; then
                # Use AWK for math
                target_sec=$(awk -v len="$final_len" -v perc="$final_arg" 'BEGIN { printf "%.2f", (len * perc) / 100 }')
                # Execute
                playerctl -p "$final_player" position "$target_sec"
            fi
            
            # Remove lock so a new batch can start
            rm "$lock_file"
        ) & 
        
        # Exit main script immediately to free up the UI
        exit 0
        ;;
    
    "next")
        playerctl -p "$player_name" next ;;
        
    "prev")
        playerctl -p "$player_name" previous ;;
        
    "play-pause")
        playerctl -p "$player_name" play-pause ;;

    "previous")
        playerctl -p "$player_name" previous ;;
        
esac
