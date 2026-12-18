use std::env;
use std::io::{BufRead, BufReader, Write};
use std::os::unix::net::UnixStream;
use std::thread;
use std::time::Duration;

use crate::protocol::{
    self, broadcast, extract_json_i64, extract_json_object_field, SharedStateHandle,
};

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

fn query_niri_windows_and_workspaces(state: &SharedStateHandle) {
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

pub(crate) fn spawn_niri_thread(state: SharedStateHandle) {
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

pub(crate) fn handle_command(line: &str, cmd: &str) {
    match cmd {
        "focus_workspace" => {
            if let Some(idx) = protocol::extract_json_i64(line, "idx") {
                let _ = niri_ipc_request(&format!(
                    "{{\"Action\":{{\"FocusWorkspace\":{{\"reference\":{{\"Index\":{}}}}}}}}}",
                    idx
                ));
            }
        }
        "switch_layout" => {
            let _ = niri_ipc_request("{\"Action\":{\"SwitchLayout\":{\"layout\":\"Next\"}}}");
        }
        _ => {}
    }
}
