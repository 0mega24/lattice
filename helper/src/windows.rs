//! A picture of every window, the ones on hidden workspaces too, for the overview.
use crate::shale::Shale;
use crate::sys::{self, Res};
use rustix::fs::Mode;
use serde_json::{Map, Value};
use std::path::Path;
use std::process::{Command, Stdio};
use std::time::Duration;

/// The windows that may be pictured: id and the name `grim -T` knows it by. Shale gives a private one black.
fn pictured(state: &Value) -> Vec<(&String, &str)> {
    let windows = state["windows"].as_object().into_iter().flatten();
    windows
        .filter(|(_, w)| w["private"] != true)
        .filter_map(|(id, w)| Some((id, w["identifier"].as_str().filter(|name| !name.is_empty())?)))
        .collect()
}

/// `windows FOLDER [SCALE]` prints {id: file} for the windows that gave a picture.
pub fn run(args: &[&str]) -> Res {
    let [dir, scale @ ..] = args else { return Err("usage: run windows FOLDER [SCALE]".into()) };
    let (dir, scale) = (Path::new(dir), scale.first().unwrap_or(&"0.35"));
    rustix::process::umask(Mode::from_raw_mode(0o077));
    std::fs::create_dir_all(dir)?;
    let shale = Shale::connect(Duration::from_secs(3))?;
    let windows = pictured(&shale.state);
    // The folder is in memory: a picture of a window that is gone would stay until the end of the session.
    for old in std::fs::read_dir(dir)?.flatten() {
        let path = old.path();
        if path.extension().is_some_and(|e| e == "png")
            && !windows.iter().any(|(_, name)| path.file_stem().is_some_and(|stem| stem == *name))
        {
            let _ = std::fs::remove_file(path);
        }
    }
    let mut jobs = Vec::new();
    for (id, name) in windows {
        let file = dir.join(format!("{name}.png"));
        let grim = Command::new("grim")
            .args(["-T", name, "-s", scale, "-l", "1"])
            .arg(&file)
            .stdout(Stdio::null())
            .stderr(Stdio::null())
            .spawn();
        if let Ok(grim) = grim {
            jobs.push((id, file, grim));
        }
    }
    let mut shots = Map::new();
    for (id, file, mut grim) in jobs {
        if !sys::ends(sys::pid(grim.id())?, Duration::from_secs(3))? {
            grim.kill()?;
        }
        if grim.wait()?.success() {
            shots.insert(id.clone(), file.to_string_lossy().into());
        }
    }
    println!("{}", Value::from(shots));
    Ok(())
}

#[cfg(test)]
mod tests {
    use super::*;
    use serde_json::json;

    #[test]
    fn a_private_window_gives_no_picture() {
        let state = json!({ "windows": {
            "5": { "identifier": "a", "private": false },
            "6": { "identifier": "b", "private": true },
            "7": { "identifier": "", "private": false },
        } });
        assert_eq!(pictured(&state), [(&"5".to_owned(), "a")]);
    }
}
