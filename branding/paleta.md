# Flog · identidad visual

Inspiración: Hole19 / Golf GameBook (verde profundo, tarjetas claras, tipografía grande, navegación inferior).

| Token | Claro | Oscuro | Uso |
|---|---|---|---|
| `fondo` | `#F4F6F2` | `#0B1F17` | Fondo de pantalla |
| `superficie` | `#FFFFFF` | `#14291F` | Tarjetas |
| `verde900` | `#0F3D2E` | `#0F3D2E` | Cabeceras, bottom nav, botones primarios |
| `verde700` | `#1B5E46` | `#2A7A5C` | Primario, enlaces |
| `lima` | `#B6E388` | `#B6E388` | Acento: "Nuevo", CTA sobre verde |
| `dorado` | `#C9A227` | `#D9B85A` | Federación / Nacional |
| `azul` | `#2F6FB0` | `#6FA3DE` | Circuito |
| `texto` | `#121A14` | `#EEF3EC` | Texto principal |
| `textoSuave` | `#5B6B60` | `#A7B5AB` | Metadatos |
| `linea` | `#DCE3DA` | `#24392F` | Bordes |
| `aviso` | `#E2572B` | `#FF7A50` | Cambios, cancelaciones |

Tipografía: **Fraunces** 700 (variable, eje SOFT 60) para títulos y el nombre, **Inter** 400/500/600 para cuerpo.
Radio de tarjeta 16 px, chips tipo píldora, botones de 52 px de alto.

## Logo

`logo.svg`: icono de app (cuadrado redondeado verde profundo) con un green
con hoyo, una bola de golf y una bandera que es una hoja de calendario
(cabecera dorada con anillas y cuadrícula de días con el de hoy marcado).
`icon-foreground.svg` es el mismo dibujo sin fondo para el icono adaptativo de
Android (fondo `#0F3D2E`). `wordmark.svg` combina icono y nombre. Los tres se
generan con `python3 branding/generar.py`; para que el texto use Fraunces al
exportar: `brew install --cask font-fraunces`.

Exportar a PNG (necesita `rsvg-convert`, `brew install librsvg`):

```bash
rsvg-convert -w 1024 branding/logo.svg            > branding/export/icon-1024.png
rsvg-convert -w 1024 branding/icon-foreground.svg > branding/export/icon-foreground-1024.png
rsvg-convert -w 1152 branding/icon-foreground.svg > branding/export/splash-1152.png
rsvg-convert -w 1700 branding/wordmark.svg        > branding/export/wordmark.png
rsvg-convert -w 192  branding/icon-foreground.svg > app/assets/branding/icon-192.png
cd app && dart run flutter_launcher_icons && dart run flutter_native_splash:create
```
