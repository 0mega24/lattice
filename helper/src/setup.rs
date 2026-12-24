//! `latticectl doctor`: which tools are missing and what that turns off, and are the config files
//! right. `latticectl setup [--yes]`: makes the config folder with an example config.toml, adds the autostart lines to Shale, then
//! does what `doctor` does.
use crate::lock;
use crate::sys::{self, Res};
use serde_json::Value;
use std::fs;
use std::io::Write;
use std::path::Path;
use std::process::ExitCode;

fn found(tool: &Value) -> bool {
    let Some(command) = tool["command"].as_str() else { return false };
    let data = sys::data_home();
    // A tool in a folder of its own.
    let there = |path: &str| Path::new(&path.replace("$XDG_DATA_HOME", &data.to_string_lossy())).exists();
    sys::which(command).is_some() || tool["path"].as_str().is_some_and(there)
}

/// Fails when a required tool is missing.
pub fn doctor() -> Res<ExitCode> {
    let root = sys::root()?;
    let read = |name: &str| -> Res<Vec<Value>> {
        Ok(serde_json::from_str(&fs::read_to_string(root.join("data").join(name))?)?)
    };
    let mut code = ExitCode::SUCCESS;
    for tool in read("tools.json")? {
        let (ok, required) = (found(&tool), tool["required"] == true);
        let word = |key: &str| tool[key].as_str().unwrap_or_default().to_owned();
        let state = if ok { "ok" } else { "missing" };
        let note = if required { " (required)" } else { "" };
        println!("{state:8} {:15} {}{note}", word("command"), word("feature"));
        if required && !ok {
            code = ExitCode::FAILURE;
        }
    }
    let (service, folder) = lock::pam_service(&root, Path::new("/etc/pam.d"));
    let hint = if service == "login" {
        " (on NixOS, add security.pam.services.lattice = {}; to your system config)"
    } else {
        ""
    };
    println!("{:8} {:15} the lock checks passwords with {}/{service}{hint}", "ok", "pam", folder.display());
    // The shell checks the values (config/layers.js): a wrong one falls back to the layer below.
    let settings = read("settings.json")?;
    let known = |key: &str| settings.iter().any(|s| s["key"] == key);
    let heading = |key: &str| settings.iter().any(|s| s["section"] == key);
    for name in ["defaults.toml", "config.toml", "fixed.toml"] {
        let Ok(text) = fs::read_to_string(sys::config_home().join("lattice").join(name)) else { continue };
        let data = match text.parse::<toml::Table>() {
            Ok(data) => data,
            Err(error) => {
                println!("{name}: not valid TOML, the shell keeps its last settings\n{error}");
                continue;
            }
        };
        let mut unknown = Vec::new();
        for (key, value) in &data {
            match value.as_table() {
                // `[bar]` is a heading and a setting: its own parts are not names of settings.
                Some(under) if heading(key) => {
                    unknown.extend(under.keys().filter(|k| !known(k) && !known(key)));
                }
                _ if !known(key) => unknown.push(key),
                _ => {}
            }
        }
        for key in unknown {
            println!("{name}: unknown setting \"{key}\" (see docs/config.md)");
        }
    }
    Ok(code)
}

/// Adds the lines that are missing at the end of Shale's `M.setup()`.
fn add_autostart(yes: bool) -> Res {
    let file = sys::config_home().join("shale/autostart.lua");
    let name = file.display();
    // The installed latticectl when there is one (the Nix package), else the one of this checkout.
    let ctl = sys::which("latticectl").map_or_else(|| sys::root().map(|r| r.join("bin/latticectl")), Ok)?;
    let lines = [
        ("latticectl", format!("autostart('\"{}\" start')", ctl.display())),
        (
            "cliphist store",
            "autostart(\"pgrep -f '[w]l-paste --watch cliphist' >/dev/null || wl-paste --watch cliphist store\")"
                .to_owned(),
        ),
    ];
    let list = |lines: &[&String]| lines.iter().for_each(|line| println!("    {line}"));
    let Ok(text) = fs::read_to_string(&file) else {
        println!("{name} not found. Start Lattice from your compositor with:");
        list(&lines.iter().map(|l| &l.1).collect::<Vec<_>>());
        return Ok(());
    };
    let missing: Vec<&String> = lines.iter().filter(|(mark, _)| !text.contains(mark)).map(|l| &l.1).collect();
    if missing.is_empty() {
        println!("{name}: lattice already starts from here");
        return Ok(());
    }
    let mut all: Vec<String> = text.split('\n').map(Into::into).collect();
    let start = all.iter().position(|l| l == "function M.setup()");
    let end = start.and_then(|start| Some(start + all[start..].iter().position(|l| l == "end")?));
    let Some(end) = end else {
        println!("{name}: no \"function M.setup()\" block. Add these lines to it:");
        list(&missing);
        return Ok(());
    };
    println!("{name}: add at the end of M.setup():");
    list(&missing);
    if !yes {
        print!("Write it? [y/N] ");
        std::io::stdout().flush()?;
        let mut answer = String::new();
        std::io::stdin().read_line(&mut answer)?;
        if !answer.trim().eq_ignore_ascii_case("y") {
            return Ok(());
        }
    }
    all.splice(end..end, missing.iter().map(|line| format!("    {line}")));
    Ok(fs::write(&file, all.join("\n"))?)
}

pub fn setup(args: &[&str]) -> Res<ExitCode> {
    let folder = sys::config_home().join("lattice");
    fs::create_dir_all(&folder)?;
    let config = folder.join("config.toml");
    if !config.exists() {
        // Read and write, not copy: files in the Nix store are read-only.
        fs::write(&config, fs::read(sys::root()?.join("examples/config.toml"))?)?;
        println!("{}: made from examples/config.toml", config.display());
    }
    add_autostart(args.contains(&"--yes"))?;
    println!();
    doctor()
}
