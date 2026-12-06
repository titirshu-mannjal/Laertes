-- Target: Intel/NVIDIA ASUS laptop, BAT1, internal eDP-1 and Lenovo monitor via NVIDIA USB-C; match EDID, not connector number.
return {
    internal_display = "eDP-1",
    internal_mode = "1920x1080@144",
    internal_scale = 1,
    setup = function(hl)
        -- shortcut: full redraw avoids NVIDIA damage artifacts; retest after driver/compositor updates.
        -- Keep the cursor setting used during successful NVIDIA output recovery.
        hl.config({ debug = { damage_tracking = 0 }, cursor = { no_hardware_cursors = 1 } })
        hl.monitor({ output = "eDP-1", mode = "1920x1080@144", position = "0x0", scale = 1 })
        hl.monitor({ output = "desc:Lenovo Group Limited R27qe Gen2", mode = "2560x1440@200", position = "auto-right", scale = 1, bitdepth = 10, cm = "srgb", vrr = 0, sdrbrightness = 1, sdrsaturation = 1 })
    end,
}
