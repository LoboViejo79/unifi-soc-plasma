#!/usr/bin/env python3
"""Pruebas del lector contra una consola falsa por HTTPS. No usan la red ni tocan tu configuración.

  python3 pruebas/test_unifi_soc.py
"""
import contextlib
import json
import os
import ssl
import subprocess
import sys
import tempfile
import threading
import time
import unittest
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path

BASE = tempfile.mkdtemp(prefix="unifi-soc-prueba-")
for v in ("XDG_CONFIG_HOME", "XDG_STATE_HOME", "XDG_RUNTIME_DIR"):
    os.environ[v] = str(Path(BASE) / v)
CLAVE = "clave-de-prueba-0123456789"
os.environ["UNIFI_SOC_API_KEY"] = CLAVE
sys.path.insert(0, str(Path(__file__).resolve().parent.parent / "comun" / "code"))
sys.dont_write_bytecode = True
import demostracion  # noqa: E402
import unifi_soc as u  # noqa: E402

AHORA = time.time()


class ConsolaFalsa(BaseHTTPRequestHandler):
    datos, pedidos, modo = demostracion.Demostracion(), [], ""
    protocol_version = "HTTP/1.1"

    def log_message(self, *a):
        pass

    def responder(self):
        largo = int(self.headers.get("Content-Length") or 0)
        cuerpo = json.loads(self.rfile.read(largo)) if largo else None
        type(self).pedidos.append((self.command, self.path, self.headers.get("X-API-KEY"), cuerpo))
        estado, r = 200, {}
        if self.headers.get("X-API-KEY") != CLAVE:
            estado = 401
        elif self.modo == "desvio":
            estado = 307
        elif self.modo == "sin-resumen" and "statistics" in self.path:
            estado = 404
        elif self.modo == "formato" and self.path.endswith("traffic-flows"):
            r = {"otra": "cosa"}
        elif self.modo == "sin-paginas" and self.path.endswith("traffic-flows"):
            r = {**self.datos.pedir("POST", "/traffic-flows", {**cuerpo, "pageNumber": 0, "pageSize": 50}), "has_next": True}
        else:
            r = self.datos.pedir(self.command, self.path.removeprefix(u.RED), cuerpo)
        b = json.dumps(r).encode()
        self.send_response(estado)
        if estado == 307:
            self.send_header("Location", "https://192.0.2.1/robo")
        self.send_header("Content-Length", str(len(b)))
        self.end_headers()
        self.wfile.write(b)

    do_GET = do_POST = responder


@contextlib.contextmanager
def consola(modo="", nombre="uno"):
    llave, cert = Path(BASE) / f"{nombre}.key", Path(BASE) / f"{nombre}.crt"
    if not cert.exists():
        subprocess.run(["openssl", "req", "-x509", "-newkey", "ec", "-pkeyopt", "ec_paramgen_curve:prime256v1", "-nodes", "-keyout", llave, "-out", cert, "-days", "2", "-subj", "/CN=unifi.local"], check=True, capture_output=True)
    clase = type("Falsa", (ConsolaFalsa,), {"modo": modo, "pedidos": []})
    s = ThreadingHTTPServer(("127.0.0.1", 0), clase)
    s.handle_error = lambda *a: None                       # las conexiones que se cortan a propósito no son un problema
    ctx = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
    ctx.load_cert_chain(cert, llave)
    s.socket = ctx.wrap_socket(s.socket, server_side=True)
    threading.Thread(target=s.serve_forever, args=(0.02,), daemon=True).start()
    try:
        yield f"127.0.0.1:{s.server_port}", clase.pedidos
    finally:
        s.shutdown()


def suceso(ident, hace, ip="192.0.2.9", n=1, riesgo="low", bloqueado=True, dir="entra", pais="NL", puerto=22):
    """Un flujo ya traducido, ocurrido hace tantos segundos."""
    afuera, casa = {"nombre": ip, "ip": ip, "puerto": 40000, "pais": pais, "red": ""}, {"nombre": "Servidor", "ip": "10.20.30.2", "puerto": puerto, "pais": "", "red": ""}
    return {"id": ident, "t": int(AHORA - hace), "bloqueado": bloqueado, "riesgo": riesgo, "dir": dir, "proto": "TCP", "serv": "SSH", "app": "", "de": casa if dir == "sale" else afuera, "a": afuera if dir == "sale" else casa,
            "entrada": "", "salida": "", "politica": "Region Blocking", "tipo": "PROTECTION", "firma": "", "bytes": 0, "paquetes": 0, "n": n}


