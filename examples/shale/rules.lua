-- What Shale has to know about the surfaces of Lattice. Copy this into M.setup() of ~/.config/shale/rules.lua,
-- before any catch-all rule.

-- Nothing to blur below these.
for _, name in ipairs({"wallpaper", "widgets", "spacer", "shadow", "screenshot", "dashboard-content", "input-catcher", "edge"}) do
    rule("quickshell-" .. name, {blur = false})
end
rule("lattice-wallpapers", {blur = false})

-- Glass: blur what is really below the visible pixels, and let the shell do its own motion.
rule("quickshell-shell", {blur_xray = "auto"})
rule("*quickshell*", {blur = true, blur_ignore_transparent = true})
config("animation.layer.quickshell*", "none")
