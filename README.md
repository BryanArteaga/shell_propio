# Shell personal para Void Linux + Niri

Shell de escritorio personal escrita en **Quickshell/QML**, con un **daemon auxiliar en Rust** para el estado del sistema, audio, brillo, Wi-Fi y Niri. La interfaz sigue una composición modular de cápsulas inspirada en Vitrum y la continuidad barra-panel de Caelestia, sin acabado cristalino.

## Funciones

- Barra superior con workspaces de Niri, reloj, reproductor MPRIS y bandeja del sistema.
- Panel central (notch) con fecha, calendario, reproductor y accesos rápidos.
- Cápsulas de estado para audio, batería, Wi-Fi y Bluetooth.
- Lanzador de aplicaciones, menú de energía, notificaciones, OSD, historial del portapapeles, bloqueo de pantalla y selector de fondos.
- Widgets de escritorio, editor visual y tema adaptativo a partir del fondo de pantalla.
- Daemon Rust (`daemon/`) para Niri, audio, brillo, Wi-Fi y métricas del sistema.

## Documentación

- [Visión y objetivos](docs/vision.md): qué queremos construir y qué priorizamos.
- [Arquitectura inicial](docs/architecture.md): enfoque híbrido y límites entre piezas.
- [Decisiones](docs/decisions.md): acuerdos actuales y por qué se tomaron.
- [Hoja de ruta](docs/roadmap.md): pasos pequeños desde la exploración hasta el uso diario.
- [Dirección visual](docs/visual-design.md): combinación de cápsulas y continuidad del panel central.
- [Investigación de plataforma](docs/platform-research.md): requisitos e integración con Void, Quickshell y Niri.
- [Investigación de shells públicas](docs/research-shell-inspiration.md): comparación de proyectos por arquitectura, funciones y distro.

## Requisitos

- Void Linux con Niri y Quickshell 0.3.2 o superior.
- Rust y Cargo para compilar el daemon.
- Utilidades del entorno: `niri`, `swayidle`, `nmcli`, `wpctl` o `pactl`, `bluetoothctl`, `brightnessctl` o `light`, `cliphist`, `swaybg` o `swww`, `curl` y `python3` con Pillow.
- Opcional: `scripts/measure-shell.sh` para medir el consumo de la shell.

## Inicio rápido

```bash
git clone https://github.com/BryanArteaga/shell_propio.git
cd shell_propio
cargo build --release --manifest-path daemon/Cargo.toml
qs -p "$PWD"
```

La shell busca el daemon en `daemon/target/release/shell-propio-daemon` dentro del directorio del repositorio. Para iniciarla con Niri, ejecuta el comando anterior desde la sesión o agrega `spawn-sh-at-startup "qs -p /ruta/a/shell_propio"` a la configuración de Niri.

## Configuración

Los ajustes se guardan en `~/.config/quickshell/shell_config.json` y se pueden cambiar desde la ventana de ajustes de la shell. Los fondos de pantalla se leen de `~/Pictures/Wallpapers` (con `~/Wallpapers` como alternativa si la primera carpeta no existe).

## Estado

Prototipo funcional sobre Void Linux + Niri; la interacción se sigue validando en el escritorio real. Las decisiones abiertas están en [docs/decisions.md](docs/decisions.md).

## Medición de consumo

```bash
./scripts/measure-shell.sh
```

Guía interactiva que registra el uso de CPU y memoria de Quickshell, del daemon y del sistema en distintos estados. Los CSV se guardan en `~/.local/state/shell-propio/perf`.
