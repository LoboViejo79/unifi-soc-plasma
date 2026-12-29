"""Una consola UniFi inventada: responde con la misma forma que la real, para probar el widget sin API Key.

Nada sale de una red real: las direcciones públicas son de los bloques reservados para documentación (RFC 5737), los
dominios son los de ejemplo (RFC 2606), y los equipos, la red 10.20.30.0/24 y el país son inventados.
"""
import random
import re
import time
from urllib.parse import parse_qs, urlparse

ATACANTES = [("NL", "192.0.2.", 9), ("CN", "198.51.100.", 9), ("RU", "203.0.113.", 7), ("US", "192.0.2.1", 6), ("BR", "198.51.100.1", 5), ("DE", "203.0.113.1", 5), ("GB", "192.0.2.2", 4),
             ("IN", "198.51.100.2", 4), ("VN", "203.0.113.2", 3), ("KR", "192.0.2.17", 2), ("BD", "198.51.100.17", 2), ("SG", "203.0.113.17", 3), ("HK", "192.0.2.18", 2), ("IR", "198.51.100.18", 2),
             ("AE", "203.0.113.18", 1), ("CH", "192.0.2.19", 1), ("ZA", "198.51.100.19", 1), ("ID", "203.0.113.19", 2), ("TR", "192.0.2.20", 1), ("UA", "198.51.100.20", 1)]
SERVICIOS = [("SSH", 22, 9), ("TELNET", 23, 8), ("HTTPS", 443, 6), ("HTTP", 80, 5), ("RDP", 3389, 5), ("SMB", 445, 4), ("OTHER", 8728, 3), ("SIP", 5060, 2), ("IMAP", 143, 1), ("RSYNC", 873, 1), ("OTHER", 2375, 2)]
CLIENTES = [("Notebook-Demo", "10.20.30.11"), ("TV-Demo", "10.20.30.21"), ("PC-Demo", "10.20.30.14"), ("Celular-Demo", "10.20.30.32"), ("NAS-Demo", "10.20.30.5"), ("Consola-Demo", "10.20.30.40")]
SITIOS = [("www.example.com", "US", 84, 13), ("video.example.net", "US", 21, 4), ("cdn.example.org", "BR", 21, 4), ("mail.example.com", "NL", 5, 0), ("music.example.net", "DE", 33, 4), ("files.example.org", "CH", 9, 3)]
APPS = {(13 << 16) | 84: "SSL/TLS", (4 << 16) | 21: "Video en línea", 5: "Mensajería", (4 << 16) | 33: "Música", (3 << 16) | 9: "Archivos en la nube", (8 << 16) | 2: "Juegos"}


def _elegir(r, lista):
    return r.choices(lista, [x[-1] for x in lista])[0]


def _ataque(ident, t, r, pais=None, ip=None, serv=None, riesgo="low"):
    p, prefijo, _ = _elegir(r, ATACANTES)
    p, ip = pais or p, ip or prefijo + str(r.randint(1, 9) if len(prefijo.split(".")[-1]) else r.randint(30, 160))
    s, puerto, _ = serv or _elegir(r, SERVICIOS)
    f = {"id": ident, "time": int(t * 1000), "action": "blocked", "risk": riesgo, "direction": "incoming", "protocol": "TCP", "count": r.choice([1, 1, 1, 2, 3]), "service": s, "next_ai": [],
         "in": {"network_id": "w", "network_name": "WAN-Demo"}, "source": {"id": ip, "ip": ip, "port": r.randint(1024, 65000), "region": p, "zone_name": "External"},
         "destination": {"id": "gw", "ip": "192.0.2.254", "port": puerto, "region": "CL", "device_name": "Gateway", "domains": [], "zone_name": "Gateway"},
         "policies": [{"name": "Region Blocking", "type": "PROTECTION", "internal_type": "REGION_BLOCKING"}]}
    if riesgo != "low":
        f["policies"] = [{"name": "Intrusion Prevention", "type": "INTRUSION_PREVENTION", "internal_type": "SIGNATURE"}]
        f["ips"] = {"signature": "ET EXPLOIT Possible Router Command Injection" if riesgo == "high" else "ET SCAN Potential SSH Scan", "category_name": "Exploit" if riesgo == "high" else "Scan"}
    return f


