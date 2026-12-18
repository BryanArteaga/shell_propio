use std::io::{BufRead, BufReader};
use std::process::{Command, Stdio};
use std::thread;
use std::time::Duration;

use crate::protocol::{self, broadcast, json_escape, SharedStateHandle};

fn wpctl_volume(target: &str) -> (i64, bool) {
    let out = match Command::new("wpctl").args(["get-volume", target]).output() {
        Ok(o) if o.status.success() => String::from_utf8_lossy(&o.stdout).to_string(),
        _ => return (0, false),
    };
    let muted = out.contains("[MUTED]");
    let pct = out
        .split_whitespace()
        .nth(1)
        .and_then(|s| s.parse::<f64>().ok())
        .map(|v| (v * 100.0).round() as i64)
        .unwrap_or(0);
    (pct, muted)
}

fn read_audio_json() -> String {
    let (vol, muted) = wpctl_volume("@DEFAULT_AUDIO_SINK@");
    let (mic_vol, mic_muted) = wpctl_volume("@DEFAULT_AUDIO_SOURCE@");
    format!(
        "{{\"type\":\"audio\",\"volume\":{},\"muted\":{},\"mic_volume\":{},\"mic_muted\":{}}}",
        vol, muted, mic_vol, mic_muted
    )
}

fn publish_audio(state: &SharedStateHandle) {
    let msg = read_audio_json();
    let changed = state
        .lock()
        .map(|mut g| {
            if g.last_audio != msg {
                g.last_audio = msg.clone();
                true
            } else {
                false
            }
        })
        .unwrap_or(true);
    if changed {
        broadcast(state, &msg);
    }
}

fn read_audio_devices_json() -> String {
    let out = match Command::new("wpctl").arg("status").output() {
        Ok(o) if o.status.success() => String::from_utf8_lossy(&o.stdout).into_owned(),
        _ => return String::from("{\"type\":\"audio_devices\",\"sinks\":[],\"sources\":[]}"),
    };

    let mut sinks = Vec::new();
    let mut sources = Vec::new();
    let mut in_audio = false;
    let mut section = "";

    for line in out.lines() {
        let trimmed = line.trim();
        if trimmed == "Audio" {
            in_audio = true;
            continue;
        }
        if in_audio && (trimmed == "Video" || trimmed == "Settings") {
            break;
        }
        if !in_audio {
            continue;
        }
        if trimmed.ends_with("Sinks:") {
            section = "sinks";
            continue;
        }
        if trimmed.ends_with("Sources:") {
            section = "sources";
            continue;
        }
        if trimmed.ends_with("Filters:")
            || trimmed.ends_with("Streams:")
            || trimmed.ends_with("Devices:")
        {
            section = "";
            continue;
        }
        if section.is_empty() {
            continue;
        }

        let clean = line.trim_start_matches(|c: char| c == '│' || c.is_whitespace());
        let (active, rest) = if let Some(r) = clean.strip_prefix('*') {
            (true, r.trim_start())
        } else {
            (false, clean)
        };
        let Some(dot_idx) = rest.find('.') else {
            continue;
        };
        let id_str = rest[..dot_idx].trim();
        if id_str.is_empty() || !id_str.chars().all(|c| c.is_ascii_digit()) {
            continue;
        }
        let mut name_part = rest[dot_idx + 1..].trim();
        if let Some(vol_idx) = name_part.rfind("[vol:") {
            name_part = name_part[..vol_idx].trim();
        }
        if name_part.is_empty() {
            continue;
        }
        if section == "sources" && name_part.to_ascii_lowercase().contains(".monitor") {
            continue;
        }
        let entry = format!(
            "{{\"id\":{},\"name\":{},\"active\":{}}}",
            json_escape(id_str),
            json_escape(name_part),
            active
        );
        if section == "sinks" {
            sinks.push(entry);
        } else {
            sources.push(entry);
        }
    }

    format!(
        "{{\"type\":\"audio_devices\",\"sinks\":[{}],\"sources\":[{}]}}",
        sinks.join(","),
        sources.join(",")
    )
}

