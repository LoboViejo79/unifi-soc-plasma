#!/usr/bin/env python3
"""Genera comun/ui/Paises.js a partir de Natural Earth (dominio público).

  generar_mapa.py ne_110m_admin_0_countries.geojson ne_50m_admin_0_countries.geojson > ../comun/ui/Paises.js

Los contornos salen de la escala 1:110 millones. De la escala 1:50 millones se toman sólo los territorios
que la otra omite (Singapur, Hong Kong, Malta…), que se dibujan como un punto.
"""
import json
import sys
from bisect import bisect_right

ANCHO = 1000.0
# Proyección de Robinson: X e Y tabulados cada 5 grados de latitud.
RX = [1, .9986, .9954, .99, .9822, .973, .96, .9427, .9216, .8962, .8679, .835, .7986, .7597, .7186, .6732, .6213, .5722, .5322]
RY = [0, .062, .124, .186, .248, .31, .372, .434, .4958, .5571, .6176, .6769, .7346, .7903, .8435, .8936, .9394, .9761, 1]
LATITUDES = [i * 5 for i in range(19)]
NORTE, SUR = 84, -57


def robinson(lon, lat):
    a = min(abs(lat), 90)
    i = min(bisect_right(LATITUDES, a) - 1, 17)
    f = (a - LATITUDES[i]) / 5
    x = (RX[i] + (RX[i + 1] - RX[i]) * f) * lon / 180
    y = (RY[i] + (RY[i + 1] - RY[i]) * f) * (1 if lat >= 0 else -1) * .5072
    return x, y


TOPE = robinson(0, NORTE)[1]


def plano(lon, lat):
    x, y = robinson(lon, max(SUR, min(NORTE, lat)))
    return round((x + 1) * ANCHO / 2, 1), round((TOPE - y) * ANCHO / 2, 1)


NOMBRES = {"TW": "Taiwán", "CN": "China", "KR": "Corea del Sur", "KP": "Corea del Norte", "CD": "R. D. del Congo", "CZ": "Chequia"}


def codigo(p):
    for k in ("ISO_A2_EH", "ISO_A2"):
        if p.get(k) and p[k] != "-99" and len(p[k]) == 2:
            return p[k]
    return {"N. Cyprus": "", "Somaliland": "SO", "Kosovo": "XK"}.get(p["NAME"], "")


def anillos(g):
    for poligono in g["coordinates"] if g["type"] == "MultiPolygon" else [g["coordinates"]]:
        yield from poligono


def main():
    chico, medio = (json.load(open(r, encoding="utf-8"))["features"] for r in sys.argv[1:3])
    paises, relleno = {}, []
    for f in chico:
        p = f["properties"]
        if p["NAME"] == "Antarctica":
            continue
        c, formas = codigo(p), []
        for anillo in anillos(f["geometry"]):
            puntos = []
            for lon, lat in anillo:
                q = plano(lon, lat)
                if not puntos or q != puntos[-1]:
                    puntos.append(q)
            if len(puntos) > 3:
                formas.append(puntos)
        if not c or c in paises:
            relleno += formas
            continue
        paises[c] = {"n": NOMBRES.get(c, p["NAME_ES"]), "c": plano(p["LABEL_X"], p["LABEL_Y"]), "f": formas}
    for f in medio:
        p = f["properties"]
        c = codigo(p)
        if c and c not in paises and p["NAME"] != "Antarctica":
            paises[c] = {"n": NOMBRES.get(c, p["NAME_ES"]), "c": plano(p["LABEL_X"], p["LABEL_Y"]), "f": []}

    def camino(formas):
        return "".join("M" + "L".join(f"{x:g} {y:g}" for x, y in f) + "Z" for f in formas)

    alto = plano(0, SUR)[1]
    print(".pragma library\n// Generado por herramientas/generar_mapa.py con datos de Natural Earth (dominio público). No editar a mano.")
    print(f"var ancho = {ANCHO:g}\nvar alto = {alto:g}")
    print("// código ISO: [nombre, centro x, centro y, contorno SVG]")
    print("var paises = {")
    print(",\n".join(f'"{c}": [{json.dumps(d["n"], ensure_ascii=False)}, {d["c"][0]:g}, {d["c"][1]:g}, "{camino(d["f"])}"]' for c, d in sorted(paises.items())))
    print("}")
    print(f'var otros = "{camino(relleno)}"')
    print("""
function nombre(c) { return paises[c] ? paises[c][0] : c && c !== "??" ? String(c) : "Origen desconocido" }
function bandera(c) {
    if (!/^[A-Z]{2}$/.test(c || "")) return ""
    return String.fromCodePoint(0x1F1E6 + c.charCodeAt(0) - 65, 0x1F1E6 + c.charCodeAt(1) - 65)
}""")


main()
