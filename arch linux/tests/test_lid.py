"""Exercise lid policy with fake devices; never changes physical monitor state."""
from pathlib import Path
import subprocess
import unittest

ROOT = Path(__file__).resolve().parents[1]


class LidTests(unittest.TestCase):
    def test_lid_hotplug_and_reload(self):
        script = r'''local setup = dofile(arg[1])
local closed, external, disabled = false, true, false
local events, binds, changes = {}, {}, 0
io.open = function()
    return {read = function() return closed and "state: closed" or "state: open" end,
            close = function() end}
end
local hl = {}
hl.get_monitors = function()
    local monitors = {}
    if not disabled then table.insert(monitors, {name = "eDP-1"}) end
    if external then table.insert(monitors, {name = "DP-1"}) end
    return monitors
end
hl.on = function(event, callback) events[event] = callback end
hl.bind = function(key, callback, options)
    assert(options.locked)
    binds[key] = callback
end
hl.monitor = function(rule)
    assert(rule.output == "eDP-1" and rule.mode == "1920x1080@144" and rule.scale == 1.5)
    disabled = rule.disabled
    changes = changes + 1
    assert(changes < 20, "recursive monitor reconfiguration")
    events["monitor.layout_changed"]()
end
local hardware = {internal_mode = "1920x1080@144", internal_scale = 1.5}
setup(hl, hardware)
events["hyprland.start"]()
events["config.reloaded"]()
assert(not disabled)
assert(changes == 0, "open-lid startup must not reapply the configured internal monitor")
closed = true
binds["switch:on:Lid Switch"]()
assert(disabled, "docked lid close must disable internal")
external = false
events["monitor.removed"]()
assert(not disabled, "disconnect must restore a usable screen")
external = true
events["monitor.added"]()
assert(disabled, "reconnect with closed lid must disable internal")
closed = false
binds["switch:off:Lid Switch"]()
assert(not disabled, "opening lid must restore internal")
external, closed = false, true
binds["switch:on:Lid Switch"]()
assert(not disabled, "never disable the only screen")
external = true
setup(hl, hardware)
events["hyprland.start"]()
assert(disabled, "startup with lid already closed")
local before = changes
for _ = 1, 5 do events["monitor.layout_changed"]() end
assert(changes == before, "unchanged layout must not reapply rules")
'''
        subprocess.run(["lua", "-", str(ROOT / "home/.config/hypr/lid.lua")],
                       input=script, text=True, check=True, capture_output=True)
