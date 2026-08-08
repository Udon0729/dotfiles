-- Keep xdg-desktop-portal tied to this direct Hyprland session.
--
-- The systemd user manager persists while switching between SDDM sessions.
-- Without this reset, a portal process started in Hyprland can remain bound
-- to the old Hyprland environment after logging into Niri or Plasma.

local portalScript =
    os.getenv("HOME") .. "/.config/hypr/scripts/portal-session"

hl.on("hyprland.start", function()
    hl.exec_cmd(portalScript .. " start")
end)

hl.on("hyprland.shutdown", function()
    hl.exec_cmd(portalScript .. " stop")
end)
