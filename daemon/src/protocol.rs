use std::env;
use std::fs;
use std::io::{BufRead, BufReader, Read, Write};
use std::os::unix::net::{UnixListener, UnixStream};
use std::path::PathBuf;
use std::sync::{Arc, Mutex};
use std::thread;

use crate::{audio, brightness, niri, wifi};

pub(crate) struct SharedState {
    clients: Vec<UnixStream>,
    pub(crate) last_niri_workspaces: String,
    pub(crate) last_niri_windows: String,
    pub(crate) last_niri_layouts: String,
    pub(crate) last_overview: bool,
    pub(crate) last_brightness: String,
    pub(crate) last_audio: String,
    pub(crate) last_audio_devices: String,
    pub(crate) last_wifi_state: String,
    pub(crate) last_metrics: String,
}

impl SharedState {
    fn new() -> Self {
        Self {
            clients: Vec::new(),
            last_niri_workspaces: String::from("[]"),
            last_niri_windows: String::from("[]"),
            last_niri_layouts: String::from("{\"names\":[],\"current_idx\":0}"),
            last_overview: false,
            last_brightness: String::new(),
            last_audio: String::new(),
            last_audio_devices: String::new(),
            last_wifi_state: String::new(),
            last_metrics: String::new(),
        }
    }
}

pub(crate) type SharedStateHandle = Arc<Mutex<SharedState>>;

fn socket_path() -> PathBuf {
    if let Ok(dir) = env::var("XDG_RUNTIME_DIR") {
        if !dir.is_empty() {
            return PathBuf::from(dir).join("shell-propio-daemon.sock");
        }
    }
    PathBuf::from("/tmp/shell-propio-daemon.sock")
}

pub(crate) fn json_escape(s: &str) -> String {
    let mut out = String::with_capacity(s.len() + 2);
    out.push('"');
    for ch in s.chars() {
        match ch {
            '"' => out.push_str("\\\""),
            '\\' => out.push_str("\\\\"),
            '\n' => out.push_str("\\n"),
            '\r' => out.push_str("\\r"),
            '\t' => out.push_str("\\t"),
            c if (c as u32) < 0x20 => {
                out.push_str(&format!("\\u{:04x}", c as u32));
            }
            c => out.push(c),
        }
    }
    out.push('"');
    out
}

pub(crate) fn broadcast(state: &SharedStateHandle, line: &str) {
    let mut guard = match state.lock() {
        Ok(g) => g,
        Err(p) => p.into_inner(),
    };
    let payload = format!("{}\n", line);
    let bytes = payload.as_bytes();
    guard
        .clients
        .retain_mut(|client| client.write_all(bytes).is_ok() && client.flush().is_ok());
}

pub(crate) fn send_snapshot_to_client(state: &SharedStateHandle, client: &mut UnixStream) {
    let guard = match state.lock() {
        Ok(g) => g,
        Err(p) => p.into_inner(),
    };
    let msgs = [
        format!(
            "{{\"type\":\"niri_workspaces\",\"data\":{}}}",
            guard.last_niri_workspaces
        ),
        format!(
            "{{\"type\":\"niri_windows\",\"data\":{}}}",
            guard.last_niri_windows
        ),
        format!(
            "{{\"type\":\"niri_layouts\",\"data\":{}}}",
            guard.last_niri_layouts
        ),
        format!(
            "{{\"type\":\"niri_overview\",\"open\":{}}}",
            guard.last_overview
        ),
        guard.last_brightness.clone(),
        guard.last_audio.clone(),
        guard.last_audio_devices.clone(),
        guard.last_wifi_state.clone(),
        guard.last_metrics.clone(),
    ];
    for msg in msgs {
        if msg.is_empty() {
            continue;
        }
        let line = format!("{}\n", msg);
        if client.write_all(line.as_bytes()).is_err() {
            return;
        }
    }
    let _ = client.flush();
}

