//! Files, folders and other programs.
use rustix::event::{PollFd, PollFlags, Timespec, poll};
use rustix::process::{
    Pid, PidfdFlags, Signal, getppid, kill_process, pidfd_open, set_parent_process_death_signal, setsid,
    test_kill_process,
};
use std::error::Error;
use std::ffi::OsStr;
use std::fs;
use std::io::{ErrorKind, Read, Write};
use std::os::unix::fs::PermissionsExt;
use std::os::unix::process::CommandExt;
use std::path::{Path, PathBuf};
use std::process::{Command, Output, Stdio};
use std::time::Duration;

/// An error is a sentence for the user.
pub type Res<T = ()> = Result<T, Box<dyn Error>>;

/// The text of a file without the space around it; empty when it can not be read.
pub fn read(path: impl AsRef<Path>) -> String {
    fs::read(path).map(|b| String::from_utf8_lossy(&b).trim().to_owned()).unwrap_or_default()
}

pub fn number(path: impl AsRef<Path>) -> i64 {
    read(path).parse().unwrap_or(0)
}

/// The names in a folder, sorted.
pub fn names(dir: impl AsRef<Path>) -> Vec<String> {
    let Ok(entries) = fs::read_dir(dir) else { return Vec::new() };
    let mut names: Vec<String> =
        entries.flatten().map(|e| e.file_name().to_string_lossy().into_owned()).collect();
    names.sort();
    names
}

/// Replaces a file in one step, so a reader never sees a half of it.
pub fn replace(path: &Path, text: &str, mode: u32) -> Res {
    let name = path.file_name().and_then(OsStr::to_str).ok_or("not a file name")?;
    let part = path.with_file_name(format!(".{name}.{}", std::process::id()));
    let write = || {
        let mut file = fs::File::create(&part)?;
        file.set_permissions(fs::Permissions::from_mode(mode))?;
        file.write_all(text.as_bytes())?;
        file.sync_all()?;
        fs::rename(&part, path)
    };
    write().map_err(|e| {
        let _ = fs::remove_file(&part);
        format!("{}: {e}", path.display()).into()
    })
}

pub fn env(name: &str) -> Option<String> {
    std::env::var(name).ok().filter(|v| !v.is_empty())
}

pub fn home() -> PathBuf {
    env("HOME").unwrap_or_else(|| "/".into()).into()
}

pub fn config_home() -> PathBuf {
    env("XDG_CONFIG_HOME").map_or_else(|| home().join(".config"), Into::into)
}

pub fn data_home() -> PathBuf {
    env("XDG_DATA_HOME").map_or_else(|| home().join(".local/share"), Into::into)
}

pub fn cache_home() -> PathBuf {
    env("XDG_CACHE_HOME").map_or_else(|| home().join(".cache"), Into::into)
}

pub fn state_home() -> PathBuf {
    env("XDG_STATE_HOME").map_or_else(|| home().join(".local/state"), Into::into)
}

pub fn runtime_dir() -> PathBuf {
    env("XDG_RUNTIME_DIR").unwrap_or_else(|| "/tmp".into()).into()
}

/// A program on PATH.
pub fn which(name: &str) -> Option<PathBuf> {
    std::env::split_paths(&std::env::var_os("PATH")?).map(|dir| dir.join(name)).find(|p| runs(p))
}

pub fn runs(path: &Path) -> bool {
    fs::metadata(path).is_ok_and(|m| m.is_file() && m.permissions().mode() & 0o111 != 0)
}

/// The folder of the shell. The package has this program in it; a checkout has a link to it, so
/// each step of the links from the name we were called by is looked at too.
pub fn root() -> Res<PathBuf> {
    let above = |program: &Path| {
        let dir = program.parent()?.canonicalize().ok()?.parent()?.to_owned();
        dir.join("shell.qml").is_file().then_some(dir)
    };
    if let Some(dir) = std::env::current_exe().ok().and_then(|exe| above(&exe)) {
        return Ok(dir);
    }
    let name = std::env::args_os().next().map(PathBuf::from).unwrap_or_default();
    let mut program = if name.components().count() > 1 { name } else { which("latticectl").unwrap_or(name) };
    for _ in 0..8 {
        if let Some(dir) = above(&program) {
            return Ok(dir);
        }
        let Ok(next) = fs::read_link(&program) else { break };
        program = program.with_file_name("").join(next);
    }
    Err("the folder of the shell was not found; call it as bin/latticectl".into())
}

/// This program by the path that stays after an update.
pub fn myself() -> Res<Command> {
    Ok(Command::new(root()?.join("bin/latticectl")))
}

/// Quickshell. The system's own comes first: one built by Nix needs nixGL for the GPU on a system
/// that is not `NixOS`. `LATTICE_QS` is for the tests.
pub fn qs() -> Command {
    let system = Path::new("/usr/bin/qs");
    Command::new(env("LATTICE_QS").unwrap_or_else(|| if runs(system) { "/usr/bin/qs" } else { "qs" }.into()))
}

/// Quickshell as a client of a running one. Without a UTF-8 locale it prints a warning before the answer.
pub fn qs_client() -> Command {
    let mut qs = qs();
    qs.env("LC_ALL", "C.UTF-8");
    qs
}

