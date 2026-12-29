#!/usr/bin/env python3
"""Lee la consola UniFi y entrega, en JSON, lo que dibujan los widgets de Plasma. También manda las alertas.

  unifi_soc.py leer [--periodo HOUR|DAY|WEEK|MONTH] [--max S] [--forzar]
  unifi_soc.py estado                 configuración actual y si hay una API Key guardada
  unifi_soc.py configurar JSON        guarda la configuración compartida por los dos widgets
  unifi_soc.py clave [--terminal]     pide la API Key, la prueba y la guarda en el llavero (KWallet)
  unifi_soc.py olvidar-clave          borra la API Key del llavero
  unifi_soc.py probar                 prueba la conexión
  unifi_soc.py confiar                acepta el certificado que presenta ahora la consola
  unifi_soc.py probar-aviso           manda una alerta de ejemplo
  unifi_soc.py borrar-historial       borra el historial local de bloqueos

Sólo consulta: no cambia nada en la consola. Los dos widgets comparten la misma lectura, así la consola recibe
una sola consulta y cada ataque genera una sola alerta. Sólo usa la biblioteca estándar de Python (3.9 o más).
"""
import argparse
import contextlib
import fcntl
import getpass
import hashlib
import html
import http.client
import json
import os
import re
import shutil
import sqlite3
import ssl
import subprocess
import sys
import threading
import time
from concurrent.futures import ThreadPoolExecutor
from datetime import datetime
from pathlib import Path
from urllib.parse import quote, urlencode

VERSION = "1.0.0"
NOMBRE = "unifi-soc"
AQUI = Path(__file__).resolve().parent
LLAVERO = ["servicio", NOMBRE, "uso", "api-key"]


def _carpeta(variable, resto):
    return Path(os.environ.get(variable) or Path.home() / resto) / NOMBRE


CONFIG = _carpeta("XDG_CONFIG_HOME", ".config") / "config.json"
CLAVE_ARCHIVO = CONFIG.with_name("clave")          # sólo si el sistema no tiene llavero
ESTADO = _carpeta("XDG_STATE_HOME", ".local/state")
MARCHA = Path(os.environ.get("XDG_RUNTIME_DIR") or ESTADO) / NOMBRE

RED = "/proxy/network"
PERIODOS = {"HOUR": 3600, "DAY": 86400, "WEEK": 7 * 86400, "MONTH": 30 * 86400}
RIESGOS = ("low", "medium", "high")                # Bajo, Sospechoso y Preocupante en la consola
SOLAPE = 15 * 60                                   # UniFi agrega y corrige registros hasta 15 minutos después
PAGINA, PAGINAS = 500, 20                          # la consola entrega hasta 10.000 registros por consulta
VIGENCIA = {"stats": 55, "wan": 290, "actividad": 290, "info": 6 * 3600, "catalogo": 86400}

DE_FABRICA = {
    "host": "", "sitio": "default", "huella": "", "intervalo": 30, "pais": "", "demo": False, "dias": 30,
    "avisos": {"sospechoso": True, "preocupante": True, "persistente": True},
    "persistente": {"intentos": 10, "minutos": 10, "ventana": 60, "silencio": 120, "red": True},
    "ignorar": [],
}
LIMITES = {"intentos": (3, 1000), "minutos": (1, 720), "ventana": (10, 1440), "silencio": (5, 1440)}


class Falla(Exception):
    """Problema que se le muestra a la persona. `clase` le dice al widget qué ofrecer."""
    def __init__(self, clase, mensaje, codigo=0):
        super().__init__(mensaje)
        self.clase, self.codigo = clase, codigo


# ---------- archivos propios ----------
def leer_json(ruta, vacio):
    try:
        d = json.loads(ruta.read_text(encoding="utf-8"))
        return d if isinstance(d, type(vacio)) else vacio
    except (OSError, ValueError):
        return vacio


def guardar_texto(ruta, texto):
    ruta.parent.mkdir(parents=True, exist_ok=True, mode=0o700)
    nuevo = ruta.with_name(f"{ruta.name}.{os.getpid()}")
    with os.fdopen(os.open(nuevo, os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600), "w", encoding="utf-8") as f:
        f.write(texto)
    nuevo.replace(ruta)


def guardar_json(ruta, datos):
    guardar_texto(ruta, json.dumps(datos, ensure_ascii=False))


def entero(v, desde, hasta, si_no):
    try:
        return max(desde, min(hasta, int(v)))
    except (TypeError, ValueError):
        return si_no


def limpiar_host(texto):
    """Deja «equipo» o «equipo:puerto». Devuelve "" si no se entiende."""
    t = re.sub(r"^https?://", "", str(texto or "").strip(), flags=re.I).split("/")[0]
    return t if re.fullmatch(r"(\[[0-9A-Fa-f:]+\]|[A-Za-z0-9._-]+)(:\d{1,5})?", t) else ""


def configuracion(cambios=None):
    """Lo guardado, completado con lo de fábrica y ya validado. Lo que no se reconoce se descarta."""
    g = {**leer_json(CONFIG, {}), **(cambios or {})}
    c = dict(DE_FABRICA)
    c["host"] = limpiar_host(g.get("host"))
    c["sitio"] = g["sitio"] if re.fullmatch(r"[A-Za-z0-9_-]{1,64}", str(g.get("sitio") or "")) else "default"
    c["huella"] = g["huella"] if re.fullmatch(r"[0-9a-f]{64}", str(g.get("huella") or "")) else ""
    c["intervalo"] = entero(g.get("intervalo"), 10, 600, 30)
    c["pais"] = str(g.get("pais") or "").upper() if re.fullmatch(r"[A-Za-z]{2}", str(g.get("pais") or "")) else ""
    c["demo"] = g.get("demo") is True
    c["dias"] = entero(g.get("dias"), 1, 90, 30)
    a = g.get("avisos") if isinstance(g.get("avisos"), dict) else {}
    c["avisos"] = {k: bool(a.get(k, v)) for k, v in DE_FABRICA["avisos"].items()}
    p = g.get("persistente") if isinstance(g.get("persistente"), dict) else {}
    c["persistente"] = {k: entero(p.get(k), *LIMITES[k], v) if k in LIMITES else bool(p.get(k, v)) for k, v in DE_FABRICA["persistente"].items()}
    c["persistente"]["minutos"] = min(c["persistente"]["minutos"], c["persistente"]["ventana"])
    c["ignorar"] = sorted({str(i).strip() for i in g.get("ignorar") or [] if re.fullmatch(r"[0-9A-Fa-f.:]{3,45}", str(i).strip())}) if isinstance(g.get("ignorar"), list) else []
    return c


