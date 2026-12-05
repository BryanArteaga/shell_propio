# Hoja de ruta

La hoja de ruta está organizada para validar primero lo esencial. No es una promesa
de fechas ni obliga a implementar todas las ideas.

## 0. Explorar y decidir lo mínimo

- Identificar el equipo objetivo y comprobar Quickshell/Niri disponibles.
- Probar Quickshell en Void + Niri con un `PanelWindow` mínimo.
- Elegir la top bar como primera función y acordar su dirección visual.

**Salida:** prototipo ejecutable, paquete/versiones identificados y una decisión
informada sobre la base técnica.

## 1. Investigar antes de elegir el diseño

- [x] Localizar referencias públicas de Quickshell, Niri y configuraciones de
  distintas distribuciones.
- [x] Registrar arquitectura, licencias, dependencias y límites observados.
- [x] Elegir una dirección visual inicial: cápsulas de Vitrum + continuidad de
  panel central inspirada en Caelestia, sin cristal.
- [x] Acordar la distribución general de cápsulas y excluir los indicadores de
  recursos CPU/RAM/GPU de la barra.
- [x] Definir el comportamiento cerrado/abierto de la cápsula central.
- [ ] Mapear dependencias/protocolos elegidos a paquetes y servicios de Void/runit.

**Salida:** dirección visual y contratos funcionales basados en referencias y en el
entorno real, no en una sola captura.

## 2. Adaptar el primer módulo

- [x] Rediseñar la barra con cápsulas laterales sencillas y panel adjunto solo al
  centro.
- [x] Implementar el centro con hora, fecha y controles MPRIS.
- [x] Implementar el panel de capturas para región, pantalla y ventana activa.
- [x] Hacer que el clic izquierdo inicie región directamente y añadir vista
  previa/acciones posteriores.
- [x] Añadir anotación básica en la shell: pluma, deshacer y guardar/copiar.
- [ ] Validar la interacción de clics y el comportamiento en Niri durante el uso.
- [ ] Probarlo en el escritorio real antes de añadir otros módulos.
- [ ] Investigar e implementar notificaciones después de validar la barra y el
  panel de capturas.
- [ ] Medir consumo en reposo y durante interacciones.

**Salida:** una shell pequeña, estable y útil en el día a día.

## 3. Evaluar Rust y extensibilidad

- Identificar límites o costes demostrables en la implementación actual.
- Crear un servicio Rust solo para un caso de uso concreto.
- Definir un contrato pequeño entre servicio e interfaz.
- Diseñar plugins únicamente cuando haya ejemplos de extensiones que se quieran
  soportar.

**Salida:** una decisión basada en necesidades y pruebas, no en anticipación.

## 4. Pulir y mantener

- Revisar accesibilidad visual, navegación por teclado y consistencia.
- Probar recuperación ante fallos de servicios y reinicios del compositor.
- Documentar instalación, configuración, dependencias y solución de problemas.
- Repetir mediciones después de cambios visuales o de integración importantes.

## Ideas pendientes

La barra y el panel de capturas son los primeros componentes. Notificaciones son
el siguiente objetivo; lanzador, centro de control y widgets se priorizarán después
de validar las piezas actuales.
