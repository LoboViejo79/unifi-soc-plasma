#!/usr/bin/env python3
"""Busca datos personales en los archivos del proyecto antes de publicarlo.

  python3 herramientas/revisar_datos.py [carpeta]

Mira también dentro de los .plasmoid. Busca tu API Key guardada, tu usuario, el nombre de tu equipo, correos,
direcciones IP y MAC, y textos largos que parezcan claves. Si el widget está conectado, le pide a tu consola los
nombres, las IP, las MAC y las redes WiFi que conoce, y comprueba que ninguno aparezca. Esa comparación se hace
en tu equipo: no se guarda ni se muestra ningún dato. Termina con error si encuentra algo.
"""
import getpass
import io
import ipaddress
import os
import re
import socket
import subprocess
import sys
import zipfile
from pathlib import Path
from urllib.parse import quote

sys.dont_write_bytecode = True
PROYECTO = Path(__file__).resolve().parent.parent
RAIZ = Path(sys.argv[1] if len(sys.argv) > 1 else PROYECTO).resolve()
GENERICAS = {"127.0.0.1", "0.0.0.0", "255.255.255.255"}
# Los bloques reservados para documentación (RFC 5737) y la red inventada que usan los ejemplos.
INVENTADAS = [ipaddress.ip_network(r) for r in ("192.0.2.0/24", "198.51.100.0/24", "203.0.113.0/24", "10.20.30.0/24")]
IMAGENES = {".png", ".jpg", ".jpeg", ".webp", ".ico"}
FUENTES = {"stat/device": "un equipo UniFi de tu red", "stat/sta": "un equipo de tu red", "rest/user": "un equipo de tu red", "rest/wlanconf": "una red WiFi tuya", "rest/networkconf": "una red tuya", "stat/health": "tu conexión a internet"}
NOMBRES = ("name", "hostname", "display_name", "serial", "domain_name", "isp_name", "isp_organization")
DIRECCIONES = ("ip", "last_ip", "fixed_ip", "wan_ip", "ip_subnet", "mac", "gw_mac")
# Palabras que no identifican a nadie, aunque un equipo se llame así.
COMUNES = {"default", "local", "localhost", "server", "gateway", "internet", "guest", "users", "user", "root", "home", "router", "switch",
           "linux", "fedora", "debian", "ubuntu", "kubuntu", "neon", "arch", "archlinux", "manjaro", "endeavouros", "opensuse", "plasma", "desktop", "laptop"}


def propios():
    """Lo que identifica a esta persona y a este equipo. No se muestra: sólo se busca."""
    lista = {"tu nombre de usuario": getpass.getuser(), "el nombre de tu equipo": socket.gethostname().split(".")[0], "tu carpeta personal": str(Path.home())}
    try:
        lista["tu API Key"] = subprocess.run(["secret-tool", "lookup", "servicio", "unifi-soc", "uso", "api-key"], capture_output=True, text=True, timeout=8).stdout.strip()
    except (OSError, subprocess.TimeoutExpired):
        pass
    try:
        archivo = Path(os.environ.get("XDG_CONFIG_HOME") or Path.home() / ".config") / "unifi-soc" / "clave"
        lista["tu API Key (archivo)"] = archivo.read_text().strip()
    except OSError:
        pass
    return {v: k for k, v in lista.items() if len(v) >= 3 and v.lower() not in COMUNES}


def de_tu_red():
    """{dato: qué es}, con lo que la consola sabe de tu red. Vacío si no se pudo leer."""
    sys.path.insert(0, str(PROYECTO / "comun" / "code"))
    import unifi_soc as u
    datos = {}
    try:
        cfg = u.configuracion()
        consola = u.Consola(cfg, u.leer_clave())
        for camino, que in FUENTES.items():
            for x in consola.pedir("GET", f"/api/s/{quote(cfg['sitio'])}/{camino}").get("data") or []:
                for k in NOMBRES:
                    v = str(x.get(k) or "").strip()
                    if len(v) >= 4 and v.lower() not in COMUNES:
                        datos.setdefault(v, f"el nombre de {que}")
                for k in DIRECCIONES:
                    v = str(x.get(k) or "").split("/")[0].strip()
                    if v and v not in GENERICAS:
                        datos.setdefault(v, f"la dirección de {que}")
        datos.setdefault(re.sub(r":\d+$", "", cfg["host"]), "la dirección de tu consola")
        datos.setdefault(cfg["huella"], "la huella del certificado de tu consola")
    except u.Falla as e:
        print(f"No se comparó con tu red: {e}")
        return {}
    return {k: v for k, v in datos.items() if k}


