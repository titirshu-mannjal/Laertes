-- SDDM starts its own greeter after this isolated compositor is ready.
-- No desktop autostart commands or application-launch shortcuts before login.
hl.config({
    input = { kb_layout = "us" },
    general = { border_size = 0, gaps_in = 0, gaps_out = 0 },
    decoration = { rounding = 0, shadow = { enabled = false }, blur = { enabled = false } },
    animations = { enabled = false },
    misc = { disable_hyprland_logo = false, force_default_wallpaper = 2, disable_splash_rendering = true, background_color = "rgb(11131d)", vrr = 0 },
    render = { direct_scanout = 0, cm_auto_hdr = 0, send_content_type = false },
    xwayland = { enabled = false },
    cursor = { no_hardware_cursors = 1 },
})
-- Match the desktop modes, using root-owned rules rather than user startup code.
hl.monitor({ output = "", mode = "preferred", position = "auto", scale = 1 })
hl.monitor({ output = "eDP-1", mode = "1920x1080@144", position = "0x0", scale = 1 })
hl.monitor({ output = "desc:Lenovo Group Limited R27qe Gen2", mode = "2560x1440@200", position = "auto-right", scale = 1, bitdepth = 10, cm = "srgb", vrr = 0 })

-- Match the user touchpad pointer speed.
hl.device({ name = "asuf1204:00-2808:0104-touchpad", sensitivity = -0.35 })
