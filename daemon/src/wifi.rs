use std::io::{BufRead, BufReader};
use std::process::{Command, Stdio};
use std::sync::Arc;
use std::thread;
use std::time::{Duration, Instant};

use crate::protocol::{self, broadcast, json_escape, SharedStateHandle};

fn split_nmcli_escaped(line: &str) -> Vec<String> {
    let mut fields = Vec::new();
    let mut cur = String::new();
    let mut escaped = false;
    for ch in line.chars() {
        if escaped {
            cur.push(ch);
            escaped = false;
        } else if ch == '\\' {
            escaped = true;
        } else if ch == ':' {
            fields.push(cur);
            cur = String::new();
        } else {
            cur.push(ch);
        }
    }
    fields.push(cur);
    fields
}

fn read_wifi_state_json() -> String {
    let mut profiles: Vec<(String, String, String)> = Vec::new();
    if let Ok(out) = Command::new("nmcli")
        .args(["-t", "-f", "UUID,TYPE", "connection", "show"])
        .output()
    {
        if out.status.success() {
            let text = String::from_utf8_lossy(&out.stdout);
            for line in text.lines() {
                let fields = split_nmcli_escaped(line);
                if fields.len() < 2 {
                    continue;
                }
                let uuid = fields[0].trim();
                let ctype = fields[1].trim();
                if uuid.is_empty() || (!ctype.contains("wireless") && ctype != "wifi") {
                    continue;
                }
                if let Ok(det) = Command::new("nmcli")
                    .args([
                        "-g",
                        "connection.id,802-11-wireless.ssid",
                        "connection",
                        "show",
                        "uuid",
                        uuid,
                    ])
                    .output()
                {
                    if det.status.success() {
                        let dtext = String::from_utf8_lossy(&det.stdout);
                        let mut dlines = dtext.lines();
                        let name = dlines.next().unwrap_or("").trim().to_string();
                        let ssid = dlines.next().unwrap_or("").trim().to_string();
                        if !name.is_empty() {
                            let final_ssid = if ssid.is_empty() { name.clone() } else { ssid };
                            profiles.push((name, uuid.to_string(), final_ssid));
                        }
                    }
                }
            }
        }
    }

    let mut active_profile = String::new();
    if let Ok(out) = Command::new("nmcli")
        .args([
            "-t",
            "-e",
            "yes",
            "-f",
            "NAME,UUID,TYPE",
            "connection",
            "show",
            "--active",
        ])
        .output()
    {
        if out.status.success() {
            let text = String::from_utf8_lossy(&out.stdout);
            for line in text.lines() {
                let fields = split_nmcli_escaped(line);
                if fields.len() >= 3 {
                    let ctype = fields[2].to_ascii_lowercase();
                    if ctype.contains("wireless") || ctype.contains("wifi") {
                        active_profile = fields[1].clone();
                        break;
                    }
                }
            }
        }
    }

    let mut networks_json = Vec::new();
    if let Ok(out) = Command::new("nmcli")
        .args([
            "-t",
            "-e",
            "yes",
            "-f",
            "IN-USE,SSID,SIGNAL,SECURITY",
            "device",
            "wifi",
            "list",
        ])
        .output()
    {
        if out.status.success() {
            let text = String::from_utf8_lossy(&out.stdout);
            for line in text.lines() {
                let fields = split_nmcli_escaped(line);
                if fields.len() < 4 || fields[1].is_empty() {
                    continue;
                }
                let active = fields[0] == "*";
                let ssid = &fields[1];
                let signal: i64 = fields[2].trim().parse().unwrap_or(0);
                let security = &fields[3];
                let saved = profiles
                    .iter()
                    .any(|(name, _, p_ssid)| p_ssid == ssid || name == ssid);
                networks_json.push(format!(
                    "{{\"active\":{},\"ssid\":{},\"signal\":{},\"security\":{},\"saved\":{}}}",
                    active,
                    json_escape(ssid),
                    signal,
                    json_escape(security),
                    saved
                ));
            }
        }
    }

    let profiles_json: Vec<String> = profiles
        .iter()
        .map(|(name, uuid, ssid)| {
            format!(
                "{{\"name\":{},\"uuid\":{},\"ssid\":{}}}",
                json_escape(name),
                json_escape(uuid),
                json_escape(ssid)
            )
        })
        .collect();

    format!(
        "{{\"type\":\"wifi_state\",\"networks\":[{}],\"saved_profiles\":[{}],\"active_profile\":{}}}",
        networks_json.join(","),
        profiles_json.join(","),
        json_escape(&active_profile)
    )
}

