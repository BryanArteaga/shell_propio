function forPage(page) {
    if (page === 0) {
        return [
            {
                label: "Estilo Switcher",
                description: "Presiona Enter para elegir un diseño",
                openPage: 1,
                icon: 0xf03e8
            },
            {
                label: "Estilo Widgets",
                description: "Elegir widgets del escritorio",
                openPage: 2,
                icon: 0xf03e8
            },
            {
                label: "Tema colores",
                description: "Elegir perfil de color",
                openPage: 4,
                icon: 0xf03e8
            },
            {
                label: "Ajuste Wallpaper",
                description: "Elegir cómo se encaja el wallpaper",
                openPage: 3,
                icon: 0xf03e8
            },
            {
                label: "Configuración",
                description: "Abrir el centro de control del shell",
                action: "settings",
                icon: 0xf0493
            }
        ];
    }

    if (page === 2) {
        return [
            {
                label: "Estilo Widgets: Depth Clock",
                description: "Reloj con profundidad sobre el wallpaper",
                style: "depth",
                icon: 0xf03e8
            },
            {
                label: "Estilo Widgets: Nothing OS",
                description: "Widgets de puntos para reloj, sistema y música",
                style: "nothing",
                icon: 0xf03e8
            },
            {
                label: "Estilo Widgets: Desactivados",
                description: "Ocultar los widgets del escritorio",
                style: "off",
                icon: 0xf03e8
            }
        ];
    }

    if (page === 3) {
        return [
            {
                label: "Ajuste Wallpaper: Fill",
                description: "Rellenar y recortar",
                fitMode: "fill",
                icon: 0xf03e8
            },
            {
                label: "Ajuste Wallpaper: Fit",
                description: "Contener sin recortar",
                fitMode: "fit",
                icon: 0xf03e8
            },
            {
                label: "Ajuste Wallpaper: Stretch",
                description: "Estirar a toda la pantalla",
                fitMode: "stretch",
                icon: 0xf03e8
            },
            {
                label: "Ajuste Wallpaper: Center",
                description: "Centrar sobre fondo negro",
                fitMode: "center",
                icon: 0xf03e8
            },
            {
                label: "Ajuste Wallpaper: Tile",
                description: "Repetir como mosaico",
                fitMode: "tile",
                icon: 0xf03e8
            }
        ];
    }

    if (page === 4) {
        return [
            {
                label: "Tema: Fiel al wallpaper",
                description: "Colores dominantes sin armonización",
                profile: "faithful",
                icon: 0xf03e8
            },
            {
                label: "Tema: Adaptativo",
                description: "Material You equilibrado",
                profile: "adaptive",
                icon: 0xf03e8
            },
            {
                label: "Tema: Vibrante",
                description: "Acentos intensos del wallpaper",
                profile: "vibrant",
                icon: 0xf03e8
            },
            {
                label: "Tema: Monocromático",
                description: "Una sola tonalidad",
                profile: "monochrome",
                icon: 0xf03e8
            },
            {
                label: "Tema: Obsidian clásico",
                description: "Negro y acento lila",
                profile: "obsidian",
                icon: 0xf03e8
            }
        ];
    }

    return [
        {
            label: "Estilo Switcher: Tarjetas inclinadas",
            description: "Usar el diseño de tarjetas inclinadas",
            style: "hancore",
            icon: 0xf03e8
        },
        {
            label: "Estilo Switcher: Carrusel Clásico",
            description: "Usar el carrusel clásico de wallpapers",
            style: "carousel",
            icon: 0xf03e8
        },
        {
            label: "Estilo Switcher: Abanico de Cartas",
            description: "Usar el diseño de abanico de cartas",
            style: "fan",
            icon: 0xf03e8
        }
    ];
}