class Base(unittest.TestCase):
    def setUp(self):
        u.borrar_historial()
        u.CONFIG.unlink(missing_ok=True)
        self.mandados = []
        self.original, u.notificar = u.notificar, lambda *a: self.mandados.append(a) or True
        self.addCleanup(setattr, u, "notificar", self.original)

    def historial(self, *sucesos, **cfg):
        c = u.configuracion(cfg)
        db = u.abrir_historial(c)
        self.addCleanup(db.close)
        u.meta(db, "desde", AHORA - 7200)
        u.anotar(db, sucesos)
        return c, db

    def avisos(self, c, db, ahora=AHORA):
        return u.avisar(db, c, u.persistentes(db, c, ahora), ahora, lambda *a: self.mandados.append(a) or True)


class Conexion(Base):
    def test_lectura_completa(self):
        with consola() as (host, pedidos):
            u.configurar({"host": f"https://{host}/"})
            r = u.leer("DAY", 0, False)
        self.assertIsNone(r["falla"])
        self.assertEqual((r["parcial"], r["info"]["version"], r["casa"]), ({}, "11.1.65", "CL"))
        for k in ("atacantes", "paises", "flujos", "wan", "actividad", "apps", "destinos", "clientes", "politicas", "bloqueos"):
            self.assertTrue(r[k], k)
        self.assertEqual({p[2] for p in pedidos}, {CLAVE})
        self.assertNotIn(CLAVE, json.dumps(r))
        self.assertNotIn("huella", r["config"])

    def test_en_vivo_trae_todos_los_bloqueados(self):
        with consola() as (host, _):
            u.configurar({"host": host})
            r = u.leer("HOUR", 0, False)
        vivos = [f for f in r["flujos"] if f["bloqueado"]]
        self.assertEqual({f["id"] for f in vivos}, {f["id"] for f in r["bloqueos"]})
        self.assertGreater(len(r["flujos"]), len(vivos))
        self.assertEqual([f["t"] for f in r["flujos"]], sorted((f["t"] for f in r["flujos"]), reverse=True))

    def test_grafico_de_internet_del_sitio_elegido(self):
        with consola() as (host, _):                       # la consola falsa tiene dos sitios; el otro da valores imposibles
            u.configurar({"host": host})
            r = u.leer("DAY", 0, False)
        self.assertGreater(len(r["wan"]), 280)
        self.assertLess(max(p[1] for p in r["wan"]), 1000)

    def test_las_listas_suman_lo_mismo_que_el_total(self):
        with consola() as (host, _):
            u.configurar({"host": host})
            r = u.leer("DAY", 0, False)
        self.assertEqual(sum(p["n"] for p in r["paises"].values()), r["registros"])
        self.assertEqual(sum(a + b for _, a, b in r["linea"]), r["registros"])
        self.assertTrue(any(a["intentos"] > a["n"] for a in r["atacantes"]))

    def test_solo_lecturas(self):
        with consola() as (host, pedidos):
            u.configurar({"host": host})
            u.leer("WEEK", 0, False)
        for metodo, camino, _, _ in pedidos:
            self.assertTrue(metodo == "GET" or camino.endswith(("/traffic-flows", ".site")), (metodo, camino))

    def test_dos_widgets_una_consulta(self):
        with consola() as (host, pedidos):
            u.configurar({"host": host})
            u.leer("DAY", 0, False)
            n = len(pedidos)
            u.leer("DAY", 0, False)
            self.assertEqual(len(pedidos), n)

    def test_clave_rechazada(self):
        with consola() as (host, _):
            u.configurar({"host": host})
            os.environ["UNIFI_SOC_API_KEY"] = "otra-clave-cualquiera"
            self.addCleanup(os.environ.__setitem__, "UNIFI_SOC_API_KEY", CLAVE)
            self.assertEqual(u.leer("DAY", 0, False)["falla"]["clase"], "rechazo")

    def test_certificado_cambiado_no_recibe_la_clave(self):
        with consola() as (host, _):
            u.configurar({"host": host})
            self.assertTrue(u.probar()["bien"])
            self.assertEqual(len(u.configuracion()["huella"]), 64)
        with consola(nombre="dos") as (host, pedidos):
            u.guardar_json(u.CONFIG, {**u.configuracion(), "host": host})
            self.assertEqual(u.probar()["clase"], "certificado")
            self.assertEqual(pedidos, [])
            self.assertTrue(u.confiar()["bien"])
            self.assertTrue(u.probar()["bien"])

    def test_no_sigue_desvios(self):
        with consola("desvio") as (host, _):
            u.configurar({"host": host})
            self.assertEqual(u.probar()["clase"], "servidor")

    def test_sin_conexion(self):
        u.configurar({"host": "127.0.0.1:9"})
        r = u.leer("DAY", 0, False)
        self.assertEqual(r["falla"]["clase"], "red")
        self.assertEqual(r["leido"], 0)

    def test_una_seccion_que_falla_no_arrastra_al_resto(self):
        with consola("sin-resumen") as (host, _):
            u.configurar({"host": host})
            r = u.leer("DAY", 0, False)
        self.assertIsNone(r["falla"])
        self.assertIn("stats", r["parcial"])
        self.assertIsNone(r["resumen"]["total"])
        self.assertGreater(r["resumen"]["bloqueados"], 0)

    def test_formato_desconocido(self):
        with consola("formato") as (host, _):
            u.configurar({"host": host})
            self.assertEqual(u.leer("DAY", 0, False)["falla"]["clase"], "servidor")

    def test_version_que_ignora_la_paginacion(self):
        with consola("sin-paginas") as (host, pedidos):
            u.configurar({"host": host})
            self.assertIsNone(u.leer("DAY", 0, False)["falla"])
            self.assertLess(len(pedidos), 30)

    def test_relleno_hacia_atras(self):
        with consola() as (host, _):
            u.configurar({"host": host, "dias": 3})
            for _ in range(4):
                r = u.leer("DAY", 0, True)
        self.assertAlmostEqual(r["cobertura"], time.time() - 3 * 86400, delta=60)


