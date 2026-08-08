-- Graphical display layout editor shared with the Niri session.

hl.bind(
    "SUPER + SHIFT + M",
    hl.dsp.exec_cmd("nwg-displays")
)

hl.window_rule({
    name = "nwg-displays",
    match = {
        class = "nwg-displays",
    },
    float = true,
    center = true,
    size = { 900, 520 },
})