fn publish_wifi(state: &SharedStateHandle) {
    let msg = read_wifi_state_json();
    let changed = state
        .lock()
        .map(|mut g| {
            if g.last_wifi_state != msg {
                g.last_wifi_state = msg.clone();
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

pub(crate) fn spawn_wifi_thread(state: SharedStateHandle) {
    let state_poll = Arc::clone(&state);
    thread::spawn(move || loop {
        publish_wifi(&state_poll);
        thread::sleep(Duration::from_secs(20));
    });

    thread::spawn(move || loop {
        if let Ok(mut child) = Command::new("nmcli")
            .arg("monitor")
            .stdout(Stdio::piped())
            .stderr(Stdio::null())
            .spawn()
        {
            if let Some(stdout) = child.stdout.take() {
                let reader = BufReader::new(stdout);
                let mut last_refresh = Instant::now() - Duration::from_secs(10);
                for line in reader.lines().map_while(Result::ok) {
                    let lower = line.to_ascii_lowercase();
                    if (lower.contains("connect")
                        || lower.contains("disconnect")
                        || lower.contains("wifi")
                        || lower.contains("wireless")
                        || lower.contains("enabled")
                        || lower.contains("disabled"))
                        && last_refresh.elapsed() >= Duration::from_millis(350)
                    {
                        last_refresh = Instant::now();
                        publish_wifi(&state);
                    }
                }
            }
            let _ = child.wait();
        }
        thread::sleep(Duration::from_secs(3));
    });
}

pub(crate) fn handle_command(state: &SharedStateHandle, line: &str, cmd: &str) {
    match cmd {
        "wifi_refresh" => publish_wifi(state),
        "wifi_scan" => {
            let _ = Command::new("nmcli")
                .args(["device", "wifi", "rescan"])
                .output();
            publish_wifi(state);
        }
        "wifi_toggle" => {
            if let Some(target_state) = protocol::extract_json_str(line, "state") {
                let mode = if target_state == "on" { "on" } else { "off" };
                let _ = Command::new("nmcli")
                    .args(["radio", "wifi", mode])
                    .output();
                publish_wifi(state);
            }
        }
        "wifi_connect" => {
            let uuid = protocol::extract_json_str(line, "uuid").unwrap_or_default();
            let ssid = protocol::extract_json_str(line, "ssid").unwrap_or_default();
            let password = protocol::extract_json_str(line, "password").unwrap_or_default();
            if !uuid.is_empty() && password.is_empty() {
                let _ = Command::new("nmcli")
                    .args(["connection", "up", "uuid", &uuid])
                    .output();
            } else if !ssid.is_empty() {
                let mut cmd = Command::new("nmcli");
                cmd.args(["device", "wifi", "connect", &ssid]);
                if !password.is_empty() {
                    cmd.args(["password", &password]);
                }
                let _ = cmd.output();
            }
            publish_wifi(state);
        }
        "wifi_disconnect" => {
            let uuid = protocol::extract_json_str(line, "uuid").unwrap_or_default();
            let id = protocol::extract_json_str(line, "id").unwrap_or_default();
            if !uuid.is_empty() {
                let _ = Command::new("nmcli")
                    .args(["connection", "down", "uuid", &uuid])
                    .output();
            } else if !id.is_empty() {
                let _ = Command::new("nmcli")
                    .args(["connection", "down", "id", &id])
                    .output();
            }
            publish_wifi(state);
        }
        _ => {}
    }
}
