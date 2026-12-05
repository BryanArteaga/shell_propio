#!/usr/bin/env python3
import colorsys
import json
import sys

from PIL import Image


def hex_color(rgb):
    return "#{:02x}{:02x}{:02x}".format(*rgb)


def clamp(value, lower=0.0, upper=1.0):
    return max(lower, min(upper, value))


def hsl_color(hue, saturation, lightness):
    red, green, blue = colorsys.hls_to_rgb(hue % 1.0, clamp(lightness), clamp(saturation))
    return hex_color(tuple(round(channel * 255) for channel in (red, green, blue)))


def readable_foreground(background):
    red, green, blue = (int(background[i:i + 2], 16) / 255 for i in (1, 3, 5))

    def linear(channel):
        return channel / 12.92 if channel <= 0.04045 else ((channel + 0.055) / 1.055) ** 2.4

    luminance = 0.2126 * linear(red) + 0.7152 * linear(green) + 0.0722 * linear(blue)
    return "#000000" if luminance > 0.179 else "#ffffff"


def palette(image_path, profile):
    image = Image.open(image_path).convert("RGB")
    image.thumbnail((128, 128))
    colors = image.quantize(colors=24, method=Image.Quantize.MEDIANCUT).convert("RGB")
    ranked = []
    for count, rgb in colors.getcolors(128 * 128) or []:
        red, green, blue = (channel / 255 for channel in rgb)
        hue, saturation, lightness = colorsys.rgb_to_hls(red, green, blue)
        score = count * (0.25 + saturation) ** 1.4 * (0.35 + lightness)
        ranked.append((score, hue, saturation, lightness, rgb))
    ranked.sort(reverse=True)

    if not ranked:
        raise ValueError("wallpaper contains no quantized colors")

    _, hue, saturation, lightness, source_rgb = ranked[0]
    secondary = next(
        (entry for entry in ranked[1:]
         if min(abs(entry[1] - hue), 1 - abs(entry[1] - hue)) > 0.08),
        ranked[0],
    )
    secondary_hue, secondary_saturation = secondary[1], secondary[2]
    source = hex_color(source_rgb)

    if profile == "vibrant":
        saturation = max(0.82, saturation)
        secondary_saturation = max(0.72, secondary_saturation)
    elif profile == "monochrome":
        saturation = min(0.34, max(0.16, saturation * 0.48))
        secondary_hue = hue
        secondary_saturation = saturation * 0.72
    elif profile == "adaptive":
        saturation = clamp(saturation, 0.48, 0.68)
        secondary_saturation = clamp(secondary_saturation, 0.38, 0.62)
    else:
        saturation = clamp(saturation, 0.34, 0.88)
        secondary_saturation = clamp(secondary_saturation, 0.28, 0.78)

    def variant(dark):
        primary_lightness = 0.74 if dark else 0.40
        secondary_lightness = 0.78 if dark else 0.42
        primary = hsl_color(hue, saturation, primary_lightness)
        secondary_color = hsl_color(secondary_hue, secondary_saturation, secondary_lightness)
        primary_container = hsl_color(hue, saturation * 0.68, 0.30 if dark else 0.90)
        secondary_container = hsl_color(
            secondary_hue, secondary_saturation * 0.64, 0.34 if dark else 0.90
        )
        surface = "#000000" if dark else "#f5f5fa"
        surface_variant = hsl_color(hue, saturation * 0.13, 0.18 if dark else 0.89)
        surface_levels = (
            ["#000000", hsl_color(hue, saturation * 0.10, 0.045),
             hsl_color(hue, saturation * 0.12, 0.075),
             hsl_color(hue, saturation * 0.14, 0.11),
             hsl_color(hue, saturation * 0.16, 0.15)]
            if dark else
            ["#ffffff", hsl_color(hue, saturation * 0.06, 0.97),
             hsl_color(hue, saturation * 0.08, 0.94),
             hsl_color(hue, saturation * 0.10, 0.91),
             hsl_color(hue, saturation * 0.12, 0.88)]
        )
        return {
            "source_color": source,
            "primary": primary,
            "on_primary": readable_foreground(primary),
            "primary_container": primary_container,
            "on_primary_container": readable_foreground(primary_container),
            "secondary": secondary_color,
            "on_secondary": readable_foreground(secondary_color),
            "secondary_container": secondary_container,
            "on_secondary_container": readable_foreground(secondary_container),
            "tertiary": hsl_color(hue + 0.11, saturation * 0.58, 0.77 if dark else 0.40),
            "on_tertiary": readable_foreground(
                hsl_color(hue + 0.11, saturation * 0.58, 0.77 if dark else 0.40)
            ),
            "surface": surface,
            "on_surface": "#f4f5fa" if dark else "#181926",
            "surface_variant": surface_variant,
            "on_surface_variant": "#d2d3dc" if dark else "#444653",
            "surface_container_lowest": surface_levels[0],
            "surface_container_low": surface_levels[1],
            "surface_container": surface_levels[2],
            "surface_container_high": surface_levels[3],
            "surface_container_highest": surface_levels[4],
            "outline": hsl_color(hue, saturation * 0.16, 0.59 if dark else 0.43),
            "outline_variant": hsl_color(hue, saturation * 0.15, 0.28 if dark else 0.77),
        }

    return {"dark": variant(True), "light": variant(False)}


if __name__ == "__main__":
    try:
        if len(sys.argv) != 3:
            raise ValueError("usage: color_extractor.py IMAGE PROFILE")
        print(json.dumps(palette(sys.argv[1], sys.argv[2])))
    except Exception as error:
        print("color_extractor: {}".format(error), file=sys.stderr)
        sys.exit(1)
