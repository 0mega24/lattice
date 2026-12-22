// Writes docs/config.md from data/settings.json. `make docs` runs it; tests/config.mjs fails when
// the file is stale.
import { readFileSync, writeFileSync } from "node:fs";
import { fileURLToPath } from "node:url";

const show = v => "`" + JSON.stringify(v) + "`";

function values(s) {
    if (s.choices)
        return s.choices.map(c => show(c[0])).join(", ");
    if (s.type === "number")
        return `${s.min} to ${s.max}`;
    return s.type;
}

function table(list) {
    const lines = ["| Key | Values | Default | What it does |", "|---|---|---|---|"];
    for (const s of list)
        lines.push(`| \`${s.key}\` | ${values(s)} | ${show(s.default)} | ${s.help.replaceAll("|", "\\|")} |`);
    return lines.join("\n");
}

export function render(schema) {
    const sections = [...new Set(schema.filter(s => s.section).map(s => s.section))];
    const parts = [
        "# Configuration",
        "",
        "Generated from `data/settings.json` by `make docs`. Do not edit by hand.",
        "",
        "Lattice reads four layers, each over the one before:",
        "",
        "1. The defaults below.",
        "2. `~/.config/lattice/defaults.json`: your own defaults, or the `settings` of the home-manager module.",
        "   The shell never writes it.",
        "3. `~/.config/lattice/config.json`: what you change in the settings panel (super alt v). The shell writes",
        "   only the settings that differ from layers 1 and 2.",
        "4. `~/.config/lattice/fixed.json`: final settings, from the home-manager module with",
        "   `mutableSettings = false`. The panel shows them as set in nix and does not change them.",
        "",
        "An object setting keeps the default of each key you leave out: `bar.left` alone does not change",
        "the other bar groups.",
        "",
        "The files reload while the shell runs. A value of the wrong type is skipped, and the layer below shows.",
        "In a path, `~/` is the home folder.",
        "",
        "## With Nix",
        "",
        "Every setting below is an option of the home-manager module, with its type, range and choices checked",
        "when the configuration is built:",
        "",
        "```nix",
        "{",
        "  imports = [ inputs.lattice.homeManagerModules.default ];",
        "  programs.lattice = {",
        "    enable = true;",
        "    settings = {",
        "      mode = \"dark\";",
        "      panelOpacity = 0.7;",
        "      bar = {",
        "        left = [ \"mark\" \"workspaces\" \"window\" ];",
        "        center = [ \"island\" ];",
        "        right = [ \"tray\" \"status\" \"notifications\" \"power\" ];",
        "      };",
        "    };",
        "    # mutableSettings = false; # the panel can not change what is set here",
        "  };",
        "}",
        "```"
    ];
    for (const section of sections)
        parts.push("", `## ${section[0].toUpperCase() + section.slice(1)}`, "", table(schema.filter(s => s.section === section)));
    parts.push("", "## Only in the file", "", table(schema.filter(s => !s.section)));
    return parts.join("\n") + "\n";
}

if (process.argv[1] === fileURLToPath(import.meta.url)) {
    const root = new URL("../", import.meta.url);
    const schema = JSON.parse(readFileSync(new URL("data/settings.json", root), "utf8"));
    writeFileSync(new URL("docs/config.md", root), render(schema));
}
