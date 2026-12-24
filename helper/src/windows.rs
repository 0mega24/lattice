//! A picture of every window, the ones on hidden workspaces too, for the overview.
use crate::sys::{self, Res};
use crate::wayland;
use rustix::fs::Mode;
use serde_json::Value;
use std::path::Path;
use std::process::{Command, Stdio};
use std::time::Duration;

/// `windows FOLDER [SCALE]` prints Shale's list of windows, each with the file of its picture as `shot`.
pub fn run(args: &[&str]) -> Res {
    let [dir, scale @ ..] = args else { return Err("usage: run windows FOLDER [SCALE]".into()) };
    let (dir, scale) = (Path::new(dir), scale.first().unwrap_or(&"0.35"));
    rustix::process::umask(Mode::from_raw_mode(0o077));
    std::fs::create_dir_all(dir)?;
    let text = sys::output(sys::shalec()?.args(["query", "--windows"]), Duration::from_secs(3))?;
    let mut list: Vec<Value> = serde_json::from_str(&text).unwrap_or_default();
    let handles = wayland::windows()?;
    let named: Vec<_> = handles.iter().map(|h| (h.app_id.as_str(), h.title.as_str())).collect();
    let pairs = pair(&list, &named);
    // The folder is in memory: a picture of a window that is gone would stay until the end of the session.
    for old in std::fs::read_dir(dir)?.flatten() {
        let path = old.path();
        if path.extension().is_some_and(|e| e == "png")
            && !handles.iter().any(|h| path.file_stem().is_some_and(|name| *name == *h.identifier))
        {
            let _ = std::fs::remove_file(path);
        }
    }
    let mut jobs = Vec::new();
    for (window, at) in list.iter_mut().zip(pairs) {
        window["shot"] = "".into();
        let Some(handle) = at.map(|at| &handles[at]) else { continue };
        let file = dir.join(format!("{}.png", handle.identifier));
        let grim = Command::new("grim")
            .args(["-T", &handle.identifier, "-s", scale, "-l", "1"])
            .arg(&file)
            .stdout(Stdio::null())
            .stderr(Stdio::null())
            .spawn();
        if let Ok(grim) = grim {
            jobs.push((window, file, grim));
        }
    }
    for (window, file, mut grim) in jobs {
        if !sys::ends(sys::pid(grim.id())?, Duration::from_secs(3))? {
            grim.kill()?;
        }
        if grim.wait()?.success() {
            window["shot"] = file.to_string_lossy().into();
        }
    }
    println!("{}", Value::from(list));
    Ok(())
}

/// Which of `handles` (app and title, the newest first) each window is. Shale and the window list have no number in common: the
/// app and the title decide, then the app alone, and between equals the age, which Shale's ids count.
fn pair(list: &[Value], handles: &[(&str, &str)]) -> Vec<Option<usize>> {
    let text = |at: usize, key: &str| list[at][key].as_str().unwrap_or_default();
    let age = |at: usize| u64::from_str_radix(text(at, "id").trim_start_matches("0x"), 16).unwrap_or(0);
    let mut newest: Vec<usize> = (0..list.len()).collect();
    newest.sort_by_key(|&at| std::cmp::Reverse(age(at)));
    let mut found = vec![None; list.len()];
    for with_title in [true, false] {
        for &at in &newest {
            if found[at].is_none() {
                found[at] = (0..handles.len()).find(|&h| {
                    !found.contains(&Some(h))
                        && handles[h].0 == text(at, "app_id")
                        && (!with_title || handles[h].1 == text(at, "title"))
                });
            }
        }
    }
    found
}

#[cfg(test)]
mod tests {
    use super::*;
    use serde_json::json;

    #[test]
    fn windows_with_one_title_keep_their_own_picture() {
        let window = |id: &str, title: &str| json!({ "id": id, "app_id": "term", "title": title });
        let list = [window("0x9", ""), window("0x10", ""), window("0xa", "notes"), window("0xb", "changed")];
        let handles = [("term", ""), ("term", "since then"), ("term", "notes"), ("term", "")];
        assert_eq!(pair(&list, &handles), [Some(3), Some(0), Some(2), Some(1)]);
    }
}
