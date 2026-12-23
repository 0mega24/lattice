//! Shale over its event stream (docs/stream.md in its repo), for what runs outside of the shell.
use crate::sys::{self, Res};
use serde_json::{Value, json};
use std::io::{BufRead, BufReader, Write};
use std::os::unix::net::UnixStream;
use std::path::PathBuf;
use std::time::Duration;

const PROTOCOL: u64 = 2;

pub struct Shale {
    stream: BufReader<UnixStream>,
    /// The `full` message: the state when we connected.
    pub state: Value,
}

impl Shale {
    /// `limit` is for each answer.
    pub fn connect(limit: Duration) -> Res<Self> {
        let path =
            sys::env("SHALE_STREAM").map_or_else(|| sys::runtime_dir().join("shale-stream"), PathBuf::from);
        Self::over(UnixStream::connect(path).map_err(|e| format!("Shale is not there: {e}"))?, limit)
    }

    fn over(stream: UnixStream, limit: Duration) -> Res<Self> {
        stream.set_read_timeout(Some(limit))?;
        stream.set_write_timeout(Some(limit))?;
        let mut shale = Self { stream: BufReader::new(stream), state: Value::Null };
        let protocol = shale.next("hello")?["protocol"].as_u64();
        if protocol != Some(PROTOCOL) {
            return Err(format!("Shale speaks another protocol than {PROTOCOL}").into());
        }
        shale.send(&json!({ "type": "watch" }))?;
        shale.state = shale.next("full")?;
        Ok(shale)
    }

    /// Runs a command, with the words of shalec, and gives what it prints.
    pub fn run(&mut self, args: &[&str]) -> Res<String> {
        self.send(&json!({ "type": "do", "args": args }))?;
        let done = self.next("done")?;
        let text = |key: &str| done[key].as_str().unwrap_or_default().to_owned();
        if done["ok"] == true { Ok(text("output")) } else { Err(text("error").into()) }
    }

    /// The monitors that are there.
    pub fn monitors(&self) -> impl Iterator<Item = &Value> {
        self.objects("monitors").filter(|s| s["connected"] == true)
    }

    pub fn objects(&self, kind: &str) -> impl Iterator<Item = &Value> {
        self.state[kind].as_object().into_iter().flat_map(|map| map.values())
    }

    fn send(&mut self, message: &Value) -> Res {
        Ok(self.stream.get_mut().write_all(format!("{message}\n").as_bytes())?)
    }

    /// The next message of this type; the ones before it are of no use here.
    fn next(&mut self, kind: &str) -> Res<Value> {
        loop {
            let mut line = String::new();
            let size = self.stream.read_line(&mut line).map_err(|e| format!("Shale did not answer: {e}"))?;
            if size == 0 {
                return Err("Shale closed the connection".into());
            }
            let message: Value = serde_json::from_str(&line)?;
            if message["type"] == kind {
                return Ok(message);
            }
            if message["type"] == "error" {
                return Err(message["message"].as_str().unwrap_or("Shale refused").into());
            }
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn an_answer_is_found_between_the_patches() -> Res {
        let (ours, theirs) = UnixStream::pair()?;
        // All of it is there before we ask: the kernel keeps it.
        (&theirs).write_all(
            br#"{"type":"hello","protocol":2}
{"type":"full","monitors":{"1":{"connected":true},"2":{"connected":false}}}
{"type":"patch","monitors":{"1":null}}
{"type":"done","ok":true,"output":"x"}
{"type":"done","ok":false,"error":"no such window"}
"#,
        )?;
        let mut shale = Shale::over(ours, Duration::from_secs(5))?;
        assert_eq!(shale.monitors().count(), 1);
        assert_eq!(shale.run(&["query"])?, "x");
        let error = shale.run(&["node", "9", "-f"]).err().map(|e| e.to_string());
        assert_eq!(error.as_deref(), Some("no such window"));
        drop(theirs);
        assert!(shale.run(&["query"]).is_err());
        Ok(())
    }
}
