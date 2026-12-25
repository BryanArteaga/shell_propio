# Investigación: shells públicas para adaptar a Void + Niri

**Consulta:** 2026-12-04. Esta investigación compara ideas de proyectos públicos;
no propone copiar sus implementaciones ni instalar otra shell. Las ramas y
dependencias cambian: comprobar el estado de cada upstream antes de reutilizar
patrones o herramientas.

## Conclusión inicial

No hay que elegir una captura como especificación ni trasplantar una shell completa.
Conviene comparar cómo proyectos reales separan barra, servicios, notificaciones,
capturas, configuración e integración con el compositor; después definir una shell
propia que use Niri y los paquetes disponibles en Void.

Las referencias más útiles para este equipo son:

- **Dux Shell / DankMaterialShell:** referencia técnica de integración con Niri y
  soporte declarado para Void. Combina QML/Quickshell con un backend Go.
- **Caelestia Shell:** referencia visual y de composición de módulos Quickshell.
  Su configuración está muy unida a Hyprland; la idea visual puede inspirar, pero
  no se debe asumir que su integración se traslada directamente a Niri.
- **Noctalia:** referencia de alcance, configuración, notificaciones y UX de
  capturas. El upstream consultado actualmente es una implementación nativa
  Wayland/OpenGL, no una base Quickshell/QML.
- **fedora-dots:** ejemplo de despliegue/configuración de Niri con Noctalia en
  Fedora; es una referencia de integración del escritorio, no una implementación
  reutilizable de shell.

## Comparación

