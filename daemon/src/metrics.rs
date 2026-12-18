use std::fs;
use std::path::{Path, PathBuf};
use std::process::Command;
use std::thread;
use std::time::{Duration, Instant};

use crate::protocol::{broadcast, json_escape, SharedStateHandle};
use crate::utils::{find_first_dir, read_trimmed};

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

pub(crate) fn spawn_metrics_thread(state: SharedStateHandle) {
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
