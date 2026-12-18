mod audio;
mod brightness;
mod metrics;
mod niri;
mod protocol;
mod utils;
mod wifi;

use std::sync::Arc;

fn main() {
    let listener = protocol::bind_listener();
    let state = protocol::new_shared_state();
    niri::spawn_niri_thread(Arc::clone(&state));
    brightness::spawn_brightness_thread(Arc::clone(&state));
    audio::spawn_audio_thread(Arc::clone(&state));
    wifi::spawn_wifi_thread(Arc::clone(&state));
    metrics::spawn_metrics_thread(Arc::clone(&state));
    protocol::serve(listener, state);
}