| Proyecto | Stack/alcance observado | Plataforma o distribución | Qué investigar para este proyecto |
| --- | --- | --- | --- |
| [Dux Shell (antes DankMaterialShell)](https://github.com/duxlabs-dev/dux-shell) | Quickshell/QML más backend Go; enumera paneles, módulos, servicios y plugins. Su README de backend describe integraciones Wayland/DBus. | Declara Arch, Fedora, Debian, Ubuntu, openSUSE, Gentoo y Void. Su instalador de Void depende de repositorios XBPS propios. Tiene módulos/pruebas de Niri y subsistema de capturas nativo. | Cómo aislar el backend del QML, tratar Niri como backend de compositor y resolver capturas con `wlr-screencopy`. No adoptar Go ni su instalador hasta demostrar que hacen falta. |
| [Caelestia Shell](https://github.com/caelestia-dots/shell) | Quickshell/QML, servicios, tokens de diseño, barra, popouts y módulos configurables. Licencia GPL-3.0. | Paquetes AUR y Nix; la shell consulta APIs de Hyprland en módulos de barra y workspaces. Sus instrucciones listan dependencias considerables y herramientas como `swappy`. | Inspiración para composición, estados, popouts, configuración de widgets y jerarquía visual. No copiar código ni acoplar la shell propia a Hyprland/CLI de Caelestia. |
| [Noctalia](https://github.com/noctalia-dev/noctalia) | El README upstream consultado describe una shell nativa Wayland/OpenGL con barras, launcher, notificaciones, bloqueo, widgets, IPC y plugins; licencia MIT. | Varios compositores, incluyendo Niri; el upstream ofrece backends específicos según capacidades del compositor. | Ideas de experiencia y contratos de configuración/funciones: acciones de barra, DND, historial y política de capturas compartida. Confirmar la versión concreta antes de aplicar algo: su arquitectura actual difiere del prototipo QML previo. |
| [fedora-dots](https://github.com/rXelelo/fedora-dots) | Configuración de escritorio con archivos Niri y configuración de Noctalia. | Fedora; Niri + Noctalia. | Organización de archivos, inicio y configuración del compositor en un entorno real. La configuración de Fedora no determina los nombres de paquetes ni servicios de Void. |
| [Vitrum Shell](https://github.com/LanisOff/vitrum-shell) | Proyecto Quickshell centrado en Niri; el árbol público incluye servicios y módulos de barra, notificaciones y capturas. | Niri; verificar instrucciones y dependencias de su rama antes de tomarla como port. | Referencia específica para contrastar patrones Niri/Quickshell con Dux y evitar depender de APIs exclusivas de Hyprland. |

## Hallazgos por función

### Barra y workspaces

- Caelestia hace configurable la lista de entradas de barra y separa el renderizado
  de workspaces de la interacción con el compositor. Ofrece estilos y estados
  distintos para workspaces enfocados, ocupados, vacíos y urgentes.
- Noctalia documenta estilos de workspace configurables, labels, tooltips,
  separadores y selección por monitor. Esto sugiere que las preferencias deben ser
  opcionales, pero que la primera configuración personal debe seguir siendo simple.
- Dux mantiene pruebas de estado/foco de workspaces Niri. Es una fuente más
  pertinente que inferir el comportamiento de Niri a partir de código Hyprland.
- Para la shell propia: mantener los componentes visuales pequeños y aislar la
  fuente de estado/acciones de Niri. Probar los eventos reales antes de fijar la
  forma definitiva de los indicadores.

### Notificaciones

- Noctalia separa notificaciones entrantes, toasts visibles, DND e historial. DND
  oculta/suprime los toasts sin borrar el historial; es un comportamiento claro
  para tomar como referencia.
- Dux incluye servicio y componentes separados para los toasts, centro e historial.
- Antes de reemplazar al daemon actual del sistema, averiguar quién posee
  `org.freedesktop.Notifications`, cómo se muestran acciones, urgencia, timeout,
  iconos e imágenes, y dónde se persiste el historial.
- Para una primera versión personal en Void, evaluar primero el servicio de
  notificaciones de Quickshell y la coexistencia con el daemon existente. No
  iniciar un segundo daemon que compita por el mismo nombre D-Bus.

### Capturas

- Noctalia expone una política común para widget e IPC: región o pantalla completa,
  destino, formato, portapapeles y cancelación. Su documentación usa
  `wlr-screencopy` cuando el compositor lo ofrece y define selección para varios
  monitores.
- Dux implementa captura con el protocolo `wlr-screencopy`, superficies overlay,
  escala fraccionaria, transformaciones de salida y casos específicos del
  compositor. Es una señal de que un selector de región robusto es más que lanzar
  un comando con coordenadas.
- En este equipo `grim`, `slurp` y `brightnessctl` están instalados. Son una opción
  mínima para captura en Niri; hay que verificar guardado, cancelación,
  portapapeles y escala fraccionaria antes de dar el flujo por validado.
- El primer panel propio usa `slurp` + `grim` para regiones y las acciones nativas
  de Niri para pantalla y ventana; evita implementar un cliente `wlr-screencopy`
  de bajo nivel antes de que exista una necesidad clara. El panel ya está
  implementado, pero todavía requiere validación interactiva.
- El clic izquierdo inicia directamente el overlay de región, y el derecho abre
  las alternativas de captura. La vista posterior ofrece copiar/abrir y acceso
  a carpeta; un editor QML propio ofrece pluma, deshacer y exportación anotada.
  Sigue pendiente comprobar las escalas de salida y validar el flujo en Niri.

### Servicios y distribución

- Los proyectos con soporte en varias distribuciones resuelven diferencias de
  servicios por backends/adaptadores, no suponiendo que todos usan
  NetworkManager, systemd o las mismas rutas.
- El soporte de Void de Dux depende de repositorios XBPS de terceros: sirve como
  precedente y fuente de paquetes, pero no equivale a que todos sus componentes
  estén disponibles en los repositorios oficiales de Void.
- Caelestia enumera bastantes dependencias y algunas versiones de Quickshell
  concretas. Evitar heredar esa pila completa; identificar qué módulos usa el
  usuario y mapear cada herramienta a paquetes y servicios presentes en su Void.
- La política local debe respetar runit; no convertir recetas systemd de otras
  distros en supuestos del proyecto.

## Principios de adaptación

1. **Investigar primero:** para cada módulo, registrar una o dos referencias,
   comportamiento deseado, datos/protocolos requeridos y paquetes disponibles en
   Void.
2. **Inspirarse, no trasplantar:** reutilizar conceptos de UX y límites de
   componentes; escribir implementación propia y respetar las licencias upstream.
3. **Separar compositor y sistema:** Niri para workspaces/ventanas/acciones;
   interfaces estándar o servicios del sistema para notificaciones, audio, red,
   batería y capturas.
4. **No asumir una distro:** documentar claramente cualquier dependencia de
   NetworkManager/iwd, PipeWire, UPower, systemd/runit o herramientas opcionales.
5. **Construir por módulos verificables:** primero escoger referencias y contrato
   funcional; después implementar y probar en el escritorio real.
6. **Usar la captura como referencia visual solamente:** no inferir a partir de
   ella la arquitectura, densidad final, widgets obligatorios ni backend.

## Estado de nuestro prototipo

La barra del proyecto (`shell.qml` y `components/bar/`) es un prototipo ejecutable
que conserva la dirección visual acordada; sus interacciones se siguen validando en
el escritorio real. Las notificaciones ya cuentan con componentes propios en
`components/notifications/`.

**Dirección visual acordada después de la investigación:** usar la distribución
modular de cápsulas de Vitrum sin cristal y reservar la continuidad visual de
barra-panel inspirada en Caelestia para la cápsula central de hora/fecha/reproductor.
Las cápsulas laterales de workspaces y estado del sistema quedan sencillas e
independientes. Ver [dirección visual](visual-design.md).

## Fuentes consultadas

- [Dux Shell README](https://github.com/duxlabs-dev/dux-shell) y
  [backend: interfaces y distribuciones](https://github.com/duxlabs-dev/dux-shell/blob/master/core/README.md)
- [Dux Shell: módulo de capturas](https://github.com/duxlabs-dev/dux-shell/tree/master/core/internal/screenshot)
- [Caelestia Shell README](https://github.com/caelestia-dots/shell) y
  [Bar.qml](https://github.com/caelestia-dots/shell/blob/main/modules/bar/Bar.qml)
- [Caelestia: workspaces de barra](https://github.com/caelestia-dots/shell/tree/main/modules/bar/components/workspaces)
- [Noctalia README](https://github.com/noctalia-dev/noctalia) y documentación de
  [workspaces](https://docs.noctalia.dev/noctalia/bar/widgets/workspaces/),
  [notificaciones](https://docs.noctalia.dev/noctalia/bar/widgets/notifications/),
  [capturas](https://docs.noctalia.dev/noctalia/bar/widgets/screenshot/) e
  [historial/DND](https://docs.noctalia.dev/noctalia/services/notifications/)
- [Fedora Niri + Noctalia dotfiles](https://github.com/rXelelo/fedora-dots)
- [Vitrum Shell para Niri](https://github.com/LanisOff/vitrum-shell)

