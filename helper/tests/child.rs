//! `latticectl run child` ends its program with the process that started it.
use std::io::{BufRead, BufReader};
use std::process::{Command, Stdio};
use std::time::{Duration, Instant};

/// Gone, or a zombie that nobody has collected yet.
fn ended(pid: &str) -> bool {
    std::fs::read_to_string(format!("/proc/{pid}/stat")).is_ok_and(|s| s.contains(") Z "))
        || !std::path::Path::new(&format!("/proc/{pid}")).exists()
}

#[test]
fn it_ends_when_its_parent_is_killed() {
    let mut parent = Command::new("sh")
        .args(["-c", "\"$0\" run child $$ sleep 60 & echo $!; read line", env!("CARGO_BIN_EXE_latticectl")])
        .stdin(Stdio::piped())
        .stdout(Stdio::piped())
        .spawn()
        .unwrap();
    let mut pid = String::new();
    BufReader::new(parent.stdout.take().unwrap()).read_line(&mut pid).unwrap();
    let pid = pid.trim();
    let began = Instant::now();
    while !std::fs::read_to_string(format!("/proc/{pid}/cmdline")).unwrap_or_default().starts_with("sleep") {
        assert!(began.elapsed() < Duration::from_secs(10), "the program does not start");
        std::thread::sleep(Duration::from_millis(20));
    }
    assert!(!ended(pid));
    parent.kill().unwrap(); // SIGKILL: the parent can do nothing for it.
    parent.wait().unwrap();
    while !ended(pid) {
        if began.elapsed() > Duration::from_secs(10) {
            let _ = Command::new("kill").arg(pid).status();
            panic!("the program is still there");
        }
        std::thread::sleep(Duration::from_millis(20));
    }
}

#[test]
fn it_does_not_start_when_the_parent_is_gone() {
    let args = ["run", "child", "1", "echo", "started"];
    let out = Command::new(env!("CARGO_BIN_EXE_latticectl")).args(args).output().unwrap();
    assert!(!out.status.success() && out.stdout.is_empty(), "{out:?}");
}
