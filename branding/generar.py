"""Genera logo.svg, icon-foreground.svg y wordmark.svg a partir de un mismo dibujo.

Uso: python3 branding/generar.py  (y luego exportar a PNG, ver paleta.md)
"""
from pathlib import Path

DIR = Path(__file__).parent

DEFS = '''
    <radialGradient id="fondo" cx="50%" cy="30%" r="80%">
      <stop offset="0" stop-color="#1F6A4F"/>
      <stop offset="0.55" stop-color="#0F3D2E"/>
      <stop offset="1" stop-color="#0A2C20"/>
    </radialGradient>
    <linearGradient id="green" x1="0" y1="0" x2="0" y2="1">
      <stop offset="0" stop-color="#4FB07A"/>
      <stop offset="1" stop-color="#2F8257"/>
    </linearGradient>
    <pattern id="siega" patternUnits="userSpaceOnUse" width="80" height="80" patternTransform="rotate(-24)">
      <rect width="40" height="80" fill="#fff" opacity="0.07"/>
    </pattern>
    <linearGradient id="bandera" x1="0" y1="0" x2="1" y2="0">
      <stop offset="0" stop-color="#D2F5A4"/>
      <stop offset="1" stop-color="#B6E388"/>
    </linearGradient>
    <linearGradient id="cabecera" x1="0" y1="0" x2="0" y2="1">
      <stop offset="0" stop-color="#F0D77A"/>
      <stop offset="1" stop-color="#C9A227"/>
    </linearGradient>
    <radialGradient id="bola" cx="38%" cy="32%" r="75%">
      <stop offset="0" stop-color="#FFFFFF"/>
      <stop offset="0.7" stop-color="#F1F4EF"/>
      <stop offset="1" stop-color="#C9D2C9"/>
    </radialGradient>
    <clipPath id="clipBola"><circle cx="660" cy="660" r="44"/></clipPath>'''


def bandera():
    """Bandera-calendario en coordenadas locales; (0,0) es la unión con el asta."""
    celdas = []
    for f in range(2):
        for c in range(4):
            x, y = 21 + c * 58, 84 + f * 50
            opacidad = '' if (f, c) == (1, 2) else ' fill-opacity="0.2"'
            celdas.append(f'<rect x="{x}" y="{y}" width="44" height="36" rx="9" fill="#0F3D2E"{opacidad}/>')
    return f'''
      <path d="M0 10 H246 Q260 10 260 24 V190 Q260 204 246 204 H0 Z" fill="#000" opacity="0.2"/>
      <path d="M0 0 H246 Q260 0 260 14 V176 Q260 190 246 190 H0 Z" fill="url(#bandera)"/>
      <path d="M0 0 H246 Q260 0 260 14 V60 H0 Z" fill="url(#cabecera)"/>
      <rect x="0" y="60" width="260" height="5" fill="#8E6D12" opacity="0.45"/>
      <rect x="58" y="-24" width="20" height="50" rx="10" fill="#F4F6F2"/>
      <rect x="182" y="-24" width="20" height="50" rx="10" fill="#F4F6F2"/>
      <circle cx="68" cy="30" r="7" fill="#0B2E22"/>
      <circle cx="192" cy="30" r="7" fill="#0B2E22"/>
      {''.join(celdas)}'''


def hoyuelos():
    puntos = [(644, 640), (668, 632), (690, 646), (636, 664), (660, 656), (684, 670), (650, 684), (674, 690)]
    return ''.join(f'<circle cx="{x}" cy="{y}" r="5" fill="#B9C4BA" opacity="0.55"/>' for x, y in puntos)


# Dibujo centrado en (512, 512) de un lienzo 1024: green, hoyo, asta con bandera y bola.
MARCA = f'''
    <!-- green -->
    <ellipse cx="512" cy="700" rx="272" ry="90" fill="url(#green)"/>
    <ellipse cx="512" cy="700" rx="272" ry="90" fill="url(#siega)"/>
    <!-- hoyo -->
    <ellipse cx="440" cy="694" rx="56" ry="19" fill="#0B2E22"/>
    <path d="M384 694 A56 19 0 0 0 496 694 A56 13 0 0 1 384 694 Z" fill="#1F5F42"/>
    <!-- asta -->
    <rect x="431" y="244" width="18" height="452" rx="9" fill="#F4F6F2"/>
    <circle cx="440" cy="242" r="15" fill="#E6C85A"/>
    <!-- bandera-calendario: cabecera dorada, anillas y días (el de hoy marcado) -->
    <g transform="translate(449 270) skewY(-5) scale(0.95)">{bandera()}
    </g>
    <!-- bola -->
    <ellipse cx="666" cy="704" rx="44" ry="10" fill="#0B2E22" opacity="0.35"/>
    <circle cx="660" cy="660" r="44" fill="url(#bola)"/>
    <g clip-path="url(#clipBola)">{hoyuelos()}</g>'''


def svg(ancho, alto, cuerpo, comentario):
    return f'''<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {ancho} {alto}" width="{ancho}" height="{alto}">
  <!-- {comentario} (generado por generar.py) -->
  <defs>{DEFS}
  </defs>{cuerpo}
</svg>
'''


ICONO = f'''
  <rect width="1024" height="1024" rx="232" fill="url(#fondo)"/>
  <g transform="translate(512 512) scale(1.12) translate(-512 -506)">{MARCA}
  </g>'''

(DIR / 'logo.svg').write_text(svg(1024, 1024, ICONO, 'Flog · icono: green con hoyo, bola y bandera-calendario sobre verde profundo'))

(DIR / 'icon-foreground.svg').write_text(svg(1024, 1024, f'''
  <g transform="translate(512 512) scale(0.98) translate(-512 -506)">{MARCA}
  </g>''', 'Capa frontal del icono adaptativo: el dibujo sin fondo, dentro del área segura (~66 %)'))

(DIR / 'wordmark.svg').write_text(svg(1700, 420, f'''
  <g transform="translate(30 30) scale(0.3516)">{ICONO}
  </g>
  <text x="440" y="262" font-family="Fraunces, 'Fraunces 72pt', serif" font-weight="700" font-size="236" letter-spacing="-4" fill="#0F3D2E">Flog</text>
  <text x="450" y="370" font-family="Inter, 'Helvetica Neue', Arial, sans-serif" font-weight="500" font-size="40" letter-spacing="6" fill="#4B6256">TORNEOS DE GOLF · COMUNITAT VALENCIANA</text>''',
    'Flog · wordmark: icono + nombre en Fraunces'))
