use std::io::{BufRead, BufReader};
use std::path::PathBuf;
use std::process::{Command, Stdio};
use std::thread;
use std::time::Duration;

use crate::protocol::{self, broadcast, json_escape, SharedStateHandle};
use crate::utils::{find_first_dir, read_trimmed};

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

pub(crate) fn spawn_brightness_thread(state: SharedStateHandle) {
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

pub(crate) fn handle_command(state: &SharedStateHandle, line: &str) {
    if let Some(pct) = protocol::extract_json_i64(line, "pct") {
        if let Some(dir) = find_first_dir("/sys/class/backlight", "") {
            if let Some(name) = dir.file_name().and_then(|n| n.to_str()) {
                let _ = Command::new("brightnessctl")
                    .args(["-d", name, "set", &format!("{}%", pct.clamp(0, 100))])
                    .output();
                let msg = read_brightness_json(Some(&dir));
                if let Ok(mut g) = state.lock() {
                    g.last_brightness = msg.clone();
                }
                protocol::broadcast(state, &msg);
            }
        }
    }
}
