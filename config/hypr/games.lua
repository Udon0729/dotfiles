-- Touhou (th06-th08 etc.) run through Wine at a fixed 640x480 (4:3).
-- A tiled window stretches the backbuffer, so keep them floating at 4:3.
hl.window_rule({
    name = "touhou-4x3",
    match = {
        class = "^th0[0-9]+\\.exe$",
    },
    float = true,
    center = true,
    size = { 1800, 1350 },
})
