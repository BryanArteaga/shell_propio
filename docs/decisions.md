# Registro de decisiones

Este archivo recoge decisiones vigentes y sus motivos. Una decisión puede revisarse
si un prototipo o una necesidad nueva aporta evidencia.

## D-001: empezar con una arquitectura híbrida

- **Estado:** aceptada como dirección inicial; no implica que Rust sea obligatorio.
- **Decisión:** usar Quickshell/QML para explorar la interfaz y reservar Rust para
  servicios o lógica que lo justifiquen.
- **Motivo:** el proyecto prioriza estética, iteración rápida y modularidad, sin
  descuidar el rendimiento.
- **Revisar si:** la integración, el mantenimiento o las mediciones de rendimiento
  muestran que esta separación no conviene.

## D-002: objetivo inicial Void Linux + Niri

- **Estado:** aceptada como plataforma objetivo inicial.
- **Decisión:** diseñar y probar primero en Void Linux con Niri.
- **Motivo:** es el entorno para el que se está creando la shell.
- **Revisar si:** surge una necesidad concreta de ampliar compatibilidad.

## D-003: basar la shell en investigación de proyectos públicos

- **Estado:** aceptada; referencias visuales principales elegidas.
- **Decisión:** tomar la composición modular de cápsulas de Vitrum, sin su estética
  cristalina, y la continuidad barra-panel de Caelestia para el panel de la cápsula
  central. Las cápsulas laterales permanecen independientes y sencillas.
- **Distribución:** workspaces a la izquierda; hora, fecha y reproductor en la
  cápsula central; batería, sonido, red y otros estados en cápsulas laterales. No
  mostrar recursos CPU/RAM/GPU en la barra.
- **La captura personal** queda como referencia secundaria, no especificación.
- **Motivo:** evitar improvisar una implementación sin estudiar soluciones reales,
  sus límites, dependencias y acoplamiento al compositor/distro.
- **Seguimiento:** [investigación de shells públicas](research-shell-inspiration.md).
- **Interacción acordada:** la cápsula central muestra hora, fecha y pista; el clic
  abre/cierra un panel adjunto con más fecha y controles MPRIS.

## D-004: obtener workspaces con procesos Niri

- **Estado:** provisional; revisar tras comparar integraciones Niri existentes.
- **Decisión:** consultar `niri msg --json workspaces` al arrancar y después leer
  `niri msg --json event-stream` como proceso persistente. El clic ejecuta
  `niri msg action focus-workspace <índice>`.
- **Motivo:** primer prototipo funcional. Todavía no se ha comparado con otros
  backends ni medido su manejo de ciclo de vida.
- **Revisar si:** el proceso CLI presenta problemas de reconexión, consumo o
  mantenimiento; entonces se puede volver al socket IPC directo.

## Por decidir

- Nombre e identidad visual definitiva.
- Tipografía y medidas finales después de verlo en pantalla.
- Comportamiento en fullscreen, Overview y múltiples monitores.
- Estrategia de extensiones/plugins.
- Criterios numéricos de consumo aceptable, definidos según el equipo objetivo.
