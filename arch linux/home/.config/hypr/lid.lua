-- Keep a usable screen across lid changes and monitor hotplug.
return function(hl, hardware)
    local internal = hardware.internal_display or "eDP-1"
    -- The base hardware rule already enables the internal display.
    local closed, applied = false, false
    local function update(state)
        if state ~= nil then closed = state else
            local file = io.open("/proc/acpi/button/lid/LID0/state", "r")
            if file then
                closed = file:read("*a"):find("closed", 1, true) ~= nil
                file:close()
            end
        end
        local external = false
        for _, monitor in ipairs(hl.get_monitors()) do
            if monitor.name ~= internal then external = true end
        end
        local disabled = closed and external
        if disabled == applied then return end
        applied = disabled
        hl.monitor({ output = internal, mode = hardware.internal_mode or "preferred",
            scale = hardware.internal_scale or 1, position = "0x0", disabled = disabled })
    end
    hl.bind("switch:on:Lid Switch", function() update(true) end, { locked = true })
    hl.bind("switch:off:Lid Switch", function() update(false) end, { locked = true })
    hl.on("hyprland.start", function() update() end)
    hl.on("config.reloaded", function() update() end)
    hl.on("monitor.added", function() update() end)
    hl.on("monitor.removed", function() update() end)
    hl.on("monitor.layout_changed", function() update() end)
end
