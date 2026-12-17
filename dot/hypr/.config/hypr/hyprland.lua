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

-- Use the known desk display's highest advertised Full HD mode.
hl.monitor({
    output = "DP-9",
    mode = "1920x1080@74.97",
    position = "auto",
    scale = "1",
})

require("variables")
require("script.monitor")
require("exec")
require("general")
require("keybinds")
require("windowrules")
