# Shell personal para Void Linux + Niri

Proyecto de una shell de escritorio personal: estética cuidada, funciones útiles y
consumo de recursos bajo control. La idea inicial es usar **Quickshell/QML para la
interfaz** y añadir **Rust solo cuando un servicio o componente lo justifique**.

Todavía estamos definiendo el alcance. Estas notas son una brújula, no un contrato:
las decisiones pueden cambiar a medida que probemos ideas y aprendamos.

## Documentación

- [Visión y objetivos](docs/vision.md): qué queremos construir y qué priorizamos.
- [Arquitectura inicial](docs/architecture.md): enfoque híbrido y límites entre piezas.
- [Decisiones](docs/decisions.md): acuerdos actuales y por qué se tomaron.
- [Hoja de ruta](docs/roadmap.md): pasos pequeños desde la exploración hasta el uso diario.
- [Dirección visual](docs/visual-design.md): combinación acordada de cápsulas Vitrum
  y continuidad de panel Caelestia, sin acabado cristalino.
- [Investigación de Void, Quickshell y Niri](docs/platform-research.md): requisitos,
  integración, hallazgos y fuentes oficiales.
- [Investigación de shells públicas](docs/research-shell-inspiration.md):
  comparación de proyectos por arquitectura, funciones y distro.
- [Configuración de la barra](mi-barra/README.md): estructura, workspaces, colores
  y lanzamiento en Niri.

## Estado

**Fase:** prototipo rediseñado en ejecución; verificando la interacción de las
cápsulas y el panel central en Niri.

La configuración se encuentra en `mi-barra/` y se enlaza desde
`~/.config/quickshell/mi-barra`.