def buscador(datos):
    """Una sola expresión para todos los datos; sin distinguir mayúsculas y sólo si están completos."""
    if not datos:
        return lambda fila: []
    claves = {k.lower(): v for k, v in datos.items()}
    patron = re.compile(r"(?<![\w.])(?:" + "|".join(re.escape(k) for k in sorted(claves, key=len, reverse=True)) + r")(?!\w|\.\d)", re.I)
    return lambda fila: [claves[m.lower()] for m in patron.findall(fila)]


def revisar(nombre, texto, mios, red):
    for i, fila in enumerate(texto.splitlines(), 1):
        for que in mios(fila) + red(fila):
            yield nombre, i, que
        if re.search(r"[A-Za-z0-9._%+-]+@[A-Za-z0-9-]+\.[A-Za-z]{2,}", fila):
            yield nombre, i, "un correo electrónico"
        if re.search(r"/home/[a-z]", fila):
            yield nombre, i, "una carpeta personal"
        if re.search(r"\b(?:[0-9A-Fa-f]{2}[:-]){5}[0-9A-Fa-f]{2}\b", fila):
            yield nombre, i, "una dirección MAC"
        for ip in re.findall(r"(?<![\d.])(?:\d{1,3}\.){3}\d{1,3}(?![\d.])", fila):
            try:
                if ip not in GENERICAS and not any(ipaddress.ip_address(ip) in r for r in INVENTADAS):
                    yield nombre, i, f"la dirección IP {ip}"
            except ValueError:
                pass
        for t in re.findall(r"(?<![A-Za-z0-9_/.-])[A-Za-z0-9_-]{28,}(?![A-Za-z0-9_/.-])", fila):
            if re.search(r"\d", t) and re.search(r"[A-Z]", t) and re.search(r"[a-z]", t):
                yield nombre, i, "un texto que parece una clave"


def archivos():
    for f in sorted(RAIZ.rglob("*")):
        if not f.is_file() or ".git" in f.relative_to(RAIZ).parts or "__pycache__" in f.parts:
            continue
        nombre = str(f.relative_to(RAIZ))
        if f.suffix == ".plasmoid":
            with zipfile.ZipFile(io.BytesIO(f.read_bytes())) as z:
                for n in z.namelist():
                    yield f"{nombre}:{n}", z.read(n)
        else:
            yield nombre, f.read_bytes()


def main():
    red = de_tu_red()
    mios, tuyos, hallado, vistos, imagenes = buscador(propios()), buscador(red), [], 0, 0
    for nombre, datos in archivos():
        vistos += 1
        if Path(nombre).name in ("config.json", "clave", ".env") or Path(nombre).suffix in (".db", ".key", ".pem", ".log"):
            hallado.append((nombre, 0, "un archivo que no se debe publicar"))
        if Path(nombre).suffix.lower() in IMAGENES:
            imagenes += 1
            if any(m in datos for m in (b"tEXt", b"iTXt", b"zTXt", b"eXIf", b"Exif")):
                hallado.append((nombre, 0, "una imagen con datos agregados por el programa que la hizo"))
            continue
        # La licencia es un texto en inglés que no se toca: ahí una palabra igual al nombre de un equipo no dice nada.
        hallado += revisar(nombre, datos.decode("utf-8", "replace"), mios, tuyos if nombre != "LICENSE" else lambda fila: [])
    for nombre, fila, que in dict.fromkeys(hallado):
        print(f"  {nombre}{f', renglón {fila}' if fila else ''}: {que}")
    print(f"{'Revisá lo de arriba antes de publicar.' if hallado else 'Sin datos personales a la vista.'} Archivos revisados: {vistos}." + (f" Comparados con {len(red)} datos de tu red." if red else ""))
    if imagenes:
        print(f"Las {imagenes} imágenes no se leen por dentro: mirá que no muestren datos de tu red.")
    return 1 if hallado else 0


if __name__ == "__main__":
    sys.exit(main())