class Configuracion(Base):
    def test_direcciones(self):
        for texto, espera in {"https://10.20.30.1/unifi-api/network": "10.20.30.1", " unifi.local:8443 ": "unifi.local:8443", "[fd00::1]": "[fd00::1]", "a b": "", "x;rm -rf": "", None: ""}.items():
            self.assertEqual(u.limpiar_host(texto), espera)

    def test_valores_raros_vuelven_a_lo_de_fabrica(self):
        c = u.configuracion({"intervalo": "x", "pais": "Argentina", "sitio": "../x", "persistente": {"intentos": -5, "minutos": 999, "ventana": 30}, "ignorar": ["192.0.2.4", "'; DROP"], "avisos": 3})
        self.assertEqual((c["intervalo"], c["pais"], c["sitio"], c["ignorar"]), (30, "", "default", ["192.0.2.4"]))
        self.assertEqual((c["persistente"]["intentos"], c["persistente"]["minutos"]), (3, 30))

    def test_direccion_mal_escrita_no_borra_la_anterior(self):
        u.configurar({"host": "10.20.30.1", "pais": "CL"})
        with self.assertRaises(u.Falla):
            u.configurar({"host": "a b", "pais": "ES"})
        self.assertEqual((u.configuracion()["host"], u.configuracion()["pais"]), ("10.20.30.1", "CL"))
        self.assertEqual(u.configurar({"host": ""})["host"], "")       # vaciarla a propósito sí se puede

    def test_dos_guardados_a_la_vez(self):
        lector = str(Path(u.__file__))
        for vuelta in range(4):
            cambios = [{"host": f"10.20.30.{vuelta}"}, {"dias": 40 + vuelta}, {"pais": "ES"}, {"ignorar": [f"192.0.2.{vuelta}"]}]
            hijos = [subprocess.Popen([sys.executable, "-B", lector, "configurar", json.dumps(c)], stdout=subprocess.DEVNULL) for c in cambios]
            self.assertEqual([h.wait(20) for h in hijos], [0] * 4)
            c = u.configuracion()
            self.assertEqual((c["host"], c["dias"], c["pais"], c["ignorar"]), (f"10.20.30.{vuelta}", 40 + vuelta, "ES", [f"192.0.2.{vuelta}"]))

    def test_huella_de_otra_consola_no_se_guarda(self):
        with consola() as (host, _):
            vieja = u.configuracion({"host": host})
            u.configurar({"host": "10.20.30.9", "huella": ""})       # se cambia de consola mientras el lector conectaba
            u.Consola(vieja, CLAVE)._conectar(5).close()
            self.assertEqual((u.configuracion()["host"], u.configuracion()["huella"]), ("10.20.30.9", ""))

    def test_permisos(self):
        u.configurar({"host": "10.20.30.1"})
        u.guardar_texto(u.CLAVE_ARCHIVO, "x")
        self.assertEqual({p.stat().st_mode & 0o777 for p in (u.CONFIG, u.CLAVE_ARCHIVO)}, {0o600})
        u.CLAVE_ARCHIVO.unlink()


