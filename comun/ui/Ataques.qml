import QtQuick
import "Formato.js" as F
import "Paises.js" as P

// Vista principal: el mapa, quién ataca y cuándo. En angosto se apila; en ancho la lista va al costado.
Item {
    id: v
    property var d: ({})
    property double ahora
    property string modo: "ataques"
    property string lista: "ips"
    property string elegido
    property bool animar: true
    signal copiar(string ip)
    signal ignorar(string ip)
    readonly property bool ancho: width > Tema.u * 38
    readonly property bool minimo: !ancho && height < Tema.u * 13      // no entra la lista: sólo el mapa
    readonly property bool conLinea: height > Tema.u * (ancho ? 17 : 24)
    readonly property real alLado: ancho ? Math.round(Math.max(Tema.u * 14, Math.min(Tema.u * 20, width * 0.3))) : 0
    readonly property real altoLinea: conLinea ? Math.round(Tema.u * 5.6) : 0
    readonly property var insisten: { const s = {}; for (const a of d.ataques || []) s[a.ip] = true; return s }
    readonly property var porPais: Object.keys(d.paises || {}).map(c => ({ nombre: P.nombre(c), pais: c, n: d.paises[c].n, ips: d.paises[c].ips })).sort((a, b) => b.n - a.n)
    readonly property var visibles: (d.atacantes || []).filter(a => !elegido || a.pais === elegido)

    Mapa {
        id: mapa
        width: v.ancho ? v.width - v.alLado - Tema.aire : v.width
        height: v.ancho ? v.height - (v.conLinea ? v.altoLinea + Tema.aire : 0) : v.minimo ? v.height : Math.round(Math.min(v.width * 0.62, v.height * (v.conLinea ? 0.42 : 0.5)))
        paises: v.d.paises || {}; trafico: v.d.trafico || {}; ataques: v.d.ataques || []; casa: v.d.casa || ""
        modo: v.modo; elegido: v.elegido; ahora: v.ahora; animar: v.animar
        onElegir: p => { v.elegido = p; if (p) v.lista = "ips" }
        onCambiarModo: m => v.modo = m
    }
    Caja {
        visible: v.conLinea
        y: mapa.height + Tema.aire; width: mapa.width; height: v.altoLinea
        titulo: "Bloqueos"
        nota: (v.d.cobertura || 0) > (((v.d.linea || [])[0] || [0])[0] + 120) ? "Completando el historial desde " + F.momento(v.d.cobertura) : "en " + F.periodo(v.d.periodo)
        Linea { anchors.fill: parent; tramos: v.d.linea || [] }
    }
    Rectangle {
        visible: !v.minimo
        x: v.ancho ? mapa.width + Tema.aire : 0
        y: v.ancho ? 0 : mapa.height + Tema.aire + (v.conLinea ? v.altoLinea + Tema.aire : 0)
        width: v.width - x; height: Math.max(0, v.height - y)
        color: Tema.plano; radius: Tema.radio; border { width: 1; color: Tema.borde }
        Segmentos { id: que; x: 6; y: 6; width: parent.width - 12; repartido: true; opciones: [["ips", "IP"], ["paises", "Países"], ["puertos", "Puertos"]]; valor: v.lista; onElegido: x => v.lista = x }
        Boton {
            id: chip
            visible: !!v.elegido && v.lista === "ips"
            anchors { left: que.left; right: que.right; top: que.bottom; topMargin: 6 }
            height: visible ? implicitHeight : 0
            icono: "edit-clear"; texto: "Sólo " + P.nombre(v.elegido); activo: true; ayuda: "Volver a ver todos los países"
            onPulsado: v.elegido = ""
        }
        Item {
            anchors { fill: parent; margins: 8; topMargin: (chip.visible ? chip.y + chip.height : que.y + que.height) + 8 }
            Atacantes {
                anchors.fill: parent; visible: v.lista === "ips"
                filas: v.visibles; insisten: v.insisten; ahora: v.ahora; ignoradas: (v.d.config || {}).ignorar || []
                onCopiar: ip => v.copiar(ip)
                onIgnorar: ip => v.ignorar(ip)
                Texto { visible: !v.visibles.length; width: parent.width; wrapMode: Text.Wrap; color: Tema.suave; text: v.elegido ? P.nombre(v.elegido) + " no atacó en este periodo." : "Ninguna dirección bloqueada en este periodo." }
            }
            Barras {
                anchors.fill: parent; visible: v.lista === "paises"; tono: Tema.critico; filas: v.porPais; vacio: "Ningún país atacó en este periodo."
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: e => { const i = parent.indexAt(e.x, e.y + parent.contentY); if (i >= 0) { v.elegido = v.porPais[i].pais; v.lista = "ips"; mapa.volar(v.elegido) } } onWheel: e => e.accepted = false }
            }
            Barras { anchors.fill: parent; visible: v.lista === "puertos"; tono: Tema.critico; filas: (v.d.puertos || []).map(p => ({ nombre: "Puerto " + p.puerto + (p.serv && p.serv !== "TCP" && p.serv !== "UDP" ? ", " + p.serv : ""), n: p.n })) }
        }
    }
}
