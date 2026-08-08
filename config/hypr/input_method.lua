-- Match the working Niri input-method environment without touching the
-- shared fcitx5/Mozc profile or the host's keyd JIS-to-US mapping.
hl.env("GTK_IM_MODULE", "fcitx")
hl.env("QT_IM_MODULE", "fcitx")
hl.env("XMODIFIERS", "@im=fcitx")