@contextlib.contextmanager
def turno():
    """De a un cambio de configuración por vez: si dos programas guardan juntos, ninguno pisa lo del otro."""
    CONFIG.parent.mkdir(parents=True, exist_ok=True, mode=0o700)
    with os.fdopen(os.open(CONFIG.with_name("cerrojo"), os.O_WRONLY | os.O_CREAT, 0o600), "w") as f:
        fcntl.flock(f, fcntl.LOCK_EX)
        yield


def configurar(cambios):
    if str(cambios.get("host") or "").strip() and not limpiar_host(cambios["host"]):
        raise Falla("host", "Esa dirección no se entiende. Escribí sólo la IP o el nombre de la consola, por ejemplo 10.20.30.1")
    with turno():
        antes = configuracion()
        nueva = configuracion(cambios)
        if nueva["host"] != antes["host"] and "huella" not in cambios:
            nueva["huella"] = ""                   # otra consola: se aprende su certificado en la próxima conexión
        guardar_json(CONFIG, nueva)
    if any(nueva[k] != antes[k] for k in ("host", "sitio", "demo")):
        for r in (MARCHA / "lectura.json", MARCHA / "lectura-demo.json"):
            r.unlink(missing_ok=True)
    return nueva


# ---------- API Key ----------
def leer_clave():
    if os.environ.get("UNIFI_SOC_API_KEY"):
        return os.environ["UNIFI_SOC_API_KEY"].strip()
    if shutil.which("secret-tool"):
        try:
            r = subprocess.run(["secret-tool", "lookup", *LLAVERO], capture_output=True, text=True, timeout=8)
        except subprocess.TimeoutExpired:
            raise Falla("espera", "El llavero no respondió. ¿Está abierta la cartera de KWallet?")
        if r.stdout.strip():
            return r.stdout.strip()
    try:
        clave = CLAVE_ARCHIVO.read_text().strip()
        if clave:
            return clave
    except OSError:
        pass
    raise Falla("clave", "Falta la API Key de UniFi.")


def guardar_clave(clave):
    """La API Key viaja por la entrada del programa, nunca como argumento: así no se ve en la lista de procesos."""
    if shutil.which("secret-tool"):
        try:
            r = subprocess.run(["secret-tool", "store", "--label=API Key de UniFi (widget SOC)", *LLAVERO], input=clave, text=True, capture_output=True, timeout=120)
            if r.returncode == 0:
                CLAVE_ARCHIVO.unlink(missing_ok=True)
                return "llavero"
        except subprocess.TimeoutExpired:
            pass
    guardar_texto(CLAVE_ARCHIVO, clave)
    return "archivo"


def olvidar_clave():
    if shutil.which("secret-tool"):
        subprocess.run(["secret-tool", "clear", *LLAVERO], capture_output=True, timeout=20)
    CLAVE_ARCHIVO.unlink(missing_ok=True)


# ---------- conexión ----------
class Consola:
    """Habla con la consola por HTTPS. La API Key se manda sólo si el certificado es el que ya se conoce."""
    def __init__(self, cfg, clave):
        self.cfg, self.clave, self.propio = cfg, clave, threading.local()
        self.huella = cfg["huella"]
        self.cerrojo = threading.Lock()

    def _conectar(self, espera):
        ctx = ssl.create_default_context()
        ctx.check_hostname, ctx.verify_mode = False, ssl.CERT_NONE     # se verifica la huella, abajo
        c = http.client.HTTPSConnection(self.cfg["host"], timeout=espera, context=ctx)
        c.connect()
        vista = hashlib.sha256(c.sock.getpeercert(True)).hexdigest()
        with self.cerrojo:
            if not self.huella:
                self.huella = vista                # primera conexión: se recuerda este certificado
                with turno():
                    actual = configuracion()
                    if actual["host"] == self.cfg["host"]:      # si mientras tanto se eligió otra consola, no es su huella
                        guardar_json(CONFIG, {**actual, "huella": vista})
        if vista != self.huella:
            c.close()
            raise Falla("certificado", "La consola presentó un certificado distinto al conocido. Si la reinstalaste o renovaste el certificado, aceptalo en la configuración.")
        return c

    def pedir(self, metodo, camino, cuerpo=None, espera=20):
        if not self.cfg["host"]:
            raise Falla("host", "Falta la dirección de la consola UniFi.")
        cabeceras = {"X-API-KEY": self.clave, "Accept": "application/json", "User-Agent": f"{NOMBRE}/{VERSION}"}
        datos = None
        if cuerpo is not None:
            datos = json.dumps(cuerpo).encode()
            cabeceras["Content-Type"] = "application/json"
        for intento in (1, 2):
            previa = getattr(self.propio, "conexion", None)
            try:
                c = self.propio.conexion = previa or self._conectar(espera)
                c.request(metodo, RED + camino, datos, cabeceras)
                r = c.getresponse()
                texto = r.read(60_000_000)
                break
            except (OSError, http.client.HTTPException, ssl.SSLError) as e:
                if previa is not None:
                    previa.close()
                self.propio.conexion = None
                if intento == 2 or previa is None:  # una conexión vieja puede haberse cortado: se reintenta una vez
                    raise Falla("red", f"No se pudo conectar con {self.cfg['host']}.") from e
        if r.status == 401:
            raise Falla("rechazo", "La consola rechazó la API Key: es incorrecta, venció o fue revocada.", 401)
        if r.status == 403:
            raise Falla("permiso", "Esa API Key no tiene permiso para leer estos datos.", 403)
        if r.status == 429:
            raise Falla("espera", "La consola pidió bajar el ritmo de consultas.", 429)
        if r.status >= 300:                        # los desvíos no se siguen: la API Key no se manda a otro lado
            raise Falla("servidor", f"La consola respondió con el error {r.status}.", r.status)
        try:
            return json.loads(texto)
        except ValueError:
            raise Falla("servidor", "La consola entregó una respuesta que no se entiende.")


# ---------- traducción de registros ----------
def num(v):
    return v if isinstance(v, (int, float)) and not isinstance(v, bool) else 0


def app_id(categoria, aplicacion):
    if not isinstance(aplicacion, int):
        return None
    return aplicacion if aplicacion > 0xFFFF else (int(categoria or 0) << 16) | aplicacion


def nombre_app(apps, ident):
    n = apps.get(str(ident)) or ""
    return "" if n == "Unknown" else n


