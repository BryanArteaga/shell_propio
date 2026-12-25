# Investigación de plataforma: Void Linux + Quickshell + Niri

**Verificado:** 2026-12-04. Las versiones y la disponibilidad de paquetes pueden
cambiar; volver a comprobarlas al instalar.

Esta nota recoge lo necesario para empezar un prototipo, no pretende documentar
todas las capacidades de estas herramientas. Se priorizaron las fuentes oficiales.

## Resumen

- Quickshell es una shell toolkit basada en QtQuick/QML. Su documentación consultada
  corresponde a **v0.3.2**.
- El árbol oficial de paquetes de Void contiene un paquete `quickshell` con versión
  **0.3.2** en el template consultado. Eso confirma que Void mantiene la receta, pero
  no garantiza que el binario esté disponible en los repositorios activos, para
  cualquier arquitectura o mirror. Hay que comprobarlo en el equipo antes de decidir
  cómo instalar.
- Comprobación de este entorno el **2026-12-04**: `xbps-query -Rs quickshell`
  encontró `quickshell-0.3.2_1` en los repositorios configurados y `qs --version`
  respondió **0.3.2**. Niri responde como **26.04**. Esta comprobación confirma las
  versiones de este entorno, no las de otros equipos.
- `PanelWindow` es la ventana de Quickshell para barras, widgets y overlays. Usa
  layer-shell en Wayland; Niri documenta el comportamiento de estas capas.
- Niri tiene un socket IPC indicado por `NIRI_SOCKET` y un flujo de eventos que
  entrega estado inicial seguido de cambios. Esto permite evitar el sondeo continuo.
- La recomendación inicial es instalar el paquete de Void si está disponible y
  prototipar primero la interfaz en QML. No compilar Quickshell ni añadir un backend
  Rust hasta que una necesidad concreta lo justifique.

## Paquete e instalación en Void

