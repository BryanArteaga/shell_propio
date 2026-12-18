use std::fs;
use std::path::{Path, PathBuf};

pub(crate) fn find_first_dir(base: &str, prefix: &str) -> Option<PathBuf> {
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

pub(crate) fn read_trimmed(path: &Path) -> Option<String> {
    fs::read_to_string(path).ok().map(|s| s.trim().to_string())
}