def _punta(p):
    p = p if isinstance(p, dict) else {}
    dominios = [d for d in p.get("domains") or [] if isinstance(d, str)]
    nombre = p.get("client_name") or p.get("device_name") or p.get("host_name") or (dominios[0] if dominios else "") or p.get("ip") or p.get("mac") or ""
    return {"nombre": str(nombre)[:120], "ip": str(p.get("ip") or ""), "puerto": int(num(p.get("port"))), "pais": str(p.get("region") or "")[:2].upper(), "red": str(p.get("network_name") or p.get("zone_name") or "")}


def flujo(f, apps=None):
    """Un registro de traffic-flows en la forma que usan los widgets."""
    pol = next((p for p in f.get("policies") or [] if isinstance(p, dict)), {})
    ips = f.get("ips") if isinstance(f.get("ips"), dict) else {}
    traf = f.get("traffic_data") if isinstance(f.get("traffic_data"), dict) else {}
    ap = f.get("application") if isinstance(f.get("application"), dict) else {}
    ident = app_id(ap.get("cat"), ap.get("app"))
    return {
        "id": str(f.get("id") or ""), "t": int(num(f.get("time")) / 1000),
        "bloqueado": f.get("action") == "blocked", "riesgo": f.get("risk") if f.get("risk") in RIESGOS else "low",
        "dir": {"incoming": "entra", "outgoing": "sale"}.get(f.get("direction"), "local"),
        "proto": str(f.get("protocol") or ""), "serv": "" if f.get("service") in (None, "OTHER") else str(f["service"]),
        "app": nombre_app(apps or {}, ident) if ident else "",
        "de": _punta(f.get("source")), "a": _punta(f.get("destination")),
        "entrada": str((f.get("in") or {}).get("network_name") or ""), "salida": str((f.get("out") or {}).get("network_name") or ""),
        "politica": str(pol.get("name") or ""), "tipo": str(pol.get("type") or ""),
        "firma": str(ips.get("signature") or "")[:200], "bytes": int(num(traf.get("bytes_total"))), "paquetes": int(num(traf.get("packets_total"))),
        "n": max(1, int(num(f.get("count")))),
    }


# ---------- historial local ----------
def abrir_historial(cfg):
    ESTADO.mkdir(parents=True, exist_ok=True, mode=0o700)
    ruta = ESTADO / ("demo.db" if cfg["demo"] else "historial.db")
    os.close(os.open(ruta, os.O_CREAT | os.O_RDWR, 0o600))
    db = sqlite3.connect(ruta, timeout=20)
    db.executescript("""
        PRAGMA journal_mode=WAL; PRAGMA synchronous=NORMAL;
        CREATE TABLE IF NOT EXISTS eventos(id TEXT PRIMARY KEY, t INT, n INT, bloqueado INT, riesgo TEXT, dir TEXT, ip TEXT, pais TEXT, puerto INT, serv TEXT, dato TEXT);
        CREATE INDEX IF NOT EXISTS por_tiempo ON eventos(t);
        CREATE TABLE IF NOT EXISTS avisos(clave TEXT, t INT, nivel TEXT, titulo TEXT, texto TEXT, n INT);
        CREATE TABLE IF NOT EXISTS tasa(t INT PRIMARY KEY, baja REAL, sube REAL);
        CREATE TABLE IF NOT EXISTS meta(k TEXT PRIMARY KEY, v TEXT);
    """)
    return db


def meta(db, k, v=None):
    if v is not None:
        db.execute("INSERT OR REPLACE INTO meta VALUES(?,?)", (k, str(v)))
        return v
    r = db.execute("SELECT v FROM meta WHERE k=?", (k,)).fetchone()
    return r[0] if r else None


def interesa(f):
    return f["bloqueado"] or f["riesgo"] != "low"


def anotar(db, flujos):
    filas = []
    for f in flujos:
        if not f["id"] or not f["t"] or not interesa(f):
            continue
        otro = f["a"] if f["dir"] == "sale" else f["de"]        # la punta de afuera: el atacante o el destino peligroso
        filas.append((f["id"], f["t"], f["n"], int(f["bloqueado"]), f["riesgo"], f["dir"], otro["ip"], otro["pais"], f["a"]["puerto"], f["serv"] or f["proto"], json.dumps(f, ensure_ascii=False)))
    db.executemany("INSERT INTO eventos VALUES(?,?,?,?,?,?,?,?,?,?,?) ON CONFLICT(id) DO UPDATE SET t=excluded.t, n=max(n, excluded.n), riesgo=excluded.riesgo, dato=excluded.dato", filas)
    return len(filas)


def bajar(consola, sitio, desde, hasta, filtro, apps, paginas=PAGINAS):
    """Todos los registros de una ventana. Devuelve (flujos, completo)."""
    salida, vistos = [], set()
    for pagina in range(paginas):
        cuerpo = {"timestampFrom": int(desde * 1000), "timestampTo": int(hasta * 1000), "pageNumber": pagina, "pageSize": PAGINA, **filtro}
        r = consola.pedir("POST", f"/v2/api/site/{quote(sitio)}/traffic-flows", cuerpo)
        lote = r.get("data") if isinstance(r, dict) else None
        if not isinstance(lote, list):
            raise Falla("servidor", "La consola cambió el formato de los flujos. Buscá una versión más nueva del widget.")
        nuevos = [f for f in (flujo(x, apps) for x in lote if isinstance(x, dict)) if f["id"] not in vistos]
        vistos.update(f["id"] for f in nuevos)
        salida += nuevos
        if not nuevos or not r.get("has_next"):    # sin nuevos: esa versión ignora la paginación
            return salida, True
    return salida, False


def actualizar_historial(consola, cfg, db, apps, ahora):
    """Trae lo nuevo desde la última lectura y, de a un día por vez, completa hacia atrás."""
    hasta = float(meta(db, "hasta") or 0)
    desde = max(hasta - SOLAPE, ahora - 86400) if hasta else ahora - 86400
    if hasta and hasta - SOLAPE < ahora - 86400:   # la PC estuvo apagada más de un día: se rehace el relleno
        meta(db, "fondo", ahora - 86400)
    for filtro in ({"action": ["blocked"]}, {"risk": ["medium", "high"]}):
        anotar(db, bajar(consola, cfg["sitio"], desde, ahora, filtro, apps)[0])
    if not hasta:
        meta(db, "fondo", ahora - 86400)
    meta(db, "hasta", ahora)
    db.commit()


def rellenar(consola, cfg, db, apps, ahora):
    fondo, limite = float(meta(db, "fondo") or ahora), ahora - cfg["dias"] * 86400
    if fondo <= limite + 60:
        return
    desde = max(fondo - 86400, limite)
    for filtro in ({"action": ["blocked"]}, {"risk": ["medium", "high"]}):
        anotar(db, bajar(consola, cfg["sitio"], desde, fondo, filtro, apps)[0])
    meta(db, "fondo", desde)
    db.commit()


