-- Lattice keys for Shale. Copy what you want into M.setup() of ~/.config/shale/keybinds.lua.
-- `latticectl` is on PATH with the Nix package; in a clone use the path of bin/latticectl.
local L = "latticectl"

bind("super+d", L .. " launcher")
bind("super+shift+d", L .. " launcher @") -- windows
bind("super+Tab", "shalec overview toggle") -- all windows; `latticectl overview` is the band of the workspaces
bind("super+e", L .. " labels") -- a key on every window: go there
bind("super+shift+Tab", L .. " labels node {} -c") -- or close it
bind("super+a", L .. " open dashboard")
bind("super+period", L .. " open controls")
bind("super+n", L .. " open notifications")
bind("super+comma", L .. " open session")
bind("super+slash", L .. " open keys")

bind("super+alt+w", L .. " wallpapers")
bind("super+alt+e", L .. " open widgets")
bind("super+alt+v", L .. " settings 1")
bind("super+alt+p", L .. " settings 2") -- displays
bind("super+alt+x", L .. " lock")

bind("super+shift+s", L .. " screenshot region")
bind("super+ctrl+s", L .. " screenshot full")
bind("super+alt+c", L .. " screenshot pick") -- a color
bind("super+shift+r", L .. " record")
