#!/usr/bin/env bash
# Quita los dos widgets. Con --todo borra también la API Key, la configuración y el historial local.
set -euo pipefail
todo=no
case "${1:-}" in
    "") ;;
    --todo) todo=si ;;
    *) echo "Uso: bash desinstalar.sh [--todo]"; exit 2 ;;
esac
cd "$(dirname "$(readlink -f "$0")")"
gdbus call --session --dest org.kde.plasmashell --object-path /PlasmaShell --method org.kde.PlasmaShell.evaluateScript "
    panels().concat(desktops()).forEach(function (c) { c.widgets().forEach(function (w) { if (w.type === 'io.github.loboviejo79.unifi.soc' || w.type === 'io.github.loboviejo79.unifi.soc.barra') w.remove(); }); });" >/dev/null 2>&1 || true
for id in io.github.loboviejo79.unifi.soc io.github.loboviejo79.unifi.soc.barra; do
    if kpackagetool6 -t Plasma/Applet -r "$id" >/dev/null 2>&1; then echo "Desinstalado: $id"; else echo "No estaba instalado: $id"; fi
done
if [ "$todo" = si ]; then
    python3 -B comun/code/unifi_soc.py olvidar-clave >/dev/null
    rm -rf "${XDG_CONFIG_HOME:-$HOME/.config}/unifi-soc" "${XDG_STATE_HOME:-$HOME/.local/state}/unifi-soc" "${XDG_RUNTIME_DIR:-/nonexistent}/unifi-soc"
    echo "Se borraron la API Key, la configuración y el historial de este equipo."
    echo "La API Key sigue válida en la consola: revocala en Network, Integrations."
else
    echo "Quedaron la API Key, la configuración y el historial. Para borrarlos: bash desinstalar.sh --todo"
fi
