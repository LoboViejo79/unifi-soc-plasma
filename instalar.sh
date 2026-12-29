#!/usr/bin/env bash
# Instala o actualiza los dos widgets SOC UniFi para tu usuario. No necesita permisos de administrador.
set -euo pipefail
cd "$(dirname "$(readlink -f "$0")")"

ayuda() {
    cat <<'T'
Uso: bash instalar.sh [opciones]

  --agregar          además de instalar, pone un widget en la barra y otro en el escritorio
  --en-cada-barra    como --agregar, pero pone el de la barra en todas las barras que tengan bandeja del sistema
  --solo-barra       instala sólo el widget de la barra
  --solo-escritorio  instala sólo el widget del escritorio
  --consola IP       guarda la dirección de tu consola UniFi, por ejemplo 10.20.30.1
  --demo             muestra datos inventados, para verlo antes de conectarlo
  --reiniciar        reinicia Plasma al terminar (hace falta al actualizar)
  --ayuda            muestra esta ayuda

Sin opciones instala los dos y te dice cómo seguir.
T
}

BARRA=io.github.loboviejo79.unifi.soc.barra
ESCRITORIO=io.github.loboviejo79.unifi.soc
ids=("$ESCRITORIO" "$BARRA"); agregar=no; consola=""; demo=no; reiniciar=no
while [ $# -gt 0 ]; do
    case "$1" in
        --agregar) [ "$agregar" = todas ] || agregar=una ;;
        --en-cada-barra) agregar=todas ;;
        --solo-barra) ids=("$BARRA") ;;
        --solo-escritorio) ids=("$ESCRITORIO") ;;
        --consola) consola="${2:-}"; [ -n "$consola" ] || { echo "Falta la dirección después de --consola." >&2; exit 2; }; shift ;;
        --demo) demo=si ;;
        --reiniciar) reiniciar=si ;;
        -h|--ayuda|--help) ayuda; exit 0 ;;
        *) echo "Opción desconocida: $1" >&2; ayuda >&2; exit 2 ;;
    esac
    shift
done

[ "$(id -u)" -ne 0 ] || { echo "Ejecutalo con tu usuario, sin sudo: los widgets se instalan en tu carpeta personal." >&2; exit 1; }