def _normal(ident, t, r):
    (nombre, ip), (dominio, pais, app, cat) = r.choice(CLIENTES), r.choice(SITIOS)
    dns = r.random() < .35
    b = int(r.lognormvariate(10, 1.6))
    return {"id": ident, "time": int(t * 1000), "action": "allowed", "risk": "low", "direction": "outgoing", "protocol": "UDP" if dns else "TCP", "count": 1, "service": "DNS" if dns else "HTTPS", "next_ai": [], "policies": [],
            "application": {"app": app, "cat": cat}, "traffic_data": {"bytes_total": 180 if dns else b, "packets_total": 2 if dns else b // 900 + 4}, "in": {"network_name": "Red-Demo"}, "out": {"network_name": "WAN-Demo"},
            "source": {"ip": ip, "client_name": nombre, "network_name": "Red-Demo", "port": r.randint(30000, 60000)}, "destination": {"ip": "192.0.2.80", "domains": [dominio], "region": pais, "port": 53 if dns else 443}}


class Demostracion:
    def _flujos(self, desde, hasta, solo_malos):
        salida, ahora = [], time.time()
        for m in range(int(desde // 60), int(hasta // 60) + 1):
            r = random.Random(m)
            for i in range(_elegir(r, [(0, 2), (1, 4), (2, 3), (4, 1)])[0]):
                salida.append(_ataque(f"a{m}-{i}", m * 60 + r.random() * 59, r))
            if m % 311 == 7:
                salida.append(_ataque(f"m{m}", m * 60 + 20, r, riesgo="medium", serv=("SSH", 22, 1)))
            if m % 1303 == 11:
                salida.append(_ataque(f"h{m}", m * 60 + 40, r, riesgo="high", serv=("HTTP", 80, 1)))
            if m % 2 == 0 and ahora - m * 60 < 45 * 60:      # uno que insiste
                salida.append(_ataque(f"p{m}", m * 60 + 5, r, "NL", "192.0.2.77", r.choice([("SSH", 22, 1), ("TELNET", 23, 1)])))
            if not solo_malos:
                salida += [_normal(f"n{m}-{i}", m * 60 + r.random() * 59, r) for i in range(5)]
        return [f for f in salida if desde <= f["time"] / 1000 <= min(hasta, ahora)]

    def pedir(self, metodo, camino, cuerpo=None, espera=0):
        u = urlparse(camino)
        q = {k: v[0] for k, v in parse_qs(u.query).items()}
        p, ahora = u.path, time.time()
        if p.endswith("/traffic-flows"):
            fs = self._flujos(cuerpo["timestampFrom"] / 1000, cuerpo["timestampTo"] / 1000, bool(cuerpo.get("risk")) or cuerpo.get("action") == ["blocked"])
            if not cuerpo.get("action") and not cuerpo.get("risk"):      # como la real: sin filtro resume los bloqueados
                fs = [f for f in fs if f["action"] == "allowed" or int(f["time"]) % 12 == 0]
            fs = [f for f in fs if f["action"] in (cuerpo.get("action") or [f["action"]]) and f["risk"] in (cuerpo.get("risk") or [f["risk"]])]
            fs.sort(key=lambda f: -f["time"])
            n, tam = cuerpo.get("pageNumber", 0), cuerpo.get("pageSize", 50)
            return {"data": fs[n * tam:(n + 1) * tam], "has_next": (n + 1) * tam < len(fs), "or_more": False, "page_number": n, "total_element_count": len(fs), "total_page_count": len(fs) // tam + 1}
        if p.endswith("/traffic-flow-latest-statistics"):
            horas = {"HOUR": 1, "DAY": 24, "WEEK": 168, "MONTH": 720}[q["period"]]
            malos = self._flujos(ahora - horas * 3600, ahora, True)
            cuenta = lambda r: sum(f["risk"] == r for f in malos)
            return {"allowed_count_by_risk": {"low": 3900 * horas, "medium": 0, "high": 0}, "blocked_count_by_risk": {r: cuenta(r) for r in ("low", "medium", "high")},
                    "all_count_by_region": {"US": 1100 * horas, "CL": 640 * horas, "BR": 126 * horas, "CH": 44 * horas, "NL": 17 * horas, "DE": 15 * horas, "GB": 9 * horas, "FR": 7 * horas, "JP": 3 * horas, "PE": 6 * horas, "ES": 5 * horas},
                    "blocked_count_by_region": {"CL": len(malos)}, "top_blocked_count_by_client": [], "top_blocked_count_by_policy": [{"count": cuenta("low"), "policy_name": "Region Blocking", "policy_type": "PROTECTION"}, {"count": cuenta("medium") + cuenta("high"), "policy_name": "Intrusion Prevention", "policy_type": "INTRUSION_PREVENTION"}],
                    "top_all_count_by_client": [{"client_name": n, "client_mac": "", "count": int(690 * horas / (i + 1.4))} for i, (n, _) in enumerate(CLIENTES)],
                    "top_all_count_by_destination": [{"destination": d, "count": int(520 * horas / (i + 1.3)), "mostFrequentRegion": c} for i, (d, c, _, _) in enumerate(SITIOS)],
                    "top_all_traffic_by_application": [{"application_id": k & 0xFFFF, "category_id": k >> 16, "bytes": int(2.1e9 * horas / (i + 1))} for i, k in enumerate(APPS)]}
        if p.endswith("/traffic"):
            horas = (int(q["end"]) - int(q["start"])) / 3.6e6
            return {"client_usage_by_app": [{"client": {"name": n}, "usage_by_app": [{"application": k & 0xFFFF, "category": k >> 16, "bytes_received": int(9e8 * horas / (i + 1) / (j + 1)), "bytes_transmitted": int(6e7 * horas / (i + 1) / (j + 1))} for i, k in enumerate(APPS) if (i + j) % 3]} for j, (n, _) in enumerate(CLIENTES)]}
        if p.endswith("/stats/series"):
            paso = {"OF_5_MINUTES": 300, "OF_1_HOUR": 3600, "OF_8_HOURS": 28800}[q["bucket"]]
            puntos = []
            for t in range(int(q["start"]) // 1000 // paso * paso, int(q["end"]) // 1000, paso):
                r = random.Random(t)
                mbps = r.lognormvariate(1.9, .8) + (260 * r.random() if r.random() < .04 else 0)
                puntos.append({"timestamp": t * 1000, "duration": paso * 1000, "rxBytes": mbps * 125000 * paso, "txBytes": mbps * 9000 * paso * (1 + r.random())})
            todas = [{"siteId": "interno-demo", "series": puntos}, {"siteId": "interno-otro", "series": [{**x, "rxBytes": 9e15} for x in puntos]}]
            pedido = re.search(r"siteId\.eq\('([^']*)'\)", q.get("filter", ""))
            return [s for s in todas if not pedido or s["siteId"] == pedido[1]]
        if p.endswith("/api/self/sites"):
            return {"data": [{"_id": "interno-otro", "name": "otro", "external_id": "x"}, {"_id": "interno-demo", "name": "default", "external_id": "demo"}]}
        if p.endswith("/stat/health"):
            r = random.Random(int(ahora // 10))
            return {"data": [{"subsystem": "www", "rx_bytes-r": r.lognormvariate(14.3, .5), "tx_bytes-r": r.lognormvariate(12.2, .5)}]}
        if p.endswith("/v1/info"):
            return {"applicationVersion": "11.1.65"}
        if re.search(r"/v1/sites$", p):
            return {"data": [{"id": "00000000-0000-4000-8000-000000000001", "internalReference": "default", "name": "Demostración"}], "totalCount": 1}
        if p.endswith("/dpi/applications"):
            return {"data": [{"id": k, "name": n} for k, n in APPS.items()], "totalCount": len(APPS)}
        return {"data": []}