La receta oficial de Void consultada está en
[`srcpkgs/quickshell/template`](https://github.com/void-linux/void-packages/blob/master/srcpkgs/quickshell/template).
En la consulta tenía `version=0.3.2`, se construía con CMake y Qt 6, y declaraba
`qt6-svg` como dependencia de ejecución. La receta también incluye dependencias de
compilación/funciones opcionales; normalmente no hay que instalar todas esas
dependencias para usar el paquete binario.

Primero confirmar la disponibilidad en el sistema:

```sh
xbps-query -Rs quickshell
```

Si aparece el paquete en los repositorios configurados, instalarlo con el gestor de
Void:

```sh
sudo xbps-install -S quickshell
```

Después comprobar la versión y el ejecutable:

```sh
qs --version
command -v qs
```

Si no aparece, **no** asumir que hay que compilarlo inmediatamente. Primero revisar
arquitectura, repositorios/mirror y la receta de Void más reciente. La disponibilidad
en el árbol de paquetes no es lo mismo que disponibilidad como binario en todos los
repositorios.

### Por qué preferir el paquete de Void

Quickshell upstream indica que usa APIs privadas de Qt y debe reconstruirse contra
cada release de Qt; de lo contrario puede fallar por incompatibilidades ABI. El
paquete de la distribución es la opción inicial más sencilla porque Void puede
mantener la compilación alineada con sus paquetes Qt.

Si algún día hace falta compilar desde fuente, upstream indica como dependencias
base CMake, Qt 6 base/declarative, libdrm, qt6-shadertools, spirv-tools, pkg-config
y cli11; requiere Qt 6.6 o posterior. El build también necesita habilitar/deshabilitar
opciones según las dependencias disponibles. No usar esta lista como una receta de
instalación para el usuario final.

## Configuración y ciclo de desarrollo

La guía de Quickshell indica que busca configuraciones en el subdirectorio
`quickshell` de las rutas XDG de configuración. Lo habitual es
`~/.config/quickshell/`. Una configuración puede vivir, por ejemplo, en:

```text
~/.config/quickshell/
└── shell.qml
```

También se pueden usar subdirectorios de configuración con su propio `shell.qml`.
La CLI permite escoger una configuración registrada por nombre con
`-c`/`--config` o cargar una ruta propia con `-p`/`--path`. Para iniciar este
proyecto desde su directorio durante el desarrollo:

```kdl
spawn-sh-at-startup "qs -p ~/source/shell-propio"
```

Niri documenta `spawn-sh-at-startup` como una forma de ejecutar comandos al iniciar.
Durante el desarrollo es mejor iniciar `qs` desde una terminal para ver errores y
salida, antes de añadirlo al inicio de Niri. Quickshell recarga la configuración
cuando cambian archivos (`watchFiles` está activado por defecto).

Un panel mínimo debería empezar con un `PanelWindow` y una altura explícita. Antes
de añadir widgets, confirmar que se muestra en el monitor correcto, reserva el
espacio esperado y se comporta bien al conectar/desconectar monitores.

La guía también explica `Variants` para instanciar ventanas por pantalla. Los
procesos/temporizadores que compartan datos entre monitores conviene mantenerlos
fuera de cada ventana para no crear una copia por monitor.

### Herramientas QML

Quickshell recomienda `qmlls`, el servidor de lenguaje de QML. Si lo usamos, la guía
indica crear `.qmlls.ini` junto al `shell.qml`; Quickshell lo sustituye por una
configuración administrada que depende del equipo. No se debe versionar: añadirlo a
`.gitignore` cuando el proyecto tenga uno. Algunas referencias de tipos pueden no
resolverse correctamente en el LSP.

## Integración con Niri

### Layer-shell y ventanas

Quickshell ofrece `PanelWindow` para ventanas ancladas a los bordes. En Wayland
corresponde a una superficie layer-shell; puede configurar capa, foco y zona
exclusiva. Niri documenta estas consideraciones:

- Una ventana fullscreen queda por encima de la capa `top`; solo `overlay` aparece
  por encima de fullscreen.
- Para una barra que permanezca visible por encima del Overview, usar la capa `top`.
- Las capas `bottom` y `background` tienen un comportamiento distinto de foco y se
  alejan junto con los espacios de trabajo al abrir Overview.

La barra inicial usa la capa `top`; se implementó en `components/bar/` y se sigue
probando con fullscreen, el lanzador y Overview. El blur se solicita con una regla
`layer-rule` específica para el namespace `shell-propio-bar`.

### IPC y cambios de espacio/ventana

Niri expone su socket en `NIRI_SOCKET`. `niri msg --json ...` sirve para consultar
respuestas estructuradas; el formato legible sin `--json` no es estable. El flujo
`event-stream`:

- envía primero el estado actual y después los cambios;
- evita pedir el estado repetidamente con polling;
- puede tener eventos relacionados que no sean atómicos, así que los consumidores
  deben tolerar referencias que cambien entre eventos.

La documentación de Niri describe `niri msg --json event-stream` como una
herramienta de inspección y recomienda el socket directo para integraciones más
complejas. Para la primera versión de esta barra se eligió explícitamente el proceso
CLI: `niri msg --json workspaces` carga el estado inicial y un proceso persistente
`niri msg --json event-stream` entrega los cambios. Quickshell lo ejecuta de forma
asíncrona mediante `Process`; no se usa polling ni se bloquea la interfaz.

Esta decisión se puede revisar si aparecen problemas de reconexión, consumo o
mantenimiento. En ese caso se puede volver al socket IPC directo o evaluar un
servicio Rust pequeño que lea el socket/eventos y exponga estado a la UI.

Si se usa la biblioteca Rust interna `niri-ipc`, tener en cuenta que Niri dice que
no ofrece estabilidad semver independiente del compositor. Si se consume JSON,
manejar campos/variantes nuevos de forma tolerante.

## Fuentes de datos del prototipo anterior

- **Volumen:** Quickshell expone el sink de salida predeterminado de PipeWire. La
  lectura local de `wpctl get-volume @DEFAULT_AUDIO_SINK@` respondió `1.50`, por lo
  que la interfaz muestra `150%`, que es el valor real del sink.
- **Wi-Fi:** el prototipo anterior consultaba dispositivos de `Quickshell.Networking`, filtraba por
  `DeviceType.Wifi` y usa la intensidad de la red conectada. Esto evita tomar
  interfaces virtuales (por ejemplo, bridges de contenedores) como conexión Wi-Fi.
- **Batería:** `UPower.displayDevice.percentage` en Quickshell 0.3.2 es una fracción
  de `0.0` a `1.0`, aunque el nombre de la propiedad puede parecer un porcentaje
  entero. Se multiplica por 100 para mostrarla. La consulta local de UPower indicó
  **60%** y la cápsula anterior reflejaba ese valor.
- **Espacios de trabajo y hora:** la barra nueva usa el event stream de Niri para
  los workspaces; el reloj se añadirá en una etapa posterior.

## Rendimiento: qué podemos afirmar

No se ha encontrado una medición comparable que permita afirmar que Quickshell será
más ligero que una implementación GTK/Rust en este equipo. No elegir por el lenguaje
ni por el tamaño percibido de una demo.

Las guías sí dan recomendaciones prácticas:

- usar el flujo de eventos de Niri en vez de sondear periódicamente su estado;
- evitar duplicar procesos y timers al crear una ventana por monitor;
- limitar el trabajo visual y medir el uso en reposo, al abrir componentes y durante
  animaciones;
- mantener la configuración pequeña durante las primeras mediciones.

Para memoria, la guía de compilación upstream recomienda jemalloc para reducir
fragmentación percibida del motor QML, pero no es una razón para compilar un binario
personalizado antes de medir: comprobar primero cómo está construido el paquete de
Void y observar el uso real.

## Siguiente experimento

1. Probar la top bar actual en `components/bar/` y validar workspaces, clics, fullscreen y Overview.
2. Añadir los módulos uno por uno, comprobando dependencias y errores visibles.
3. Registrar el consumo en reposo antes de agregar servicios o animaciones.

## Fuentes

- [Quickshell: instalación y configuración, v0.3.2](https://quickshell.org/docs/v0.3.2/guide/install-setup)
- [Quickshell: introducción y primer panel, v0.3.2](https://quickshell.org/docs/v0.3.2/guide/introduction)
- [Quickshell: `PanelWindow`, v0.3.2](https://quickshell.org/docs/v0.3.2/types/Quickshell/PanelWindow)
- [Quickshell: `Process`, v0.3.2](https://quickshell.org/docs/v0.3.2/types/Quickshell.Io/Process)
- [Quickshell: instrucciones de compilación](https://github.com/quickshell-mirror/quickshell/blob/master/BUILD.md)
- [Void Linux: template de Quickshell](https://github.com/void-linux/void-packages/blob/master/srcpkgs/quickshell/template)
- [Niri: IPC y event stream](https://github.com/niri-wm/niri/wiki/IPC)
- [Niri: componentes layer-shell](https://github.com/niri-wm/niri/wiki/Layer%E2%80%90Shell-Components)
- [Niri: inicio de programas](https://github.com/niri-wm/niri/wiki/Configuration:-Miscellaneous)