# --- requisitos ---
paquete() {   # programa -> paquete que lo trae en esta distribución
    local familia=" ${ID:-} ${ID_LIKE:-} "
    case "$familia" in
        *" fedora "*|*" rhel "*) case "$1" in kpackagetool6) echo kf6-kpackage ;; secret-tool) echo libsecret ;; notify-send) echo libnotify ;; *) echo "$1" ;; esac ;;
        *" arch "*) case "$1" in kpackagetool6) echo kpackage ;; secret-tool) echo libsecret ;; notify-send) echo libnotify ;; python3) echo python ;; *) echo "$1" ;; esac ;;
        *" debian "*|*" ubuntu "*) case "$1" in secret-tool) echo libsecret-tools ;; notify-send) echo libnotify-bin ;; *) echo "$1" ;; esac ;;
        *suse*) case "$1" in kpackagetool6) echo kf6-kpackage ;; secret-tool) echo secret-tool ;; notify-send) echo libnotify-tools ;; *) echo "$1" ;; esac ;;
        *) echo "$1" ;;
    esac
}
instalador() {
    case " ${ID:-} ${ID_LIKE:-} " in
        *" fedora "*|*" rhel "*) echo "sudo dnf install" ;;
        *" arch "*) echo "sudo pacman -S" ;;
        *" debian "*|*" ubuntu "*) echo "sudo apt install" ;;
        *suse*) echo "sudo zypper install" ;;
        *) echo "Instalá con el gestor de tu distribución los paquetes que traen:" ;;
    esac
}
# shellcheck disable=SC1091
[ -r /etc/os-release ] && . /etc/os-release
necesarios=(); convenientes=()
for p in python3 kpackagetool6; do command -v "$p" >/dev/null || necesarios+=("$(paquete "$p")"); done
for p in kdialog secret-tool notify-send; do command -v "$p" >/dev/null || convenientes+=("$(paquete "$p")"); done
if [ ${#necesarios[@]} -gt 0 ]; then
    echo "Faltan programas necesarios. Instalalos y volvé a ejecutar este script:" >&2
    echo "  $(instalador) ${necesarios[*]}" >&2
    exit 1
fi
python3 -c 'import sys; sys.exit(sys.version_info < (3, 9))' || { echo "Hace falta Python 3.9 o más nuevo." >&2; exit 1; }
if [ ${#convenientes[@]} -gt 0 ]; then
    echo "Conviene instalar esto. kdialog pide la API Key en una ventana, secret-tool la guarda cifrada y notify-send muestra las alertas:"
    echo "  $(instalador) ${convenientes[*]}"
fi
if command -v plasmashell >/dev/null; then
    version="$(plasmashell --version 2>/dev/null | grep -oE '[0-9]+' | head -1 || true)"
    [ -z "$version" ] || [ "$version" -ge 6 ] || { echo "Hace falta KDE Plasma 6; este equipo tiene Plasma $version." >&2; exit 1; }
fi

# --- instalación ---
armado="$(mktemp -d)"
trap 'rm -rf "$armado"' EXIT
bash construir.sh "$armado" >/dev/null
actualizo=no
for id in "${ids[@]}"; do
    if [ -d "${XDG_DATA_HOME:-$HOME/.local/share}/plasma/plasmoids/$id" ]; then
        kpackagetool6 -t Plasma/Applet -u "$armado/$id.plasmoid" >/dev/null; actualizo=si; echo "Actualizado: $id"
    else
        kpackagetool6 -t Plasma/Applet -i "$armado/$id.plasmoid" >/dev/null; echo "Instalado: $id"
    fi
done

# --- configuración pedida por opciones ---
lector="comun/code/unifi_soc.py"
if [ -n "$consola" ]; then
    python3 -B "$lector" configurar "$(python3 -c 'import json, sys; print(json.dumps({"host": sys.argv[1], "demo": False}))' "$consola")" |
        python3 -c 'import json, sys; r = json.load(sys.stdin); print("Consola:", r["host"]) if "host" in r else sys.exit(r["mensaje"])'
fi
[ "$demo" = no ] || { python3 -B "$lector" configurar '{"demo": true}' >/dev/null; echo "Modo de demostración activado. Se apaga en la configuración, sección Conexión."; }

# --- ponerlos en Plasma ---
plasma() { gdbus call --session --dest org.kde.plasmashell --object-path /PlasmaShell --method org.kde.PlasmaShell.evaluateScript "$1"; }
if [ "$agregar" != no ]; then
    disposicion="${XDG_CONFIG_HOME:-$HOME/.config}/plasma-org.kde.plasma.desktop-appletsrc"
    [ ! -f "$disposicion" ] || cp -p "$disposicion" "$disposicion.antes-de-unifi-soc"
    # Sin barras invertidas en este texto: gdbus las interpreta.
    plasma "
        var barra = '$BARRA', escritorio = '$ESCRITORIO', instalar = ' ${ids[*]} ', todas = '$agregar' === 'todas', avisos = [];
        function tiene(c, tipo) { return c.widgets().some(function (w) { return w.type === tipo; }); }
        if (instalar.indexOf(' ' + barra + ' ') >= 0) {
            var barras = panels().filter(function (p) { return tiene(p, 'org.kde.plasma.systemtray'); });
            if (!barras.length) barras = panels();
            if (!todas) barras = barras.some(function (p) { return tiene(p, barra); }) ? [] : barras.filter(function (p) { return p.screen === 0; }).concat(barras).slice(0, 1);
            barras.forEach(function (p) {
                if (tiene(p, barra)) return;
                var w = p.addWidget(barra), b = p.widgets().filter(function (x) { return x.type === 'org.kde.plasma.systemtray'; })[0];
                if (w && b) w.index = b.index;
                avisos.push('barra ' + p.id);
            });
        }
        if (instalar.indexOf(' ' + escritorio + ' ') >= 0) {
            var lugares = desktops().filter(function (d) { return d.screen >= 0; });
            if (!lugares.some(function (d) { return tiene(d, escritorio); })) {
                var d = lugares.filter(function (x) { return x.screen === 0; })[0] || lugares[0], g = screenGeometry(d.screen);
                var an = Math.round(Math.min(1080, g.width * 0.7)), al = Math.round(Math.min(680, g.height * 0.66));
                d.addWidget(escritorio, g.width - an - 40, 40, an, al);
                avisos.push('escritorio ' + d.id);
            }
        }
        print(avisos.join(', '));" > "$armado/respuesta" 2>&1 || { echo "No se pudieron agregar solos. Agregalos a mano: clic derecho en el escritorio, Agregar elementos gráficos, SOC UniFi." >&2; cat "$armado/respuesta" >&2; exit 1; }
    puestos="$(sed -E "s/^\('(.*)',\)$/\1/" "$armado/respuesta")"
    [ -n "$puestos" ] && echo "Agregado en: $puestos" || echo "Ya estaban agregados."
fi

if [ "$actualizo" = si ]; then
    if [ "$reiniciar" = si ]; then
        systemctl --user restart plasma-plasmashell.service && echo "Plasma reiniciado."
    else
        echo "Para que Plasma use la versión nueva: systemctl --user restart plasma-plasmashell.service"
    fi
fi
[ "$agregar" != no ] || [ "$actualizo" = si ] || echo "Para ponerlos: clic derecho en el escritorio o en la barra, Agregar elementos gráficos, y buscá «SOC UniFi»."
if [ "$demo" = no ] && ! python3 -B "$lector" estado | grep -q '"tieneClave":true'; then echo "Falta la API Key: abrí la configuración del widget, sección Conexión. El paso a paso está en README.md y en manual/index.html."; fi
