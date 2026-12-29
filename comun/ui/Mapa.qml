import QtQuick
import QtQuick.Shapes
import "Paises.js" as P
import "Geo.js" as Geo
import "Formato.js" as F

// Mapa mundial: rueda para acercar, arrastrar para mover, clic en un país para ver sus direcciones IP.
Rectangle {
    id: m
    property var paises: ({})          // ataques bloqueados: { NL: { n, ips, ultimo } }
    property var trafico: ({})         // todos los flujos: { US: 26621 }
    property var ataques: []           // orígenes que insisten ahora
    property string modo: "ataques"
    property string casa
    property string elegido
    property double ahora
    property bool animar: true
    signal elegir(string pais)
    signal cambiarModo(string modo)

    readonly property bool deAtaques: modo === "ataques"
    readonly property color tinta: deAtaques ? Tema.critico : Tema.bajada
    readonly property var valores: {
        const v = {}
        if (deAtaques) for (const c in paises) v[c] = paises[c].n
        else for (const c in trafico) v[c] = trafico[c]
        return v
    }
    readonly property var orden: Object.keys(valores).filter(c => P.paises[c] && valores[c] > 0).sort((a, b) => valores[b] - valores[a])
    readonly property real tope: orden.length ? valores[orden[0]] : 0
    readonly property var insisten: { const s = {}; for (const a of ataques) s[a.pais] = true; return s }

    readonly property real base: Math.min(width / P.ancho, height / P.alto)
    property real zoom: 1
    readonly property real k: base * zoom
    property real cx: P.ancho / 2      // punto del mapa que queda en el centro
    property real cy: P.alto / 2
    readonly property real ox: width / 2 - cx * k
    readonly property real oy: height / 2 - cy * k
    property string encima
    property double visto: 0

    color: Tema.mezcla(Tema.fondo, Tema.acento, 0.03)
    radius: Tema.radio
    border { width: activeFocus ? 2 : 1; color: activeFocus ? Tema.acento : Tema.borde }
    clip: true
    activeFocusOnTab: true
    Accessible.role: Accessible.Graphic
    Accessible.name: (deAtaques ? "Mapa de ataques bloqueados. " : "Mapa de tráfico. ") + orden.slice(0, 5).map(c => P.nombre(c) + " " + F.numero(valores[c])).join(", ")

    function limitar() {
        if (!(k > 0)) return           // todavía sin tamaño
        const mx = Math.max(0, P.ancho / 2 - width / 2 / k + 40 / k), my = Math.max(0, P.alto / 2 - height / 2 / k + 40 / k)
        cx = Math.max(P.ancho / 2 - mx, Math.min(P.ancho / 2 + mx, cx))
        cy = Math.max(P.alto / 2 - my, Math.min(P.alto / 2 + my, cy))
    }
    function acercar(f, x, y) {
        const z = Math.max(1, Math.min(14, zoom * f)), px = (x - ox) / k, py = (y - oy) / k
        zoom = z
        cx = px - (x - width / 2) / k
        cy = py - (y - height / 2) / k
        limitar()
    }
    function volar(c) {
        const p = Geo.centro(c)
        if (!p) return
        viaje.stop()
        aZoom.to = Math.max(zoom, 3.2); aX.to = p[0]; aY.to = p[1]
        viaje.start()
    }
    function entero() { viaje.stop(); aZoom.to = 1; aX.to = P.ancho / 2; aY.to = P.alto / 2; viaje.start() }
    ParallelAnimation {
        id: viaje
        NumberAnimation { id: aZoom; target: m; property: "zoom"; duration: 450; easing.type: Easing.InOutCubic }
        NumberAnimation { id: aX; target: m; property: "cx"; duration: 450; easing.type: Easing.InOutCubic }
        NumberAnimation { id: aY; target: m; property: "cy"; duration: 450; easing.type: Easing.InOutCubic }
        onFinished: m.limitar()
    }
    onWidthChanged: limitar()
    onHeightChanged: limitar()
    Keys.onPressed: e => {
        const paso = 60 / k
        if (e.key === Qt.Key_Plus) acercar(1.4, width / 2, height / 2)
        else if (e.key === Qt.Key_Minus) acercar(1 / 1.4, width / 2, height / 2)
        else if (e.key === Qt.Key_Left) { cx -= paso; limitar() }
        else if (e.key === Qt.Key_Right) { cx += paso; limitar() }
        else if (e.key === Qt.Key_Up) { cy -= paso; limitar() }
        else if (e.key === Qt.Key_Down) { cy += paso; limitar() }
        else if (e.key === Qt.Key_Escape && elegido) elegir("")
        else return
        e.accepted = true
    }

    // --- países ---
    Item {
        x: m.ox; y: m.oy
        width: P.ancho; height: P.alto
        transformOrigin: Item.TopLeft
        scale: m.k
        Shape {
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer
            ShapePath { fillColor: Tema.tierra; strokeColor: Tema.fondo; strokeWidth: 0.7 / m.k; PathSvg { path: P.otros } }
        }
        Repeater {
            model: Object.keys(P.paises).filter(c => P.paises[c][3])
            Shape {
                id: forma
                required property string modelData
                readonly property bool marcado: m.elegido === modelData || m.encima === modelData
                anchors.fill: parent
                z: marcado ? 1 : 0
                preferredRendererType: Shape.CurveRenderer
                ShapePath {
                    fillColor: Tema.rampa(m.tinta, Tema.intensidad(m.valores[forma.modelData] || 0, m.tope))
                    strokeColor: forma.marcado ? Tema.texto : Tema.fondo
                    strokeWidth: (forma.marcado ? 1.5 : 0.7) / m.k
                    joinStyle: ShapePath.RoundJoin
                    PathSvg { path: P.paises[forma.modelData][3] }
                }
            }
        }
    }

    // --- territorios que a esta escala son un punto ---
    Repeater {
        model: m.orden.filter(c => !P.paises[c][3])
        Rectangle {
            required property string modelData
            readonly property var p: Geo.centro(modelData)
            width: 9; height: 9; radius: 4.5
            x: m.ox + p[0] * m.k - 4.5; y: m.oy + p[1] * m.k - 4.5
            color: Tema.rampa(m.tinta, Tema.intensidad(m.valores[modelData], m.tope))
            border { width: m.elegido === modelData ? 2 : 1; color: m.elegido === modelData ? Tema.texto : Tema.fondo }
        }
    }

    // --- arcos desde cada país atacante hasta tu red ---
    readonly property var destino: Geo.centro(casa)
    readonly property var arcos: deAtaques && destino ? orden.filter(c => c !== casa).slice(0, 16) : []
    Repeater {
        model: m.arcos
        Item {
            id: arco
            required property string modelData
            anchors.fill: parent
            readonly property var p: Geo.centro(modelData)
            readonly property real x1: m.ox + p[0] * m.k
            readonly property real y1: m.oy + p[1] * m.k
            readonly property real x2: m.ox + m.destino[0] * m.k
            readonly property real y2: m.oy + m.destino[1] * m.k
            readonly property real largo: Math.hypot(x2 - x1, y2 - y1)
            readonly property real qx: (x1 + x2) / 2 + (y2 - y1) * 0.12
            readonly property real qy: (y1 + y2) / 2 - largo * 0.24
            readonly property bool foco: m.elegido === modelData || m.encima === modelData
            readonly property color tono: m.insisten[modelData] ? Tema.serio : Tema.critico
            opacity: foco ? 1 : m.elegido ? 0.18 : 0.62
            Shape {
                anchors.fill: parent
                preferredRendererType: Shape.CurveRenderer
                ShapePath {
                    fillColor: "transparent"
                    strokeColor: arco.tono
                    strokeWidth: 0.8 + 1.7 * Tema.intensidad(m.valores[arco.modelData] || 0, m.tope)
                    capStyle: ShapePath.RoundCap
                    startX: arco.x1; startY: arco.y1
                    PathQuad { x: arco.x2; y: arco.y2; controlX: arco.qx; controlY: arco.qy }
                }
            }
            // Un pulso recorre el arco cuando llegó un intento nuevo desde la última lectura; después queda quieto.
            Rectangle {
                id: pulso
                property real t: 0
                visible: viajeDelPulso.running
                width: 7; height: 7; radius: 3.5
                color: Tema.texto
                x: (1 - t) * (1 - t) * arco.x1 + 2 * (1 - t) * t * arco.qx + t * t * arco.x2 - 3.5
                y: (1 - t) * (1 - t) * arco.y1 + 2 * (1 - t) * t * arco.qy + t * t * arco.y2 - 3.5
                NumberAnimation { id: viajeDelPulso; target: pulso; property: "t"; from: 0; to: 1; duration: 1500; easing.type: Easing.InOutQuad; loops: 2 }
            }
            Connections {
                target: m
                function onPaisesChanged() {
                    const d = m.paises[arco.modelData]
                    if (m.animar && m.visible && d && d.ultimo > m.visto) viajeDelPulso.restart()
                }
            }
        }
    }
    onPaisesChanged: Qt.callLater(() => { let u = visto; for (const c in paises) u = Math.max(u, paises[c].ultimo); visto = u })

    // --- tu red ---
    Item {
        visible: !!m.destino
        x: m.destino ? m.ox + m.destino[0] * m.k : 0
        y: m.destino ? m.oy + m.destino[1] * m.k : 0
        Rectangle { anchors.centerIn: parent; width: 18; height: 18; radius: 9; color: Qt.alpha(Tema.acento, 0.25); border { width: 1.5; color: Tema.acento } }
        Rectangle { anchors.centerIn: parent; width: 6; height: 6; radius: 3; color: Tema.texto }
        Texto { x: 13; y: -height / 2; text: "Tu red"; font { pixelSize: Tema.chica; weight: Font.DemiBold } style: Text.Outline; styleColor: Tema.fondo }
    }

    // --- rótulos: los países con más actividad, sin encimarse ---
    readonly property var rotulos: {
        const alto = Tema.chica + 8, salida = []
        const puestos = [modos, lupas].filter(q => q.visible).map(q => [q.x, q.y, q.width, q.height])
        if (destino) puestos.push([ox + destino[0] * k - 10, oy + destino[1] * k - 10, 66, 20])
        for (const c of orden.slice(0, Math.round(10 * zoom))) {     // de lejos sólo se nombra a los principales
            if (salida.length >= Math.min(14, Math.max(height > 140 ? 3 : 1, Math.round(width / 130)) + Math.floor(zoom * 1.5))) break
            const p = Geo.centro(c), t = P.nombre(c) + "  " + F.corto(valores[c])
            if (c === casa) continue
            const w = t.length * Tema.chica * 0.56 + 14, px = ox + p[0] * k, py = oy + p[1] * k
            // Arriba del país; si ese lugar está ocupado, a los costados o abajo.
            const lugar = [[px - w / 2, py - alto - 5], [px - w - 8, py - alto / 2], [px + 8, py - alto / 2], [px - w / 2, py + 6]].find(([x, y]) =>
                x >= 4 && y >= 4 && x + w <= width - 4 && y + alto <= height - 4
                && !puestos.some(q => x < q[0] + q[2] + 3 && x + w + 3 > q[0] && y < q[1] + q[3] + 2 && y + alto + 2 > q[1]))
            if (!lugar) continue
            puestos.push([lugar[0], lugar[1], w, alto])
            salida.push({ c: c, x: lugar[0] + w / 2, y: lugar[1] })
        }
        return salida
    }
    Repeater {
        model: m.width > 300 ? m.rotulos : []
        Rectangle {
            id: rot
            required property var modelData
            x: modelData.x - width / 2; y: modelData.y
            width: dentroRot.implicitWidth + 12; height: Tema.chica + 8
            radius: 4
            color: Qt.alpha(Tema.fondo, 0.86)
            border { width: 1; color: m.elegido === modelData.c ? Tema.texto : Qt.alpha(m.tinta, 0.5) }
            Row {
                id: dentroRot
                anchors.centerIn: parent
                spacing: 5
                Texto { text: P.nombre(rot.modelData.c); font.pixelSize: Tema.chica }
                Texto { text: F.corto(m.valores[rot.modelData.c]); font { pixelSize: Tema.chica; weight: Font.Bold } }
            }
        }
    }

    // --- puntero ---
    MouseArea {
        id: raton
        anchors.fill: parent
        hoverEnabled: true
        preventStealing: true
        property real px; property real py; property bool movido
        cursorShape: pressed && movido ? Qt.ClosedHandCursor : m.encima ? Qt.PointingHandCursor : Qt.ArrowCursor
        function pais(x, y) {
            let mejor = "", d = 100
            for (const c of m.orden) if (!P.paises[c][3]) {
                const p = Geo.centro(c), q = Math.pow(m.ox + p[0] * m.k - x, 2) + Math.pow(m.oy + p[1] * m.k - y, 2)
                if (q < d) { d = q; mejor = c }
            }
            return mejor || Geo.buscar((x - m.ox) / m.k, (y - m.oy) / m.k)
        }
        onPressed: e => { viaje.stop(); px = e.x; py = e.y; movido = false; m.forceActiveFocus() }
        onPositionChanged: e => {
            if (pressed) {
                if (!movido && Math.hypot(e.x - px, e.y - py) < 5) return
                movido = true
                m.cx -= (e.x - px) / m.k; m.cy -= (e.y - py) / m.k
                px = e.x; py = e.y
                m.limitar()
            } else m.encima = pais(e.x, e.y)
        }
        onExited: m.encima = ""
        onClicked: e => { if (!movido) { const c = pais(e.x, e.y); m.elegir(c === m.elegido ? "" : c) } }
        onDoubleClicked: e => { const c = pais(e.x, e.y); if (c) m.volar(c); else m.acercar(1.8, e.x, e.y) }
        onWheel: e => m.acercar(Math.pow(1.0016, e.angleDelta.y || e.pixelDelta.y * 4), e.x, e.y)
    }
    Rectangle {
        visible: raton.containsMouse && !raton.pressed && !!m.encima
        readonly property var d: m.paises[m.encima]
        x: Math.min(m.width - width - 6, raton.mouseX + 14)
        y: Math.max(6, Math.min(m.height - height - 6, raton.mouseY + 14))
        width: notas.implicitWidth + 16; height: notas.implicitHeight + 12
        radius: 4; color: Tema.alzado; border { width: 1; color: Tema.borde }
        Column {
            id: notas
            x: 8; y: 6
            Texto { text: (P.bandera(m.encima) + " " + P.nombre(m.encima)).trim(); font.weight: Font.DemiBold }
            Texto {
                font.pixelSize: Tema.chica; color: Tema.suave
                text: m.deAtaques ? (parent.parent.d ? F.plural(parent.parent.d.n, "bloqueo", "bloqueos") + "\n" + F.plural(parent.parent.d.ips, "dirección IP", "direcciones IP") + "\nÚltimo " + F.hace(m.ahora - parent.parent.d.ultimo) : "Sin ataques en este periodo")
                    : m.trafico[m.encima] ? F.plural(m.trafico[m.encima], "flujo", "flujos") : "Sin tráfico en este periodo"
            }
        }
    }

    // --- controles ---
    Segmentos {
        id: modos
        visible: m.height > Tema.u * 8
        x: 8; y: 8
        opciones: [["ataques", "Ataques"], ["trafico", "Tráfico"]]
        valor: m.modo
        onElegido: v => m.cambiarModo(v)
    }
    Column {
        id: lupas
        visible: m.height > Tema.u * 6
        anchors { right: parent.right; bottom: parent.bottom; margins: 8 }
        spacing: 4
        Boton { icono: "zoom-in"; ayuda: "Acercar"; color: Tema.plano; onPulsado: m.acercar(1.6, m.width / 2, m.height / 2) }
        Boton { icono: "zoom-out"; ayuda: "Alejar"; color: Tema.plano; enabled: m.zoom > 1; onPulsado: m.acercar(1 / 1.6, m.width / 2, m.height / 2) }
        Boton { visible: m.height > 200; icono: "zoom-fit-best"; ayuda: "Ver todo el mundo"; color: Tema.plano; enabled: m.zoom > 1; onPulsado: m.entero() }
    }
    Row {
        visible: m.tope > 0 && m.width > 380
        anchors { left: parent.left; bottom: parent.bottom; margins: 10 }
        spacing: 6
        Texto { text: "1"; font.pixelSize: Tema.chica; color: Tema.suave }
        Rectangle {
            width: Tema.u * 4.5; height: 6; radius: 3; anchors.verticalCenter: parent.verticalCenter
            gradient: Gradient { orientation: Gradient.Horizontal; GradientStop { position: 0; color: Tema.rampa(m.tinta, 0.05) } GradientStop { position: 1; color: m.tinta } }
        }
        Texto { text: F.corto(m.tope) + (m.deAtaques ? " bloqueos" : " flujos"); font.pixelSize: Tema.chica; color: Tema.suave }
    }
    Texto { visible: !m.tope; anchors.centerIn: parent; text: m.deAtaques ? "Sin ataques bloqueados en este periodo" : "Sin datos de tráfico por país"; color: Tema.suave }
}