fn publish_audio_devices(state: &SharedStateHandle) {
    let msg = read_audio_devices_json();
    let changed = state
        .lock()
        .map(|mut g| {
            if g.last_audio_devices != msg {
                g.last_audio_devices = msg.clone();
                true
            } else {
                false
            }
        })
        .unwrap_or(true);
    if changed {
        broadcast(state, &msg);
    }
}

pub(crate) fn spawn_audio_thread(state: SharedStateHandle) {
    thread::spawn(move || {
        publish_audio(&state);
        publish_audio_devices(&state);
        loop {
            if let Ok(mut child) = Command::new("pactl")
                .arg("subscribe")
                .stdout(Stdio::piped())
                .stderr(Stdio::null())
                .spawn()
            {
                if let Some(stdout) = child.stdout.take() {
                    let reader = BufReader::new(stdout);
                    for line in reader.lines().map_while(Result::ok) {
                        if line.contains("sink") || line.contains("source") || line.contains("server")
                        {
                            publish_audio(&state);
                            publish_audio_devices(&state);
                        }
                    }
                }
                let _ = child.wait();
            }
            thread::sleep(Duration::from_secs(2));
        }
    });
}

pub(crate) fn handle_command(state: &SharedStateHandle, line: &str, cmd: &str) {
    match cmd {
        "adjust_volume" => {
            if let Some(delta) = protocol::extract_json_i64(line, "delta") {
                let limit = protocol::extract_json_i64(line, "limit").unwrap_or(150);
                if delta >= 0 {
                    let _ = Command::new("wpctl")
                        .args([
                            "set-volume",
                            "-l",
                            &format!("{:.2}", limit as f64 / 100.0),
                            "@DEFAULT_AUDIO_SINK@",
                            &format!("{}%+", delta),
                        ])
                        .output();
                } else {
                    let _ = Command::new("wpctl")
                        .args([
                            "set-volume",
                            "@DEFAULT_AUDIO_SINK@",
                            &format!("{}%-", -delta),
                        ])
                        .output();
                }
                publish_audio(state);
            }
        }
        "set_volume" => {
            if let Some(pct) = protocol::extract_json_i64(line, "pct") {
                let _ = Command::new("wpctl")
                    .args(["set-volume", "@DEFAULT_AUDIO_SINK@", &format!("{}%", pct.clamp(0, 150))])
                    .output();
                publish_audio(state);
            }
        }
        "toggle_mute" => {
            let _ = Command::new("wpctl")
                .args(["set-mute", "@DEFAULT_AUDIO_SINK@", "toggle"])
                .output();
            publish_audio(state);
        }
        "adjust_mic" => {
            if let Some(delta) = protocol::extract_json_i64(line, "delta") {
                if delta >= 0 {
                    let _ = Command::new("wpctl")
                        .args([
                            "set-volume",
                            "-l",
                            "1.0",
                            "@DEFAULT_AUDIO_SOURCE@",
                            &format!("{}%+", delta),
                        ])
                        .output();
                } else {
                    let _ = Command::new("wpctl")
                        .args([
                            "set-volume",
                            "@DEFAULT_AUDIO_SOURCE@",
                            &format!("{}%-", -delta),
                        ])
                        .output();
                }
                publish_audio(state);
            }
        }
        "set_mic" => {
            if let Some(pct) = protocol::extract_json_i64(line, "pct") {
                let _ = Command::new("wpctl")
                    .args(["set-volume", "@DEFAULT_AUDIO_SOURCE@", &format!("{}%", pct.clamp(0, 100))])
                    .output();
                publish_audio(state);
            }
        }
        "toggle_mic_mute" => {
            let _ = Command::new("wpctl")
                .args(["set-mute", "@DEFAULT_AUDIO_SOURCE@", "toggle"])
                .output();
            publish_audio(state);
        }
        "set_default_audio" => {
            if let Some(id) = protocol::extract_json_str(line, "id") {
                let _ = Command::new("wpctl").args(["set-default", &id]).output();
                publish_audio(state);
                publish_audio_devices(state);
            }
        }
        "refresh_audio_devices" => publish_audio_devices(state),
        _ => {}
    }
}
