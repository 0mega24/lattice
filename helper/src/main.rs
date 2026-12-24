//! `latticectl`: the command that Shale binds and scripts call, and the helpers of the shell.
//! The shell starts a helper with `latticectl run NAME`.
mod colours;
mod ctl;
mod displays;
mod lock;
mod network;
mod picture;
mod record;
mod screenshot;
mod setup;
mod sleep;
mod spans;
mod stats;
mod sys;
mod thumbs;
mod watch;
mod wayland;
mod windows;

use std::process::ExitCode;
use sys::Res;

const HELPERS: &str = "stats network displays windows thumbs spans shalec record screenshot colours \
                       gowall reload lock-capture pam sleep-lock watch detach child";

fn helper(name: &str, args: &[&str]) -> Res<ExitCode> {
    let done = |result: Res| result.map(|()| ExitCode::SUCCESS);
    match name {
        "stats" => done(stats::run()),
        "network" => Ok(network::run(args)),
        "displays" => done(displays::run(args)),
        "windows" => done(windows::run(args)),
        "thumbs" => done(thumbs::run(args)),
        "spans" => done(spans::run(args)),
        "shalec" => Err(sys::exec(sys::shalec()?.args(args))),
        "record" => done(record::run(args)),
        "screenshot" => done(screenshot::run(args)),
        "colours" => done(colours::sync(args)),
        "reload" => done(colours::reload(args)),
        "gowall" => done(colours::gowall(args)),
        "lock-capture" => done(lock::capture(args)),
        "pam" => done(lock::print_pam(args)),
        "sleep-lock" => done(sleep::run()),
        "watch" => done(watch::run()),
        "detach" => done(sys::detached(args)),
        "child" => done(sys::child(args)),
        _ => Err(format!("unknown helper \"{name}\"; there are: {HELPERS}").into()),
    }
}

fn main() -> ExitCode {
    let args: Vec<String> = std::env::args_os().skip(1).map(|a| a.to_string_lossy().into_owned()).collect();
    let args: Vec<&str> = args.iter().map(String::as_str).collect();
    let result = match args.as_slice() {
        ["run", name, rest @ ..] => helper(name, rest),
        [] => ctl::run("launcher", &[]),
        [action, rest @ ..] => ctl::run(action, rest),
    };
    result.unwrap_or_else(|error| {
        eprintln!("latticectl: {error}");
        ExitCode::FAILURE
    })
}
