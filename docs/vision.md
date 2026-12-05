# Visión del proyecto

## Qué queremos hacer

Crear una shell de escritorio propia para **Void Linux con Niri**, pensada para uso
personal. Queremos combinar una identidad visual fuerte con una experiencia ágil,
modular y respetuosa con los recursos del equipo.

La referencia de ambición visual y extensibilidad son proyectos como Noctalia y
Caelestia. Son inspiración, no una lista de funciones que debamos copiar.

## Prioridades

1. **Respuesta rápida:** abrir y responder sin pausas perceptibles.
2. **Consumo razonable:** mantener bajo el uso en reposo y evitar trabajo constante
   que no aporte valor.
3. **Estética coherente:** tipografía, espaciado, color, movimiento e iconografía
   deben sentirse parte del mismo sistema.
4. **Modularidad:** poder añadir, quitar o cambiar componentes sin rehacer toda la
   shell.
5. **Buena integración:** funcionar bien con Void, Niri y las herramientas que se
   decidan usar.
6. **Control personal:** el diseño y las decisiones responden a las necesidades del
   usuario, no a una meta de compatibilidad universal.

## Principios de producto

- Empezar con pocas funciones que estén bien terminadas.
- Mantener configurables los aspectos que probablemente se quieran personalizar.
- Preferir interfaces y mecanismos documentados del compositor y del sistema.
- Medir el uso real antes de optimizar o reescribir componentes.
- Añadir plugins cuando exista una necesidad concreta y un límite claro entre
  extensiones y núcleo.
- No adoptar Rust por moda: usarlo cuando resuelva un problema concreto.

## Fuera de alcance por ahora

- Replicar todas las funciones de otros proyectos.
- Garantizar compatibilidad con todos los compositores o distribuciones.
- Diseñar un ecosistema público de plugins antes de tener una shell útil para uso
  diario.
- Decidir de antemano que toda la lógica debe vivir en QML o en Rust.

## Cómo sabremos que va bien

- Las funciones esenciales son fiables durante el uso diario.
- La shell se siente fluida en el equipo objetivo.
- El consumo en reposo y durante interacciones está medido y es aceptable para el
  usuario.
- Se puede modificar el aspecto y añadir funciones sin crear acoplamiento
  innecesario.