class Alertas(Base):
    def test_bajo_no_avisa(self):
        self.assertEqual(self.avisos(*self.historial(*[suceso(f"x{i}", i * 60, f"192.0.2.{i}") for i in range(5)])), [])

    def test_sospechoso_y_preocupante(self):
        c, db = self.historial(suceso("a", 60, "192.0.2.1", riesgo="medium"), suceso("b", 60, "198.51.100.1", riesgo="high", bloqueado=False))
        self.assertEqual([a[1] for a in self.avisos(c, db)], ["preocupante", "sospechoso"])
        self.assertIn("lo permitió", self.mandados[0][1])
        self.assertEqual([m[2] for m in self.mandados], [True, False])
        self.assertEqual(self.avisos(c, db), [])                 # no se repite
        self.assertEqual(u.nivel_actual(db, [], AHORA), "preocupante")

    def test_se_puede_apagar_cada_nivel(self):
        c, db = self.historial(suceso("a", 60, riesgo="medium"), suceso("b", 60, "192.0.2.2", riesgo="high"), avisos={"sospechoso": False})
        self.assertEqual([a[1] for a in self.avisos(c, db)], ["preocupante"])

    def test_ataque_prolongado(self):
        c, db = self.historial(*[suceso(f"p{i}", i * 120) for i in range(12)])
        self.assertEqual([a[1] for a in self.avisos(c, db)], ["ataque"])
        self.assertIn("Países Bajos", self.mandados[0][0])

    def test_rafaga_corta_no_es_prolongado(self):
        c, db = self.historial(*[suceso(f"p{i}", i * 5) for i in range(40)])
        self.assertEqual(self.avisos(c, db), [])

    def test_ataque_que_ya_termino(self):
        c, db = self.historial(*[suceso(f"p{i}", 1800 + i * 120) for i in range(12)])
        self.assertEqual(self.avisos(c, db), [])

    def test_red_que_se_turna(self):
        c, db = self.historial(*[suceso(f"p{i}", i * 90, f"192.0.2.{i % 6 + 1}") for i in range(24)])
        ataques = u.persistentes(db, c, AHORA)
        self.assertEqual([(a["ip"], a["equipos"]) for a in ataques], [("192.0.2.0/24", 6)])
        self.assertEqual(u.persistentes(db, u.configuracion({"persistente": {"red": False}}), AHORA), [])

    def test_dice_contra_que_puertos(self):
        def caso(puertos):
            fs = [suceso(f"p{i}", i * 60, puerto=p) for i, p in enumerate(puertos)]
            for f in fs:
                f["serv"] = ""
            c, db = self.historial(*fs)
            r = u.persistentes(db, c, AHORA)[0]["servicios"], sorted(u.analizar(db, "HOUR", AHORA)["atacantes"][0]["servicios"])
            db.close()                                     # el caso siguiente empieza con el historial vacío
            u.borrar_historial()
            return r
        self.assertEqual(caso([8728, 5555] * 10), (["TCP 5555", "TCP 8728"], ["TCP 5555", "TCP 8728"]))
        self.assertEqual(caso(range(1000, 1020))[0], ["20 puertos distintos"])

    def test_ignorar_ip(self):
        c, db = self.historial(*[suceso(f"p{i}", i * 120, riesgo="high") for i in range(12)], ignorar=["192.0.2.9"])
        self.assertEqual(self.avisos(c, db), [])

    def test_silencio_y_reaviso_si_crece(self):
        c, db = self.historial(*[suceso(f"p{i}", i * 120) for i in range(12)])
        self.assertEqual(len(self.avisos(c, db)), 1)
        u.anotar(db, [suceso("mas", 10, n=5)])
        self.assertEqual(self.avisos(c, db), [])
        u.anotar(db, [suceso("mucho", 5, n=60)])
        self.assertEqual(len(self.avisos(c, db)), 1)

    def test_rafaga_de_alertas_se_agrupa(self):
        c, db = self.historial(*[suceso(f"r{i}", 60, f"192.0.2.{i}", riesgo="medium") for i in range(1, 20)])
        self.assertEqual(len(self.avisos(c, db)), 19)
        self.assertEqual(len(self.mandados), 4)

    def test_si_no_se_pudo_mandar_se_reintenta(self):
        c, db = self.historial(suceso("a", 60, riesgo="high"))
        self.assertEqual(u.avisar(db, c, [], AHORA, lambda *a: False), [])
        self.assertEqual(len(self.avisos(c, db)), 1)

    def test_el_texto_de_la_red_no_se_interpreta(self):
        vistos = []
        antes, u.subprocess.run = u.subprocess.run, lambda o, **k: vistos.append(o) or type("R", (), {"returncode": 0})()
        try:
            self.original("t", '<a href="x">clic</a>')
        finally:
            u.subprocess.run = antes
        self.assertNotIn("<a", vistos[0][-1])

    def test_registro_que_crece_no_se_duplica(self):
        _, db = self.historial(suceso("a", 60, n=1))
        u.anotar(db, [suceso("a", 60, n=7)])
        a = u.analizar(db, "HOUR", AHORA)
        self.assertEqual((a["registros"], a["atacantes"][0]["n"], a["atacantes"][0]["intentos"]), (1, 1, 7))


if __name__ == "__main__":
    unittest.main(warnings="ignore")
