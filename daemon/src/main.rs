use std::env;
use std::fs;
use std::io::{BufRead, BufReader, Read, Write};
use std::os::unix::net::{UnixListener, UnixStream};
use std::path::{Path, PathBuf};
use std::process::{Command, Stdio};
use std::sync::{Arc, Mutex};
use std::thread;
use std::time::{Duration, Instant};

struct SharedState {
    clients: Vec<UnixStream>,
    last_niri_workspaces: String,
    last_niri_windows: String,
    last_niri_layouts: String,
    last_overview: bool,
    last_brightness: String,
    last_audio: String,
    last_audio_devices: String,
    last_wifi_state: String,
    last_metrics: String,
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

fn socket_path() -> PathBuf {
    if let Ok(dir) = env::var("XDG_RUNTIME_DIR") {
        if !dir.is_empty() {
            return PathBuf::from(dir).join("shell-propio-daemon.sock");
        }
    }
    PathBuf::from("/tmp/shell-propio-daemon.sock")
}

fn json_escape(s: &str) -> String {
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

fn broadcast(state: &Arc<Mutex<SharedState>>, line: &str) {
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

fn send_snapshot_to_client(state: &Arc<Mutex<SharedState>>, client: &mut UnixStream) {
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

fn extract_json_str(line: &str, key: &str) -> Option<String> {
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

fn extract_json_i64(line: &str, key: &str) -> Option<i64> {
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

fn extract_json_object_field(line: &str, key: &str) -> Option<String> {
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

fn niri_ipc_request(req: &str) -> Option<String> {
    let sock = env::var("NIRI_SOCKET").ok()?;
    let mut stream = UnixStream::connect(sock).ok()?;
    let _ = stream.set_read_timeout(Some(Duration::from_secs(2)));
    stream.write_all(req.as_bytes()).ok()?;
    stream.write_all(b"\n").ok()?;
    stream.flush().ok()?;
    let mut reader = BufReader::new(stream);
    let mut line = String::new();
    reader.read_line(&mut line).ok()?;
    Some(line.trim().to_string())
}

fn query_niri_windows_and_workspaces(state: &Arc<Mutex<SharedState>>) {
    if let Some(resp) = niri_ipc_request("\"Windows\"") {
        if let Some(arr) = extract_json_object_field(&resp, "Windows") {
            if let Ok(mut g) = state.lock() {
                g.last_niri_windows = arr.clone();
            }
            broadcast(state, &format!("{{\"type\":\"niri_windows\",\"data\":{}}}", arr));
        }
    }
    if let Some(resp) = niri_ipc_request("\"Workspaces\"") {
        if let Some(arr) = extract_json_object_field(&resp, "Workspaces") {
            if let Ok(mut g) = state.lock() {
                g.last_niri_workspaces = arr.clone();
            }
            broadcast(
                state,
                &format!("{{\"type\":\"niri_workspaces\",\"data\":{}}}", arr),
            );
        }
    }
}

fn spawn_niri_thread(state: Arc<Mutex<SharedState>>) {
    thread::spawn(move || loop {
        let sock = match env::var("NIRI_SOCKET") {
            Ok(s) if !s.is_empty() => s,
            _ => {
                thread::sleep(Duration::from_secs(2));
                continue;
            }
        };

        query_niri_windows_and_workspaces(&state);
        if let Some(resp) = niri_ipc_request("\"KeyboardLayouts\"") {
            if let Some(obj) = extract_json_object_field(&resp, "KeyboardLayouts") {
                if let Ok(mut g) = state.lock() {
                    g.last_niri_layouts = obj.clone();
                }
                broadcast(
                    &state,
                    &format!("{{\"type\":\"niri_layouts\",\"data\":{}}}", obj),
                );
            }
        }

        if let Ok(mut stream) = UnixStream::connect(&sock) {
            if stream.write_all(b"\"EventStream\"\n").is_ok() && stream.flush().is_ok() {
                let reader = BufReader::new(stream);
                for line in reader.lines().map_while(Result::ok) {
                    if line.contains("\"WorkspacesChanged\"") {
                        if let Some(arr) = extract_json_object_field(&line, "workspaces") {
                            if let Ok(mut g) = state.lock() {
                                g.last_niri_workspaces = arr.clone();
                            }
                            broadcast(
                                &state,
                                &format!("{{\"type\":\"niri_workspaces\",\"data\":{}}}", arr),
                            );
                        }
                    } else if line.contains("\"WindowsChanged\"") {
                        if let Some(arr) = extract_json_object_field(&line, "windows") {
                            if let Ok(mut g) = state.lock() {
                                g.last_niri_windows = arr.clone();
                            }
                            broadcast(
                                &state,
                                &format!("{{\"type\":\"niri_windows\",\"data\":{}}}", arr),
                            );
                        }
                    } else if line.contains("\"KeyboardLayoutsChanged\"") {
                        if let Some(obj) = extract_json_object_field(&line, "keyboard_layouts") {
                            if let Ok(mut g) = state.lock() {
                                g.last_niri_layouts = obj.clone();
                            }
                            broadcast(
                                &state,
                                &format!("{{\"type\":\"niri_layouts\",\"data\":{}}}", obj),
                            );
                        }
                    } else if line.contains("\"KeyboardLayoutSwitched\"") {
                        if let Some(idx) = extract_json_i64(&line, "idx") {
                            if let Ok(mut g) = state.lock() {
                                if let Some(pos) = g.last_niri_layouts.find("\"current_idx\":") {
                                    let prefix = &g.last_niri_layouts[..pos + 14];
                                    let rest = &g.last_niri_layouts[pos + 14..];
                                    let end = rest
                                        .find(|c: char| !c.is_ascii_digit() && c != '-')
                                        .unwrap_or(rest.len());
                                    g.last_niri_layouts =
                                        format!("{}{}{}", prefix, idx, &rest[end..]);
                                }
                            }
                            broadcast(
                                &state,
                                &format!("{{\"type\":\"niri_layout_switched\",\"idx\":{}}}", idx),
                            );
                        }
                    } else if line.contains("\"OverviewOpenedOrClosed\"") {
                        let open = line.contains("\"is_open\":true");
                        if let Ok(mut g) = state.lock() {
                            g.last_overview = open;
                        }
                        broadcast(
                            &state,
                            &format!("{{\"type\":\"niri_overview\",\"open\":{}}}", open),
                        );
                    } else if line.contains("\"WorkspaceActivated\"") {
                        let wid = extract_json_i64(&line, "id").unwrap_or(-1);
                        let focused = line.contains("\"focused\":true");
                        broadcast(
                            &state,
                            &format!(
                                "{{\"type\":\"niri_workspace_activated\",\"id\":{},\"focused\":{}}}",
                                wid, focused
                            ),
                        );
                    } else if line.contains("\"WindowOpenedOrChanged\"")
                        || line.contains("\"WindowClosed\"")
                    {
                        query_niri_windows_and_workspaces(&state);
                    }
                }
            }
        }
        thread::sleep(Duration::from_millis(1200));
    });
}

fn find_first_dir(base: &str, prefix: &str) -> Option<PathBuf> {
    let entries = fs::read_dir(base).ok()?;
    let mut dirs: Vec<PathBuf> = entries
        .filter_map(Result::ok)
        .map(|e| e.path())
        .filter(|p| {
            p.file_name()
                .and_then(|n| n.to_str())
                .map(|n| prefix.is_empty() || n.starts_with(prefix))
                .unwrap_or(false)
        })
        .collect();
    dirs.sort();
    dirs.into_iter().next()
}

fn read_trimmed(path: &Path) -> Option<String> {
    fs::read_to_string(path).ok().map(|s| s.trim().to_string())
}

fn read_brightness_json(bl_dir: Option<&PathBuf>) -> String {
    if let Some(dir) = bl_dir {
        let name = dir
            .file_name()
            .and_then(|n| n.to_str())
            .unwrap_or("backlight");
        let cur: u64 = read_trimmed(&dir.join("brightness"))
            .and_then(|s| s.parse().ok())
            .unwrap_or(0);
        let max: u64 = read_trimmed(&dir.join("max_brightness"))
            .and_then(|s| s.parse().ok())
            .unwrap_or(1)
            .max(1);
        let pct = ((cur as f64 / max as f64) * 100.0).round().clamp(0.0, 100.0) as u64;
        format!(
            "{{\"type\":\"brightness\",\"present\":true,\"name\":{},\"percent\":{},\"cur\":{},\"max\":{}}}",
            json_escape(name),
            pct,
            cur,
            max
        )
    } else {
        String::from("{\"type\":\"brightness\",\"present\":false,\"name\":\"\",\"percent\":0}")
    }
}

fn spawn_brightness_thread(state: Arc<Mutex<SharedState>>) {
    thread::spawn(move || {
        let bl_dir = find_first_dir("/sys/class/backlight", "");
        let initial = read_brightness_json(bl_dir.as_ref());
        if let Ok(mut g) = state.lock() {
            g.last_brightness = initial.clone();
        }
        broadcast(&state, &initial);

        if bl_dir.is_none() {
            return;
        }

        loop {
            if let Ok(mut child) = Command::new("udevadm")
                .args(["monitor", "--kernel", "--subsystem-match=backlight"])
                .stdout(Stdio::piped())
                .stderr(Stdio::null())
                .spawn()
            {
                if let Some(stdout) = child.stdout.take() {
                    let reader = BufReader::new(stdout);
                    for line in reader.lines().map_while(Result::ok) {
                        if line.contains("backlight") {
                            let msg = read_brightness_json(bl_dir.as_ref());
                            let changed = state
                                .lock()
                                .map(|mut g| {
                                    if g.last_brightness != msg {
                                        g.last_brightness = msg.clone();
                                        true
                                    } else {
                                        false
                                    }
                                })
                                .unwrap_or(true);
                            if changed {
                                broadcast(&state, &msg);
                            }
                        }
                    }
                }
                let _ = child.wait();
            }
            thread::sleep(Duration::from_secs(2));
        }
    });
}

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

fn publish_audio(state: &Arc<Mutex<SharedState>>) {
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

fn publish_audio_devices(state: &Arc<Mutex<SharedState>>) {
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

fn spawn_audio_thread(state: Arc<Mutex<SharedState>>) {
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

fn publish_wifi(state: &Arc<Mutex<SharedState>>) {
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

fn spawn_wifi_thread(state: Arc<Mutex<SharedState>>) {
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

fn read_cpu_times() -> Option<(u64, u64)> {
    let content = fs::read_to_string("/proc/stat").ok()?;
    let line = content.lines().next()?;
    let mut parts = line.split_whitespace();
    if parts.next()? != "cpu" {
        return None;
    }
    let vals: Vec<u64> = parts.take(8).filter_map(|v| v.parse().ok()).collect();
    if vals.len() < 5 {
        return None;
    }
    let total: u64 = vals.iter().sum();
    let idle = vals[3] + vals[4];
    Some((total, idle))
}

fn read_memory_mb() -> (u64, u64) {
    let content = match fs::read_to_string("/proc/meminfo") {
        Ok(c) => c,
        Err(_) => return (0, 0),
    };
    let mut total_kb = 0u64;
    let mut avail_kb = 0u64;
    for line in content.lines() {
        if let Some(rest) = line.strip_prefix("MemTotal:") {
            total_kb = rest
                .split_whitespace()
                .next()
                .and_then(|v| v.parse().ok())
                .unwrap_or(0);
        } else if let Some(rest) = line.strip_prefix("MemAvailable:") {
            avail_kb = rest
                .split_whitespace()
                .next()
                .and_then(|v| v.parse().ok())
                .unwrap_or(0);
        }
    }
    let used_kb = total_kb.saturating_sub(avail_kb);
    (total_kb / 1024, used_kb / 1024)
}

fn read_temperature_c() -> f64 {
    if let Ok(entries) = fs::read_dir("/sys/class/thermal") {
        let mut paths: Vec<PathBuf> = entries
            .filter_map(Result::ok)
            .map(|e| e.path().join("temp"))
            .collect();
        paths.sort();
        for p in paths {
            if let Some(val) = read_trimmed(&p).and_then(|s| s.parse::<f64>().ok()) {
                return if val > 1000.0 { val / 1000.0 } else { val };
            }
        }
    }
    if let Ok(entries) = fs::read_dir("/sys/class/hwmon") {
        let mut dirs: Vec<PathBuf> = entries.filter_map(Result::ok).map(|e| e.path()).collect();
        dirs.sort();
        for d in dirs {
            for i in 1..=6 {
                let p = d.join(format!("temp{}_input", i));
                if let Some(val) = read_trimmed(&p).and_then(|s| s.parse::<f64>().ok()) {
                    return if val > 1000.0 { val / 1000.0 } else { val };
                }
            }
        }
    }
    -1.0
}

fn read_uptime() -> String {
    let secs = read_trimmed(Path::new("/proc/uptime"))
        .and_then(|s| s.split_whitespace().next()?.parse::<f64>().ok())
        .unwrap_or(0.0) as u64;
    let mins = secs / 60;
    let hours = mins / 60;
    let days = hours / 24;
    if days > 0 {
        format!("{}d {}h {}m", days, hours % 24, mins % 60)
    } else if hours > 0 {
        format!("{}h {}m", hours, mins % 60)
    } else {
        format!("{}m", mins)
    }
}

fn read_disk_gb() -> (f64, f64) {
    let out = match Command::new("df")
        .args(["-B1", "--output=size,used", "/"])
        .output()
    {
        Ok(o) if o.status.success() => String::from_utf8_lossy(&o.stdout).to_string(),
        _ => return (0.0, 0.0),
    };
    if let Some(line) = out.lines().nth(1) {
        let vals: Vec<f64> = line
            .split_whitespace()
            .filter_map(|v| v.parse().ok())
            .collect();
        if vals.len() >= 2 && vals[0] > 0.0 {
            let total = (vals[0] / 1_073_741_824.0 * 10.0).round() / 10.0;
            let used = (vals[1] / 1_073_741_824.0 * 10.0).round() / 10.0;
            return (total, used);
        }
    }
    (0.0, 0.0)
}

fn spawn_metrics_thread(state: Arc<Mutex<SharedState>>) {
    thread::spawn(move || {
        let mut last_cpu = read_cpu_times().unwrap_or((0, 0));
        let mut last_disk_check = Instant::now() - Duration::from_secs(60);
        let mut disk_cache = (0.0, 0.0);

        loop {
            let mut cpu_pct = 0u64;
            if let Some((total, idle)) = read_cpu_times() {
                let d_total = total.saturating_sub(last_cpu.0);
                let d_idle = idle.saturating_sub(last_cpu.1);
                if d_total > 0 {
                    cpu_pct = (((d_total - d_idle) as f64 / d_total as f64) * 100.0)
                        .round()
                        .clamp(0.0, 100.0) as u64;
                }
                last_cpu = (total, idle);
            }

            let (mem_total, mem_used) = read_memory_mb();
            let temp = read_temperature_c();

            let bat_dir = find_first_dir("/sys/class/power_supply", "BAT");
            let (bat_present, bat_name, bat_pct, bat_status, bat_power) =
                if let Some(ref dir) = bat_dir {
                    let name = dir
                        .file_name()
                        .and_then(|n| n.to_str())
                        .unwrap_or("")
                        .to_string();
                    let pct: i64 = read_trimmed(&dir.join("capacity"))
                        .and_then(|s| s.parse().ok())
                        .unwrap_or(0);
                    let status = read_trimmed(&dir.join("status"))
                        .unwrap_or_else(|| String::from("Unknown"));
                    let power_uw: f64 = read_trimmed(&dir.join("power_now"))
                        .and_then(|s| s.parse().ok())
                        .unwrap_or_else(|| {
                            let c: f64 = read_trimmed(&dir.join("current_now"))
                                .and_then(|s| s.parse().ok())
                                .unwrap_or(0.0);
                            let v: f64 = read_trimmed(&dir.join("voltage_now"))
                                .and_then(|s| s.parse().ok())
                                .unwrap_or(0.0);
                            (c * v) / 1_000_000.0
                        });
                    let power_w = ((power_uw.abs() / 1_000_000.0) * 100.0).round() / 100.0;
                    (true, name, pct, status, power_w)
                } else {
                    (false, String::new(), 0, String::from("Unknown"), 0.0)
                };

            if last_disk_check.elapsed() >= Duration::from_secs(30) {
                disk_cache = read_disk_gb();
                last_disk_check = Instant::now();
            }

            let uptime = read_uptime();
            let msg = format!(
                "{{\"type\":\"metrics\",\"cpu\":{},\"mem_total\":{},\"mem_used\":{},\"temp\":{:.1},\"bat_present\":{},\"bat_name\":{},\"bat_pct\":{},\"bat_status\":{},\"bat_power\":{:.2},\"disk_total\":{:.1},\"disk_used\":{:.1},\"uptime\":{}}}",
                cpu_pct,
                mem_total,
                mem_used,
                temp,
                bat_present,
                json_escape(&bat_name),
                bat_pct,
                json_escape(&bat_status),
                bat_power,
                disk_cache.0,
                disk_cache.1,
                json_escape(&uptime)
            );
            if let Ok(mut g) = state.lock() {
                g.last_metrics = msg.clone();
            }
            broadcast(&state, &msg);

            thread::sleep(Duration::from_secs(2));
        }
    });
}

fn handle_client_command(state: &Arc<Mutex<SharedState>>, line: &str) {
    let cmd = match extract_json_str(line, "cmd") {
        Some(c) => c,
        None => return,
    };

    match cmd.as_str() {
        "focus_workspace" => {
            if let Some(idx) = extract_json_i64(line, "idx") {
                let _ = niri_ipc_request(&format!(
                    "{{\"Action\":{{\"FocusWorkspace\":{{\"reference\":{{\"Index\":{}}}}}}}}}",
                    idx
                ));
            }
        }
        "switch_layout" => {
            let _ = niri_ipc_request("{\"Action\":{\"SwitchLayout\":{\"layout\":\"Next\"}}}");
        }
        "set_brightness" => {
            if let Some(pct) = extract_json_i64(line, "pct") {
                if let Some(dir) = find_first_dir("/sys/class/backlight", "") {
                    if let Some(name) = dir.file_name().and_then(|n| n.to_str()) {
                        let _ = Command::new("brightnessctl")
                            .args(["-d", name, "set", &format!("{}%", pct.clamp(0, 100))])
                            .output();
                        let msg = read_brightness_json(Some(&dir));
                        if let Ok(mut g) = state.lock() {
                            g.last_brightness = msg.clone();
                        }
                        broadcast(state, &msg);
                    }
                }
            }
        }
        "adjust_volume" => {
            if let Some(delta) = extract_json_i64(line, "delta") {
                let limit = extract_json_i64(line, "limit").unwrap_or(150);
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
            if let Some(pct) = extract_json_i64(line, "pct") {
                let _ = Command::new("wpctl")
                    .args([
                        "set-volume",
                        "@DEFAULT_AUDIO_SINK@",
                        &format!("{}%", pct.clamp(0, 150)),
                    ])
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
            if let Some(delta) = extract_json_i64(line, "delta") {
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
            if let Some(pct) = extract_json_i64(line, "pct") {
                let _ = Command::new("wpctl")
                    .args([
                        "set-volume",
                        "@DEFAULT_AUDIO_SOURCE@",
                        &format!("{}%", pct.clamp(0, 100)),
                    ])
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
            if let Some(id) = extract_json_str(line, "id") {
                let _ = Command::new("wpctl").args(["set-default", &id]).output();
                publish_audio(state);
                publish_audio_devices(state);
            }
        }
        "refresh_audio_devices" => {
            publish_audio_devices(state);
        }
        "wifi_refresh" => {
            publish_wifi(state);
        }
        "wifi_scan" => {
            let _ = Command::new("nmcli")
                .args(["device", "wifi", "rescan"])
                .output();
            publish_wifi(state);
        }
        "wifi_toggle" => {
            if let Some(target_state) = extract_json_str(line, "state") {
                let mode = if target_state == "on" { "on" } else { "off" };
                let _ = Command::new("nmcli")
                    .args(["radio", "wifi", mode])
                    .output();
                publish_wifi(state);
            }
        }
        "wifi_connect" => {
            let uuid = extract_json_str(line, "uuid").unwrap_or_default();
            let ssid = extract_json_str(line, "ssid").unwrap_or_default();
            let password = extract_json_str(line, "password").unwrap_or_default();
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
            let uuid = extract_json_str(line, "uuid").unwrap_or_default();
            let id = extract_json_str(line, "id").unwrap_or_default();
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

fn main() {
    let sock_path = socket_path();
    let _ = fs::remove_file(&sock_path);

    let listener = match UnixListener::bind(&sock_path) {
        Ok(l) => l,
        Err(e) => {
            eprintln!("shell-propio-daemon: cannot bind {:?}: {}", sock_path, e);
            std::process::exit(1);
        }
    };

    let state = Arc::new(Mutex::new(SharedState::new()));
    spawn_niri_thread(Arc::clone(&state));
    spawn_brightness_thread(Arc::clone(&state));
    spawn_audio_thread(Arc::clone(&state));
    spawn_wifi_thread(Arc::clone(&state));
    spawn_metrics_thread(Arc::clone(&state));

    for stream in listener.incoming().flatten() {
        let mut client_write = match stream.try_clone() {
            Ok(s) => s,
            Err(_) => continue,
        };
        send_snapshot_to_client(&state, &mut client_write);
        if let Ok(mut g) = state.lock() {
            g.clients.push(client_write);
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
