-- Select exactly one Hyprland shell profile.
--
-- The common compositor configuration is loaded by hyprland.lua. This file
-- only chooses the profile-owned decoration, bindings, and session hooks.
-- Keep Ilyamiro as the recovery-safe default until another profile is tested.
local active_profile = "capsule"

local available_profiles = {
    capsule = true,
    ilyamiro = true,
    meridian = true,
}

assert(
    available_profiles[active_profile],
    "Unknown Hyprland profile: " .. tostring(active_profile)
)

require("profiles." .. active_profile)
