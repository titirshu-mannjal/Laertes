-- Target: Intel/NVIDIA ASUS laptop, BAT1, internal eDP-1 and Lenovo DP-1.
return {
    internal_display = "eDP-1",
    setup = function(hl)
        hl.monitor({ output = "eDP-1", mode = "1920x1080@144", position = "0x0", scale = 1.5 })
        hl.monitor({ output = "DP-1", mode = "2560x1440@59.951", position = "1280x0", scale = 1 })
    end,
}
