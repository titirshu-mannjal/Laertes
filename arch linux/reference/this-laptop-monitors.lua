local function laptopDisplay(disabled)
    hl.monitor({ output = "eDP-1", mode = "preferred", position = "0x0", scale = 1, disabled = disabled })
end
local lid = io.open("/proc/acpi/button/lid/LID/state", "r")
local lidClosed = false
if lid then
    lidClosed = lid:read("*a"):match("closed") ~= nil
    lid:close()
end
laptopDisplay(lidClosed)
hl.monitor({ output = "HDMI-A-1", mode = "2560x1440@59.95", position = "3360x0", scale = 1 })
-- The home Lenovo sits beside the laptop; the office HDMI display follows the portrait monitor.
hl.monitor({ output = "desc:Lenovo Group Limited R27qe Gen2 UTP07W6M", mode = "2560x1440@59.95", position = "1920x0", scale = 1 })
hl.monitor({ output = "DP-1", mode = "2560x1440@59.95", position = "1920x0", scale = 1, transform = 1 })
hl.monitor({ output = "", mode = "preferred", position = "auto-right", scale = "auto" })

hl.workspace_rule({ workspace = "1", monitor = "DP-1", default = true })
hl.workspace_rule({ workspace = "2", monitor = "HDMI-A-1", default = true })
hl.workspace_rule({ workspace = "3", monitor = "eDP-1", default = true })
