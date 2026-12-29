#!/usr/bin/env bash
# Arma los dos paquetes .plasmoid en paquetes/. Los dos llevan el mismo código; cambia su metadata.json.
set -euo pipefail
cd "$(dirname "$(readlink -f "$0")")"
salida="${1:-paquetes}"
mkdir -p "$salida"
salida="$(readlink -f "$salida")"
armado="$(mktemp -d)"
trap 'rm -rf "$armado"' EXIT
for w in escritorio barra; do
    mkdir -p "$armado/$w/contents"
    cp -p "$w/metadata.json" "$armado/$w/"
    cp -rp comun/ui comun/code comun/config "$armado/$w/contents/"
    find "$armado/$w" -name __pycache__ -prune -exec rm -rf {} +
    id="$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["KPlugin"]["Id"])' "$w/metadata.json")"
    # Con python3 en vez de zip: no hace falta instalar nada, y cada archivo conserva su fecha.
    # La fecha importa: Plasma guarda el QML ya procesado y sólo lo renueva si la fecha del archivo cambió.
    python3 - "$armado/$w" "$salida/$id.plasmoid" <<'PY'
import sys, time, zipfile
from pathlib import Path
base, destino = Path(sys.argv[1]), sys.argv[2]
with zipfile.ZipFile(destino, "w", zipfile.ZIP_DEFLATED) as z:
    for f in sorted(p for p in base.rglob("*") if p.is_file()):
        i = zipfile.ZipInfo(str(f.relative_to(base)), time.localtime(f.stat().st_mtime)[:6])
        i.compress_type, i.external_attr = zipfile.ZIP_DEFLATED, 0o644 << 16
        z.writestr(i, f.read_bytes())
PY
    echo "Listo: $salida/$id.plasmoid"
done