def podar(db, cfg, ahora):
    if ahora - float(meta(db, "poda") or 0) < 6 * 3600:
        return
    db.execute("DELETE FROM eventos WHERE t<?", (ahora - cfg["dias"] * 86400,))
    db.execute("DELETE FROM avisos WHERE t<?", (ahora - 90 * 86400,))
    db.execute("DELETE FROM tasa WHERE t<?", (ahora - 7 * 86400,))
    meta(db, "poda", ahora)
    db.commit()


# ---------- análisis ----------
def _lista(texto, tope=8):
    return [x for x in dict.fromkeys(str(texto or "").split(",")) if x and x != "0"][:tope]


def bloque(ip):
    """La red a la que pertenece una IP: /24 en IPv4, /48 en IPv6."""
    if ":" in ip:
        return ":".join(ip.split(":")[:3]) + "::/48"
    return ip.rsplit(".", 1)[0] + ".0/24" if ip.count(".") == 3 else ip


def persistentes(db, cfg, ahora):
    """Orígenes que insisten: muchos intentos, sostenidos en el tiempo y que siguen ahora."""
    p, ignorar = cfg["persistente"], set(cfg["ignorar"])
    filas = db.execute("SELECT ip, pais, t, n, puerto, serv FROM eventos WHERE t>=? AND dir='entra' AND ip<>''", (ahora - p["ventana"] * 60,)).fetchall()
    ips, redes = {}, {}
    for ip, pais, t, n, puerto, serv in filas:
        if ip in ignorar:
            continue
        for grupo, k in ((ips, ip), (redes, (bloque(ip), pais))):
            g = grupo.setdefault(k, {"ip": k if grupo is ips else k[0], "pais": pais, "n": 0, "desde": t, "hasta": t, "ips": set(), "puertos": set(), "servicios": set()})
            g["n"] += n
            g["desde"], g["hasta"] = min(g["desde"], t), max(g["hasta"], t)
            g["ips"].add(ip)
            g["puertos"].add(puerto)
            g["servicios"].add(f"{serv} {puerto}" if serv in ("TCP", "UDP") and puerto else serv)

    def insiste(g, minimo):
        return g["n"] >= minimo and g["hasta"] - g["desde"] >= p["minutos"] * 60 and ahora - g["hasta"] <= max(900, p["minutos"] * 60)

    salida = [g for g in ips.values() if insiste(g, p["intentos"])]
    if p["red"]:                                   # varias IP de la misma red que se turnan para no llamar la atención
        solas = {bloque(g["ip"]) for g in salida}
        salida += [g for g in redes.values() if len(g["ips"]) >= 3 and g["ip"] not in solas and insiste(g, 2 * p["intentos"])]
    for g in salida:
        cuales = sorted(x for x in g["servicios"] if x)
        g["equipos"], g["puertos"], g["servicios"] = len(g.pop("ips")), sorted(x for x in g["puertos"] if x)[:8], cuales if len(cuales) <= 6 else [f"{len(cuales)} puertos distintos"]
    return sorted(salida, key=lambda g: -g["n"])


def analizar(db, periodo, ahora):
    """Cuenta registros, igual que la consola. Un registro puede juntar varios intentos seguidos: esos van aparte."""
    desde = ahora - PERIODOS[periodo]
    ataque = "t>=? AND bloqueado=1 AND dir='entra'"
    paises = {p or "??": {"n": n, "ips": i, "ultimo": u} for p, n, i, u in db.execute(f"SELECT pais, COUNT(*), COUNT(DISTINCT ip), MAX(t) FROM eventos WHERE {ataque} GROUP BY pais", (desde,))}
    atacantes = [{"ip": ip, "pais": pais or "??", "n": n, "intentos": k, "desde": a, "hasta": b, "servicios": _lista(s, 6), "puertos": [int(x) for x in _lista(pu)], "npuertos": np, "politica": pol or ""}
                 for ip, pais, n, k, a, b, s, pu, np, pol, _ in db.execute(f"""
        SELECT * FROM (SELECT ip, pais, COUNT(*) s, SUM(n) k, MIN(t), MAX(t), GROUP_CONCAT(DISTINCT CASE WHEN serv IN ('TCP','UDP') AND puerto>0 THEN serv||' '||puerto ELSE serv END), GROUP_CONCAT(DISTINCT puerto), COUNT(DISTINCT puerto), MAX(json_extract(dato,'$.politica')),
            ROW_NUMBER() OVER (PARTITION BY pais ORDER BY COUNT(*) DESC, SUM(n) DESC, MAX(t) DESC) o FROM eventos WHERE {ataque} AND ip<>'' GROUP BY ip) WHERE o<=40 ORDER BY s DESC, k DESC LIMIT 600""", (desde,))]
    puertos = [{"puerto": p, "serv": s or "", "n": n} for p, s, n in db.execute(f"SELECT puerto, MAX(serv), COUNT(*) s FROM eventos WHERE {ataque} AND puerto>0 GROUP BY puerto ORDER BY s DESC LIMIT 10", (desde,))]
    tramos = 60 if periodo == "HOUR" else 48 if periodo == "DAY" else 56 if periodo == "WEEK" else 60
    ancho = PERIODOS[periodo] / tramos
    linea = [[int(desde + i * ancho), 0, 0] for i in range(tramos)]
    for i, riesgo, n in db.execute("SELECT CAST((t-?)/? AS INT), riesgo<>'low', COUNT(*) FROM eventos WHERE t>=? GROUP BY 1, 2", (desde, ancho, desde)):
        if 0 <= i < tramos:
            linea[i][2 if riesgo else 1] += n
    ultimos = lambda donde, tope: [json.loads(d) for d, in db.execute(f"SELECT dato FROM eventos WHERE {donde} ORDER BY t DESC LIMIT ?", (desde, tope))]
    total = db.execute("SELECT COUNT(*), COUNT(DISTINCT CASE WHEN dir='entra' THEN ip END) FROM eventos WHERE t>=? AND bloqueado=1", (desde,)).fetchone()
    return {
        "paises": paises, "atacantes": atacantes, "puertos": puertos, "linea": linea, "registros": total[0], "ipsDistintas": total[1],
        "bloqueos": ultimos("t>=? AND bloqueado=1", 300), "riesgos": ultimos("t>=? AND riesgo<>'low'", 200), "cobertura": int(float(meta(db, "fondo") or ahora)),
        "avisos": [{"t": t, "nivel": n, "titulo": ti, "texto": te} for t, n, ti, te in db.execute("SELECT t, nivel, titulo, texto FROM avisos ORDER BY t DESC LIMIT 60")],
    }