/// Shale's own command, from PATH or from its build folder.
pub fn shalec() -> Res<Command> {
    let built = home().join("projects/shale/build/shalec/shalec");
    which("shalec")
        .or_else(|| runs(&built).then_some(built))
        .map(Command::new)
        .ok_or_else(|| "shalec is not there: build or install Shale's command".into())
}

pub fn exec(command: &mut Command) -> Box<dyn Error> {
    let error = command.exec();
    format!("{}: {error}", command.get_program().display()).into()
}

/// What a program prints, when it ends in time and without an error.
pub fn output(command: &mut Command, limit: Duration) -> Res<String> {
    let name = Path::new(command.get_program())
        .file_name()
        .map(|n| n.to_string_lossy().into_owned())
        .unwrap_or_default();
    let out = finish(command, limit).map_err(|e| format!("{name}: {e}"))?;
    if out.status.success() {
        return Ok(String::from_utf8_lossy(&out.stdout).into_owned());
    }
    let said = [out.stderr, out.stdout].map(|b| String::from_utf8_lossy(&b).trim().to_owned());
    let said = said.into_iter().find(|s| !s.is_empty());
    Err(said.unwrap_or_else(|| format!("{name} failed")).into())
}

fn finish(command: &mut Command, limit: Duration) -> Res<Output> {
    let mut child = command.stdin(Stdio::null()).stdout(Stdio::piped()).stderr(Stdio::piped()).spawn()?;
    // Read while it runs: a full pipe would stop it.
    let mut pipes = (child.stdout.take(), child.stderr.take());
    let readers = std::thread::spawn(move || {
        let mut errors = Vec::new();
        let mut text = Vec::new();
        std::thread::scope(|s| {
            s.spawn(|| pipes.1.as_mut().map(|p| p.read_to_end(&mut errors)));
            if let Some(p) = pipes.0.as_mut() {
                let _ = p.read_to_end(&mut text);
            }
        });
        (text, errors)
    });
    if !ends(pid(child.id())?, limit)? {
        child.kill()?;
        child.wait()?;
        return Err("no answer in time".into());
    }
    let status = child.wait()?;
    let (stdout, stderr) = readers.join().map_err(|_| "its output was lost")?;
    Ok(Output { status, stdout, stderr })
}

pub fn pid(id: u32) -> Res<Pid> {
    Pid::from_raw(id as i32).ok_or_else(|| "not a process".into())
}

/// Waits for a process to end, for a time at most. The kernel wakes us.
pub fn ends(pid: Pid, limit: Duration) -> Res<bool> {
    let fd = match pidfd_open(pid, PidfdFlags::empty()) {
        Err(rustix::io::Errno::SRCH) => return Ok(true),
        other => other?,
    };
    let limit = Timespec::try_from(limit)?;
    Ok(poll(&mut [PollFd::new(&fd, PollFlags::IN)], Some(&limit))? > 0)
}

pub fn alive(pid: Pid) -> bool {
    test_kill_process(pid).is_ok()
}

pub fn signal(pid: Pid, signal: Signal) {
    let _ = kill_process(pid, signal);
}

/// Starts a program that outlives this one and says nothing.
pub fn detach(command: &Command) -> Res {
    let mut own = myself()?;
    own.args(["run", "detach"]).arg(command.get_program()).args(command.get_args());
    for (name, value) in command.get_envs() {
        if let Some(value) = value {
            own.env(name, value);
        }
    }
    // The other half ends at once: waited for, it leaves nothing behind in a helper that runs for long.
    quiet(&mut own).status()?;
    Ok(())
}

/// No input, and nobody reads what it says.
pub fn quiet(command: &mut Command) -> &mut Command {
    command.stdin(Stdio::null()).stdout(Stdio::null()).stderr(Stdio::null())
}

/// `run detach PROGRAM ARGS`: the other half of [`detach`], in a session of its own.
pub fn detached(args: &[&str]) -> Res {
    let [program, rest @ ..] = args else { return Err("usage: run detach PROGRAM [ARGS]".into()) };
    setsid()?;
    Command::new(program).args(rest).spawn()?;
    Ok(())
}

/// `run child PARENT PROGRAM ARGS`: the program ends with the process that started it.
pub fn child(args: &[&str]) -> Res {
    let [parent, program, rest @ ..] = args else {
        return Err("usage: run child PARENT PROGRAM [ARGS]".into());
    };
    set_parent_process_death_signal(Some(Signal::TERM))?;
    // The kernel says nothing about a parent that was gone before that line.
    if getppid() != Some(pid(parent.parse()?)?) {
        return Err(format!("process {parent} is not the parent").into());
    }
    Err(exec(Command::new(program).args(rest)))
}

/// Local time by a `date` format.
pub fn date(format: &str) -> Res<String> {
    Ok(output(Command::new("date").arg(format!("+{format}")), Duration::from_secs(2))?.trim().to_owned())
}

/// Makes a folder that only the user can read.
pub fn private_dir(path: &Path) -> Res {
    use std::os::unix::fs::DirBuilderExt;
    match fs::DirBuilder::new().mode(0o700).create(path) {
        Err(e) if e.kind() != ErrorKind::AlreadyExists => Err(format!("{}: {e}", path.display()).into()),
        _ => Ok(()),
    }
}
