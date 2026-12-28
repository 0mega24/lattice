// Writes docs/config.md from data/settings.json, and the table of tools in docs/install.md from data/tools.json.
// `make docs` runs it; tests/config.mjs fails when one of them is stale.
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
        "2. `~/.config/lattice/defaults.toml`: your own defaults, or the `settings` of the home-manager module.",
        "   The shell never writes it.",
        "3. `~/.config/lattice/config.toml`: what you change in the settings panel (super alt v). The shell writes",
        "   only the settings that differ from layers 1 and 2.",
        "4. `~/.config/lattice/fixed.toml`: final settings, from the home-manager module with",
        "   `mutableSettings = false`. The panel shows them as set in nix and does not change them.",
        "",
        "An object setting keeps the default of each key you leave out: `bar.left` alone does not change",
        "the other bar groups.",
        "",
        "The files reload while the shell runs. A value of the wrong type is skipped, and the layer below shows.",
        "In a path, `~/` is the home folder.",
        "",
        "## By hand",
        "",
        "`config.toml` is plain text ([TOML](https://toml.io)): `name = value`, texts in quotes, `#` before a comment.",
        "The headings are the ones of this page. They are there for the reader: a setting also works at the top of",
        "the file, without a heading.",
        "",
        "```toml",
        "wallpaper = \"~/Pictures/dawn.jpg\"",
        "",
        "[appearance]",
        "mode = \"dark\"",
        "chosenSlant = 5   # 0 is straight",
        "pickerGap = 48",
        "",
        "[general]",
        "launcherGlass = 0.88",
        "",
        "[bar]",
        "barSize = 32",
        "left = [\"mark\", \"workspaces\", \"window\"]",
        "",
        "[wallpaperFrames]",
        "\"dawn.jpg\" = { x = 0.45, y = 0.5, zoom = 1 }",
        "```",
        "",
        "The settings panel writes to the same file and changes only the value you changed: your comments and your",
        "order stay. After a mistake the shell keeps its settings and says the line. `latticectl doctor` checks the",
        "files too. A `config.json` of an older version is taken over once and kept as `config.json.old`.",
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
        "      barOpacity = 0.7;",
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

// `page` with the table between its two marks made again.
export function withTools(page, tools) {
    const lines = ["| Command | Package in nixpkgs | For |", "|---|---|---|"];
    for (const t of tools.filter(t => !t.required))
        lines.push(`| \`${t.command}\` | ${t.nix ?? "none"} | ${t.feature.replaceAll("|", "\\|")} |`);
    return page.replace(/(<!-- tools[^>]*-->\n)[^]*?(<!-- \/tools -->)/, (_, from, to) => `${from}\n${lines.join("\n")}\n\n${to}`);
}

if (process.argv[1] === fileURLToPath(import.meta.url)) {
    const root = new URL("../", import.meta.url);
    const schema = JSON.parse(readFileSync(new URL("data/settings.json", root), "utf8"));
    writeFileSync(new URL("docs/config.md", root), render(schema));
    const install = new URL("docs/install.md", root);
    writeFileSync(install, withTools(readFileSync(install, "utf8"), JSON.parse(readFileSync(new URL("data/tools.json", root), "utf8"))));
}
