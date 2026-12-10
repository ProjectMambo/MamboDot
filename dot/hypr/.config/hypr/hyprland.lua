-- =============================================================================
-- HYPRLAND
-- =============================================================================

-- Catch-all rule for every current and hot-plugged output.
hl.monitor({
    output = "",
    mode = "preferred",
    position = "auto",
    scale = "1",
})

-- Keep the known 1080p desk display usable when NVIDIA substitutes its 640x480 fallback EDID.
hl.monitor({
    output = "DP-9",
    mode = "1920x1080@60",
    position = "auto",
    scale = "1",
})

require("variables")
require("script.monitor")
require("exec")
require("general")
require("keybinds")
require("windowrules")