def nivel_actual(db, ataques, ahora):
    r = {x for x, in db.execute("SELECT DISTINCT riesgo FROM eventos WHERE t>=?", (ahora - 3600,))}
    return "preocupante" if "high" in r else "ataque" if ataques else "sospechoso" if "medium" in r else "normal"


# ---------- alertas ----------
PAISES = {}


def nombre_pais(c):
    if not PAISES:
        try:
            PAISES.update(re.findall(r'^"([A-Z]{2})": \["([^"]+)"', (AQUI.parent / "ui" / "Paises.js").read_text(encoding="utf-8"), re.M))
        except OSError:
            pass
        PAISES.setdefault("", "origen desconocido")
    return PAISES.get(c, c)


def notificar(titulo, texto, grave=False):
    """El texto trae datos de la red (dominios, firmas): se escapa para que no se interprete como formato."""
    orden = ["notify-send", "-a", "SOC UniFi", "-i", str(AQUI.parent / "ui" / "escudo.svg"), "-u", "critical" if grave else "normal", "-h", "string:desktop-entry:org.kde.plasmashell", "--", titulo, html.escape(texto, quote=False)]
    try:
        return subprocess.run(orden, capture_output=True, timeout=8).returncode == 0
    except (OSError, subprocess.TimeoutExpired):
        return False


