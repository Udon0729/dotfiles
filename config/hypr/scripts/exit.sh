#!/usr/bin/env bash

"$HOME/.config/hypr/ilyamiro/session" stop || true
hyprctl dispatch 'hl.dsp.exit()'
