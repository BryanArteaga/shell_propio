# Dirección visual y referencias

## Idea acordada

Crear una shell propia que combine la composición de cápsulas/islas de Vitrum con
la sensación de continuidad entre barra y paneles que inspira Caelestia, pero sin
acabado de cristal. El código actual aplica esta dirección como primer prototipo;
la interacción todavía debe probarse con clics en la sesión diaria.

- **Vitrum aporta:** composición modular en cápsulas, grupos claros y una cápsula
  central con información dinámica. Se toma la forma, no el material cristalino.
- **Centro integrado:** la pieza central nace pegada al borde superior; un filete
  continuo recorre el borde y una forma vectorial con curvas S une las esquinas
  superiores e inferiores (izquierda invertida, derecha normal). Al expandirse,
  conserva la misma superficie y crece hacia abajo sin separarse.
- **Identidad propia:** superficies mates/sólidas, paleta personal y adaptación a
  Niri + Void; sin refracción, blur ni estética de vidrio.

## Distribución de cápsulas

- **Izquierda:** cápsula de workspaces.
- **Centro:** muesca integrada para hora, fecha y reproductor. Solo esta pieza
  central se expande hacia abajo con una transición continua.
- **Lados/estado del sistema:** cápsulas sencillas para batería, sonido, red,
  teclado y otros indicadores acordados. No usan la transición de panel unido de
  Caelestia; permanecen como cápsulas independientes.
- **Fuera de la barra:** no añadir cápsulas permanentes de recursos del sistema
  como CPU, RAM o GPU.

En estado cerrado, la muesca central muestra hora, fecha corta y pista actual. Al
hacer clic se ensancha y despliega el panel unido con fecha, carátula o fallback y
controles de reproducción; el botón de cierre y otro clic en el encabezado la
contraen. Las cápsulas laterales conservan su forma independiente y son un poco
más compactas que en el primer prototipo.

## Referencias

La investigación de proyectos y los enlaces están en
[shells públicas](research-shell-inspiration.md). La captura compartida define la
forma integrada de la muesca central; las cápsulas laterales mantienen el estilo
propio del proyecto.

La paleta se puede ajustar desde la ventana de ajustes de la shell, que guarda la
configuración en `~/.config/quickshell/shell_config.json`; los valores actuales no
se consideran una decisión final.