def minutos(s):
    m = int(s // 60)
    return f"{m} min" if m < 60 else f"{m // 60} h {m % 60} min" if m % 60 else f"{m // 60} h"


def pendientes(db, cfg, ataques, desde, ahora):
    """Alertas que corresponden ahora: (clave, nivel, título, texto, n). No las manda."""
    salida, quiere, silencio, ignorar = [], cfg["avisos"], cfg["persistente"]["silencio"] * 60, set(cfg["ignorar"])

    def callada(clave, n=0):
        r = db.execute("SELECT t, n FROM avisos WHERE clave=? ORDER BY t DESC LIMIT 1", (clave,)).fetchone()
        return bool(r) and ahora - r[0] < silencio and n < 3 * max(1, r[1])     # si se triplica, se avisa de nuevo

    grupos = {}
    for dato, in db.execute("SELECT dato FROM eventos WHERE riesgo<>'low' AND t>=? ORDER BY t", (desde,)):
        f = json.loads(dato)
        nivel = "preocupante" if f["riesgo"] == "high" else "sospechoso"
        otro = f["a"] if f["dir"] == "sale" else f["de"]
        if quiere[nivel] and otro["ip"] not in ignorar:
            grupos.setdefault((nivel, otro["ip"], f["firma"] or f["politica"]), []).append(f)
    for (nivel, ip, motivo), fs in grupos.items():
        f, n = fs[-1], sum(x["n"] for x in fs)
        clave = f"{nivel}:{ip}:{motivo}"
        if callada(clave, n):
            continue
        otro, propio = (f["a"], f["de"]) if f["dir"] == "sale" else (f["de"], f["a"])
        sentido = "conexión saliente hacia" if f["dir"] == "sale" else "desde"
        partes = [f"{sentido} {ip}" + (f" ({nombre_pais(otro['pais'])})" if otro["pais"] else ""), f"Equipo: {propio['nombre'] or 'sin nombre'}" + (f", puerto {f['a']['puerto']}" if f["a"]["puerto"] else "")]
        if motivo:
            partes.append(motivo)
        partes.append("Bloqueado por la consola." if f["bloqueado"] else "La consola lo permitió: conviene revisarlo.")
        texto = "\n".join(partes)
        salida.append((clave, nivel, f"Intrusión de nivel {nivel}", texto[0].upper() + texto[1:], n))
    if quiere["persistente"]:
        for a in ataques:
            clave = f"ataque:{a['ip']}"
            if callada(clave, a["n"]):
                continue
            contra = ", ".join(a["servicios"][:4]) or "varios puertos"
            red = f" desde {a['equipos']} equipos" if a["equipos"] > 1 else ""
            salida.append((clave, "ataque", f"Ataque prolongado desde {nombre_pais(a['pais'])}", f"{a['ip']}: {a['n']} intentos{red} en {minutos(a['hasta'] - a['desde'])}, contra {contra}.", a["n"]))
    return salida


def avisar(db, cfg, ataques, ahora, mandar=notificar):
    desde = float(meta(db, "desde") or meta(db, "desde", ahora))      # primera vez: no avisa sobre lo viejo
    lista = pendientes(db, cfg, ataques, max(desde, ahora - 3600), ahora)
    orden = {"preocupante": 0, "ataque": 1, "sospechoso": 2}
    lista.sort(key=lambda a: (orden[a[1]], -a[4]))
    sueltas, resto = (lista, []) if len(lista) <= 4 else (lista[:3], lista[3:])   # una ráfaga no llena la pantalla
    enviadas = [a for a in sueltas if mandar(a[2], a[3], a[1] == "preocupante")]
    if resto and mandar(f"{len(resto)} alertas más", "\n".join(f"{a[2]}: {a[0].split(':', 1)[1].rsplit(':', 1)[0] if a[1] != 'ataque' else a[0][7:]}" for a in resto[:6]), any(a[1] == "preocupante" for a in resto)):
        enviadas += resto
    db.executemany("INSERT INTO avisos VALUES(?,?,?,?,?,?)", [(c, int(ahora), n, ti, te, k) for c, n, ti, te, k in enviadas])
    db.commit()
    return enviadas


# ---------- lecturas ----------
def leer_info(consola, cfg):
    info = consola.pedir("GET", "/integration/v1/info")
    sitios = consola.pedir("GET", "/integration/v1/sites?limit=200").get("data") or []
    s = next((x for x in sitios if cfg["sitio"] in (x.get("internalReference"), x.get("name"), x.get("id"))), sitios[0] if sitios else {})
    serie = ""                                      # las series de internet usan otro identificador del mismo sitio
    try:
        for x in consola.pedir("GET", "/api/self/sites").get("data") or []:
            if s.get("id") and x.get("external_id") == s["id"] or x.get("name") == (s.get("internalReference") or cfg["sitio"]):
                serie = str(x.get("_id") or "")
    except Falla as e:
        if e.clase in ("red", "rechazo", "certificado"):
            raise
    return {"version": str(info.get("applicationVersion") or ""), "sitio": str(s.get("name") or cfg["sitio"]), "id": str(s.get("id") or ""), "serie": serie, "sitios": [{"ref": x.get("internalReference") or "default", "nombre": x.get("name") or ""} for x in sitios]}


def leer_catalogo(consola):
    apps, desde = {}, 0
    while True:
        r = consola.pedir("GET", f"/integration/v1/dpi/applications?limit=200&offset={desde}")
        lote = r.get("data") or []
        apps.update({str(a["id"]): str(a["name"]) for a in lote if "id" in a and "name" in a})
        desde += len(lote)
        if not lote or desde >= num(r.get("totalCount")):
            return apps


def leer_tasa(consola, cfg, info):
    """Velocidad actual de internet, en bits por segundo: (bajada, subida)."""
    try:
        partes = {s.get("subsystem"): s for s in consola.pedir("GET", f"/api/s/{quote(cfg['sitio'])}/stat/health").get("data") or [] if isinstance(s, dict)}
        for s in ("www", "wan"):
            if "rx_bytes-r" in partes.get(s, {}):
                return num(partes[s]["rx_bytes-r"]) * 8, num(partes[s].get("tx_bytes-r")) * 8
    except Falla as e:
        if e.clase in ("red", "rechazo", "certificado"):
            raise
    base = f"/integration/v1/sites/{quote(info['id'])}/devices"       # camino oficial, por si el otro cambia
    for d in consola.pedir("GET", base + "?limit=200").get("data") or []:
        if "gateway" in str(d.get("features")).lower():
            u = consola.pedir("GET", f"{base}/{quote(str(d['id']))}/statistics/latest").get("uplink") or {}
            return num(u.get("rxRateBps")), num(u.get("txRateBps"))
    raise Falla("servidor", "La consola no informa la velocidad de internet.", 404)


def leer_wan(consola, cfg, info, periodo, ahora):
    """Historial de internet: [[hora, Mbps de bajada, Mbps de subida], …]"""
    desde, hasta = int((ahora - PERIODOS[periodo]) * 1000), int(ahora * 1000)
    corto = periodo in ("HOUR", "DAY")
    puntos = []
    try:                                            # Network 11 en adelante
        q = {"schema": "wanBySite", "bucket": "OF_5_MINUTES" if corto else "OF_1_HOUR" if periodo == "WEEK" else "OF_8_HOURS", "start": desde, "end": hasta}
        series = consola.pedir("GET", f"/v2/api/stats/series?{urlencode(q)}") or []
        if len(series) > 1:                         # varios sitios: sólo el elegido
            series = [x for x in series if x.get("siteId") in (info.get("serie"), info["id"])]
        for serie in series:
            for p in serie.get("series") or []:
                seg = num(p.get("duration")) / 1000 or 300
                puntos.append([int(num(p.get("timestamp")) / 1000), num(p.get("rxBytes")) * 8 / seg / 1e6, num(p.get("txBytes")) * 8 / seg / 1e6])
    except (Falla, AttributeError, TypeError) as e:
        if isinstance(e, Falla) and e.clase in ("red", "rechazo", "certificado"):
            raise
    if not puntos:                                  # Network 9 y 10
        cada, seg = ("5minutes", 300) if corto else ("hourly", 3600)
        r = consola.pedir("POST", f"/api/s/{quote(cfg['sitio'])}/stat/report/{cada}.site", {"attrs": ["wan-rx_bytes", "wan-tx_bytes", "time"], "start": desde, "end": hasta})
        puntos = [[int(num(p.get("time")) / 1000), num(p.get("wan-rx_bytes")) * 8 / seg / 1e6, num(p.get("wan-tx_bytes")) * 8 / seg / 1e6] for p in r.get("data") or []]
    juntos = {}
    for t, a, b in puntos:                          # con dos conexiones a internet, se suman
        x = juntos.setdefault(t, [t, 0, 0])
        x[1] += a
        x[2] += b
    return [[t, round(a, 3), round(b, 3)] for t, a, b in sorted(juntos.values())]


def leer_actividad(consola, cfg, periodo, apps, ahora):
    """Consumo por aplicación, como la pestaña Actividad."""
    q = urlencode({"start": int((ahora - PERIODOS[periodo]) * 1000), "end": int(ahora * 1000), "includeUnidentified": "true"})
    r = consola.pedir("GET", f"/v2/api/site/{quote(cfg['sitio'])}/traffic?{q}", espera=30)
    suma = {}
    for c in r.get("client_usage_by_app") or []:
        quien = c.get("client") or {}
        nombre = str(quien.get("name") or quien.get("display_name") or quien.get("hostname") or quien.get("mac") or "")
        for u in c.get("usage_by_app") or []:
            a = suma.setdefault(app_id(u.get("category"), u.get("application")), {"baja": 0, "sube": 0, "quien": {}})
            b, s = num(u.get("bytes_received")), num(u.get("bytes_transmitted"))
            a["baja"] += b
            a["sube"] += s
            a["quien"][nombre] = a["quien"].get(nombre, 0) + (b + s or num(u.get("total_bytes")))
    lista = [{"app": nombre_app(apps, k) or "Sin identificar", "baja": v["baja"], "sube": v["sube"], "total": v["baja"] + v["sube"], "clientes": len(v["quien"]), "principal": max(v["quien"], key=v["quien"].get) if v["quien"] else ""} for k, v in suma.items()]
    lista.sort(key=lambda a: -a["total"])
    return lista[:60]


def leer_stats(consola, cfg, periodo, apps):
    r = consola.pedir("GET", f"/v2/api/site/{quote(cfg['sitio'])}/traffic-flow-latest-statistics?period={periodo}&top=12")
    if not isinstance(r, dict):
        raise Falla("servidor", "La consola cambió el formato del resumen.")
    por_riesgo = lambda k: {x: int(num((r.get(k) or {}).get(x))) for x in RIESGOS}
    lista = lambda k, *campos: [{n: x.get(o) for n, o in campos} for x in r.get(k) or [] if isinstance(x, dict)]
    clientes = (("nombre", "client_name"), ("mac", "client_mac"), ("n", "count"))
    regiones = r.get("blocked_count_by_region") or {}
    return {
        "permitidos": por_riesgo("allowed_count_by_risk"), "bloqueados": por_riesgo("blocked_count_by_risk"),
        "trafico": {k: int(num(v)) for k, v in (r.get("all_count_by_region") or {}).items() if len(k) == 2},
        "clientes": [{"nombre": c["nombre"] or c["mac"] or "", "n": int(num(c["n"]))} for c in lista("top_all_count_by_client", *clientes)],
        "afectados": [{"nombre": c["nombre"] or c["mac"] or "", "n": int(num(c["n"]))} for c in lista("top_blocked_count_by_client", *clientes)],
        "destinos": [{"nombre": str(d.get("destination") or ""), "pais": str(d.get("mostFrequentRegion") or d.get("most_frequent_region") or ""), "n": int(num(d.get("count")))} for d in r.get("top_all_count_by_destination") or []],
        "apps": [{"nombre": nombre_app(apps, app_id(a.get("category_id"), a.get("application_id"))) or "Sin identificar", "n": int(num(a.get("bytes")))} for a in r.get("top_all_traffic_by_application") or []],
        "politicas": [{"nombre": str(p.get("policy_name") or p.get("policy_type") or ""), "n": int(num(p.get("count")))} for p in r.get("top_blocked_count_by_policy") or []],
        "casa": max(regiones, key=lambda k: num(regiones[k])) if regiones else "",
    }


def refrescar(cache, consola, cfg, db, periodo, maximo, forzar, ahora):
    """Renueva sólo lo que venció. Lo liviano y lo pesado tienen ritmos distintos."""
    hora = cache.setdefault("hora", {})
    parcial = cache.setdefault("parcial", {})

    def vencido(que, plazo):
        return ahora - hora.get(que, 0) >= plazo or (forzar and plazo < 3600)

    if vencido("info", VIGENCIA["info"]) or "serie" not in (cache.get("info") or {}):
        cache["info"] = leer_info(consola, cfg)
        hora["info"] = ahora
    archivo = ESTADO / ("apps-demo.json" if cfg["demo"] else "apps.json")
    apps = leer_json(archivo, {})
    if not apps or (vencido("catalogo", VIGENCIA["catalogo"])):
        try:
            apps = leer_catalogo(consola) or apps
            guardar_json(archivo, apps)
        except Falla as e:
            if e.clase in ("red", "rechazo", "certificado"):
                raise
        hora["catalogo"] = ahora
    if vencido("flujos", maximo):
        actualizar_historial(consola, cfg, db, apps, ahora)
        # Si se piden todos juntos, la consola resume los bloqueados. Se piden los permitidos y se suman los que ya están en el historial.
        ultimos = bajar(consola, cfg["sitio"], ahora - 3600, ahora, {"action": ["allowed"]}, apps, 1)[0]
        ultimos += [json.loads(d) for d, in db.execute("SELECT dato FROM eventos WHERE t>=? AND bloqueado=1", (ahora - 3600,))]
        cache["flujos"] = sorted(ultimos, key=lambda f: -f["t"])[:600]
        hora["flujos"] = ahora

    tareas = {}
    if vencido("tasa", maximo):
        tareas["tasa"] = lambda: leer_tasa(consola, cfg, cache["info"])
    for que, f in (("stats", lambda: leer_stats(consola, cfg, periodo, apps)), ("wan", lambda: leer_wan(consola, cfg, cache["info"], periodo, ahora)), ("actividad", lambda: leer_actividad(consola, cfg, periodo, apps, ahora))):
        if vencido(f"{que}:{periodo}", VIGENCIA[que]):
            tareas[f"{que}:{periodo}"] = f
    with ThreadPoolExecutor(3) as grupo:
        for que, futuro in {k: grupo.submit(f) for k, f in tareas.items()}.items():
            try:
                cache[que] = futuro.result()
                parcial.pop(que, None)
            except Falla as e:                      # una sección que falla no arrastra a las demás
                if e.clase in ("rechazo", "certificado"):
                    raise
                parcial[que] = str(e)
            except (AttributeError, KeyError, TypeError, ValueError):
                parcial[que] = "La consola respondió con un formato que esta versión del widget no conoce."
            hora[que] = ahora
    if "tasa" in tareas and "tasa" not in parcial:
        db.execute("INSERT OR REPLACE INTO tasa VALUES(?,?,?)", (int(ahora), *cache["tasa"]))
        db.commit()


def abrir_consola(cfg):
    if cfg["demo"]:
        sys.path.insert(0, str(AQUI))
        from demostracion import Demostracion
        return Demostracion()
    if not cfg["host"]:
        raise Falla("host", "Falta la dirección de la consola UniFi.")
    return Consola(cfg, leer_clave())


def leer(periodo, maximo, forzar):
    ahora, cfg, falla = time.time(), configuracion(), None
    MARCHA.mkdir(parents=True, exist_ok=True, mode=0o700)
    guardado = MARCHA / ("lectura-demo.json" if cfg["demo"] else "lectura.json")
    with open(MARCHA / "cerrojo", "w") as cerrojo:
        fcntl.flock(cerrojo, fcntl.LOCK_EX)
        ahora = time.time()
        cache, db = leer_json(guardado, {}), abrir_historial(cfg)
        maximo = min(maximo or cfg["intervalo"], cfg["intervalo"]) - 2
        try:
            consola = abrir_consola(cfg)
            refrescar(cache, consola, cfg, db, periodo, maximo, forzar, ahora)
            cache["leido"] = cache["hora"]["flujos"]
        except Falla as e:
            falla = {"clase": e.clase, "mensaje": str(e)}
        guardar_json(guardado, cache)
        ataques = persistentes(db, cfg, ahora)
        if not falla and not cfg["demo"]:
            avisar(db, cfg, ataques, ahora)
        a = analizar(db, periodo, ahora)
        stats = cache.get(f"stats:{periodo}") or {}
        casa = cfg["pais"] or stats.get("casa") or meta(db, "casa") or ""
        if casa and casa != meta(db, "casa"):
            meta(db, "casa", casa)
            db.commit()
        bloqueados = stats.get("bloqueados") or {"low": a["registros"], "medium": 0, "high": 0}
        permitidos = stats.get("permitidos") or {}
        tasa = cache.get("tasa") or [0, 0]
        salida = {
            "falla": falla, "leido": cache.get("leido", 0), "periodo": periodo, "demo": cfg["demo"], "casa": casa, "config": {k: v for k, v in cfg.items() if k != "huella"},
            "info": {k: v for k, v in (cache.get("info") or {}).items() if k in ("version", "sitio")},
            "nivel": nivel_actual(db, ataques, ahora), "ataques": ataques, **a,
            "tasa": {"baja": tasa[0], "sube": tasa[1], "serie": [[t, b, s] for t, b, s in db.execute("SELECT t, baja, sube FROM tasa WHERE t>=? ORDER BY t", (ahora - 1800,))]},
            "resumen": {"total": sum(permitidos.values()) + sum(bloqueados.values()) if stats else None, "bloqueados": sum(bloqueados.values()),
                        "sospechosos": bloqueados["medium"] + permitidos.get("medium", 0), "preocupantes": bloqueados["high"] + permitidos.get("high", 0)},
            "trafico": stats.get("trafico") or {}, **{k: stats.get(k) or [] for k in ("clientes", "afectados", "destinos", "apps", "politicas")},
            "flujos": cache.get("flujos") or [], "wan": cache.get(f"wan:{periodo}") or [], "actividad": cache.get(f"actividad:{periodo}") or [],
            "parcial": {k.split(":")[0]: v for k, v in (cache.get("parcial") or {}).items() if k in ("tasa",) or k.endswith(":" + periodo)},
        }
        if not falla and cache.get("leido") == ahora:   # lo pesado va al final y sólo tras una lectura nueva
            podar(db, cfg, ahora)
            try:
                rellenar(consola, cfg, db, leer_json(ESTADO / ("apps-demo.json" if cfg["demo"] else "apps.json"), {}), ahora)
            except Falla:
                pass
        db.close()
    return salida


# ---------- órdenes ----------
def probar(clave=None):
    cfg = configuracion()
    if cfg["demo"] and not clave:
        return {"bien": True, "mensaje": "Modo de demostración: no se conecta a ninguna consola."}
    try:
        if not cfg["host"]:
            raise Falla("host", "Falta la dirección de la consola UniFi.")
        consola = Consola(cfg, clave or leer_clave())
        info = leer_info(consola, cfg)
        bajar(consola, cfg["sitio"], time.time() - 600, time.time(), {}, {}, 1)
    except Falla as e:
        return {"bien": False, "clase": e.clase, "mensaje": str(e)}
    return {"bien": True, "mensaje": f"Conexión correcta con UniFi Network {info['version']}, sitio «{info['sitio']}».", "sitios": info["sitios"]}


def pedir_clave(terminal):
    dialogo = None if terminal else shutil.which("kdialog")
    if not terminal and not dialogo and not sys.stdin.isatty():
        return {"bien": False, "clase": "programa", "mensaje": f"Falta kdialog para pedir la API Key en una ventana. Instalalo, o ejecutá en una terminal: python3 {Path(__file__).resolve()} clave --terminal"}
    if not configuracion()["host"]:
        return {"bien": False, "clase": "host", "mensaje": "Primero guardá la dirección de la consola UniFi."}
    texto = "Pegá la API Key de UniFi.\nSe crea en la consola: Network, Integrations, Create New API Key."
    while True:
        if dialogo:
            r = subprocess.run([dialogo, "--title", "SOC UniFi", "--password", texto], capture_output=True, text=True)
            if r.returncode:
                return {"bien": False, "clase": "cancelado", "mensaje": "No se cambió la API Key."}
            clave = r.stdout.strip()
        elif sys.stdin.isatty():
            clave = getpass.getpass("API Key de UniFi (no se ve al escribir): ").strip()
        else:
            clave = sys.stdin.readline().strip()
        if not re.fullmatch(r"[\x21-\x7e]{8,512}", clave):
            r = {"bien": False, "clase": "rechazo", "mensaje": "Eso no parece una API Key."}
        else:
            r = probar(clave)
        if r["bien"] or r.get("clase") in ("red", "certificado"):     # sin conexión no se la puede juzgar: se guarda igual
            donde = guardar_clave(clave)
            (MARCHA / "lectura.json").unlink(missing_ok=True)
            r["guardada"] = donde
            r["mensaje"] += " La API Key quedó guardada en el llavero." if donde == "llavero" else f" No hay llavero en este sistema: la API Key quedó en {CLAVE_ARCHIVO}, legible sólo por tu usuario."
            return r
        if not dialogo:
            return r
        texto = r["mensaje"] + "\nProbá de nuevo."


def estado():
    try:
        leer_clave()
        hay = True
    except Falla:
        hay = False
    c = configuracion()
    return {"config": c, "tieneClave": hay, "llavero": bool(shutil.which("secret-tool")), "version": VERSION}


def confiar():
    configurar({"huella": ""})
    r = probar()
    r["huella"] = configuracion()["huella"]
    return r


def borrar_historial():
    for n in ("historial.db", "demo.db"):
        for cola in ("", "-wal", "-shm"):
            (ESTADO / (n + cola)).unlink(missing_ok=True)
    for r in (MARCHA / "lectura.json", MARCHA / "lectura-demo.json"):
        r.unlink(missing_ok=True)
    return {"bien": True, "mensaje": "Se borró el historial local. Se vuelve a completar desde la consola."}


def main():
    p = argparse.ArgumentParser(description="Lector de datos de los widgets SOC para UniFi")
    o = p.add_subparsers(dest="orden", required=True)
    l = o.add_parser("leer")
    l.add_argument("--periodo", choices=PERIODOS, default="DAY")
    l.add_argument("--max", type=int, default=0)
    l.add_argument("--forzar", action="store_true")
    o.add_parser("configurar").add_argument("json")
    o.add_parser("clave").add_argument("--terminal", action="store_true")
    for n in ("estado", "probar", "confiar", "olvidar-clave", "probar-aviso", "borrar-historial"):
        o.add_parser(n)
    a = p.parse_args()
    if a.orden == "leer":
        r = leer(a.periodo, a.max, a.forzar)
    elif a.orden == "configurar":
        try:
            cambios = json.loads(a.json)
        except ValueError:
            p.error("la configuración no es JSON válido")
        try:
            r = configurar(cambios if isinstance(cambios, dict) else {})
        except Falla as e:                         # no se guardó nada: queda la configuración anterior
            r = {"bien": False, "clase": e.clase, "mensaje": str(e)}
    elif a.orden == "clave":
        r = pedir_clave(a.terminal)
    elif a.orden == "olvidar-clave":
        olvidar_clave()
        r = {"bien": True, "mensaje": "Se borró la API Key."}
    elif a.orden == "probar-aviso":
        bien = notificar("Ataque prolongado desde Países Bajos", "203.0.113.24: 48 intentos en 35 min, contra SSH, Telnet.\nEs una alerta de prueba.")
        r = {"bien": bien, "mensaje": "Alerta enviada." if bien else "No se pudo mandar la alerta: falta notify-send (paquete libnotify)."}
    else:
        r = {"estado": estado, "probar": probar, "confiar": confiar, "borrar-historial": borrar_historial}[a.orden]()
    json.dump(r, sys.stdout, ensure_ascii=False, separators=(",", ":"))


if __name__ == "__main__":
    main()