pub(crate) fn extract_json_str(line: &str, key: &str) -> Option<String> {
    let pat = format!("\"{}\":\"", key);
    let idx = line.find(&pat)? + pat.len();
    let rest = &line[idx..];
    let mut out = String::new();
    let mut escaped = false;
    for ch in rest.chars() {
        if escaped {
            out.push(ch);
            escaped = false;
        } else if ch == '\\' {
            escaped = true;
        } else if ch == '"' {
            return Some(out);
        } else {
            out.push(ch);
        }
    }
    None
}

pub(crate) fn extract_json_i64(line: &str, key: &str) -> Option<i64> {
    let pat = format!("\"{}\":", key);
    let idx = line.find(&pat)? + pat.len();
    let rest = line[idx..].trim_start();
    let end = rest
        .find(|c: char| !c.is_ascii_digit() && c != '-')
        .unwrap_or(rest.len());
    if end == 0 {
        return None;
    }
    rest[..end].parse::<i64>().ok()
}

pub(crate) fn extract_json_object_field(line: &str, key: &str) -> Option<String> {
    let pat = format!("\"{}\":", key);
    let idx = line.find(&pat)? + pat.len();
    let rest = line[idx..].trim_start();
    let open = rest.chars().next()?;
    let close = match open {
        '{' => '}',
        '[' => ']',
        _ => return None,
    };
    let mut depth = 0i32;
    let mut in_str = false;
    let mut escaped = false;
    for (i, ch) in rest.char_indices() {
        if escaped {
            escaped = false;
            continue;
        }
        if in_str {
            if ch == '\\' {
                escaped = true;
            } else if ch == '"' {
                in_str = false;
            }
            continue;
        }
        if ch == '"' {
            in_str = true;
        } else if ch == open {
            depth += 1;
        } else if ch == close {
            depth -= 1;
            if depth == 0 {
                return Some(rest[..=i].to_string());
            }
        }
    }
    None
}

pub(crate) fn handle_client_command(state: &SharedStateHandle, line: &str) {
    let cmd = match extract_json_str(line, "cmd") {
        Some(cmd) => cmd,
        None => return,
    };

    match cmd.as_str() {
        "focus_workspace" | "switch_layout" => niri::handle_command(line, &cmd),
        "set_brightness" => brightness::handle_command(state, line),
        "adjust_volume" | "set_volume" | "toggle_mute" | "adjust_mic" | "set_mic"
        | "toggle_mic_mute" | "set_default_audio" | "refresh_audio_devices" => {
            audio::handle_command(state, line, &cmd)
        }
        "wifi_refresh" | "wifi_scan" | "wifi_toggle" | "wifi_connect" | "wifi_disconnect" => {
            wifi::handle_command(state, line, &cmd)
        }
        _ => {}
    }
}

pub(crate) fn new_shared_state() -> SharedStateHandle {
    Arc::new(Mutex::new(SharedState::new()))
}

pub(crate) fn bind_listener() -> UnixListener {
    let sock_path = socket_path();
    let _ = fs::remove_file(&sock_path);
    match UnixListener::bind(&sock_path) {
        Ok(listener) => listener,
        Err(error) => {
            eprintln!("shell-propio-daemon: cannot bind {:?}: {}", sock_path, error);
            std::process::exit(1);
        }
    }
}

pub(crate) fn serve(listener: UnixListener, state: SharedStateHandle) {
    for stream in listener.incoming().flatten() {
        let mut client_write = match stream.try_clone() {
            Ok(stream) => stream,
            Err(_) => continue,
        };
        send_snapshot_to_client(&state, &mut client_write);
        if let Ok(mut guard) = state.lock() {
            guard.clients.push(client_write);
        }

        let state_ref = Arc::clone(&state);
        thread::spawn(move || {
            let mut reader = BufReader::new(stream);
            let mut line = String::new();
            loop {
                line.clear();
                match reader.read_line(&mut line) {
                    Ok(0) | Err(_) => break,
                    Ok(_) => {
                        let trimmed = line.trim();
                        if !trimmed.is_empty() {
                            handle_client_command(&state_ref, trimmed);
                        }
                    }
                }
            }
            let mut buf = [0u8; 0];
            let _ = reader.get_mut().read(&mut buf);
        });
    }
}
