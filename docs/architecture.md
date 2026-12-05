# Arquitectura inicial

## Enfoque

La opción inicial es **híbrida**:

- **Quickshell + QML:** interfaz, composición visual, ventanas/widgets y animaciones.
- **Rust, de forma opcional:** servicios persistentes o lógica que se beneficie
  claramente de un proceso independiente, una API estable o un consumo medido que
  justifique implementarlo así.

No hace falta crear un backend Rust desde el primer día. La interfaz puede empezar
siendo pequeña y autónoma; añadiremos procesos auxiliares solo cuando una necesidad
real lo pida.

## Límites entre componentes

- La interfaz presenta el estado y recoge interacciones; no debería duplicar lógica
  de sistema que ya tenga una fuente fiable.
- Cada servicio auxiliar debe tener una responsabilidad concreta y una forma
  explícita de comunicarse con la interfaz.
- Preferir mecanismos existentes del escritorio y del sistema antes que sondeo
  frecuente o procesos duplicados.
- Mantener la integración específica de Niri aislada para que sea reemplazable si
  cambia el compositor.
- Si se incorporan plugins, definir primero qué pueden hacer, qué API reciben y
  cómo se activan o desactivan.

La primera barra consulta los workspaces con `niri msg --json workspaces` y luego
mantiene un proceso asíncrono para `niri msg --json event-stream`. Esta integración
se encuentra aislada en el componente de workspaces para poder cambiarla si hace
falta. No se usa un proceso Rust adicional: Quickshell administra los procesos y la
interfaz. Ver [investigación de plataforma](platform-research.md).

## Rendimiento

El lenguaje por sí solo no determina el coste. Importan también el número de
procesos, la frecuencia de actualizaciones, las animaciones, los efectos visuales y
el trabajo realizado cuando nada cambia.

- Evitar temporizadores de alta frecuencia si los datos pueden actualizarse por
  eventos.
- Compartir procesos y temporizadores entre ventanas cuando no haga falta una copia
  por monitor.
- Mantener las animaciones acotadas y evitar trabajo visual innecesario en reposo.
- Medir el uso en reposo, al abrir componentes y durante animaciones en el equipo
  objetivo.
- No reescribir un componente por intuición: identificar y medir primero el coste.

## Preguntas para resolver con prototipos

- ¿Qué versión de Quickshell y qué dependencias están disponibles o son cómodas de
  mantener en Void?
- ¿Qué interfaces ofrece Niri para las funciones que realmente necesitemos?
- ¿Qué componentes merecen estar siempre activos y cuáles conviene abrir bajo
  demanda?
- ¿La lógica que aparezca puede permanecer en QML o hay una razón demostrable para
  moverla a Rust?
- ¿Qué nivel de extensibilidad es suficiente para un proyecto personal?
