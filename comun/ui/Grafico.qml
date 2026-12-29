import QtQuick
import "Formato.js" as F

// Velocidad de internet en el tiempo, en Mbps. Bajada y subida comparten la misma escala.
Item {
    id: g
    property var puntos: []            // [[hora, bajada, subida], …]
    readonly property real izq: Tema.u * 2.1
    readonly property real alto: height - Tema.chica - 8
    readonly property real ancho: width - izq
    readonly property real t0: puntos.length ? puntos[0][0] : 0
    readonly property real t1: puntos.length ? Math.max(t0 + 1, puntos[puntos.length - 1][0]) : 1
    readonly property real tope: {
        let t = 0
        for (const p of puntos) t = Math.max(t, p[1], p[2])
        const e = Math.pow(10, Math.floor(Math.log(Math.max(t, 0.001)) / Math.LN10))
        for (const f of [1, 2, 4, 5, 10]) if (t <= f * e) return f * e
        return 1
    }
    function px(t) { return izq + ancho * (t - t0) / (t1 - t0) }
    function py(v) { return 4 + (alto - 4) * (1 - v / tope) }
    readonly property var en: {
        if (!raton.containsMouse || raton.mouseX < izq || !puntos.length) return null
        const t = t0 + (raton.mouseX - izq) / ancho * (t1 - t0)
        let m = puntos[0]
        for (const p of puntos) if (Math.abs(p[0] - t) < Math.abs(m[0] - t)) m = p
        return m
    }
    Accessible.role: Accessible.Chart
    Accessible.name: "Velocidad de internet, máximo " + F.coma(tope, 0) + " Mbps"
    Repeater {
        model: 5
        Item {
            required property int index
            y: g.py(g.tope * index / 4); width: g.width
            Rectangle { x: g.izq; width: g.ancho; height: 1; color: Tema.borde; opacity: parent.index ? 0.6 : 1 }
            Texto { width: g.izq - 6; y: -height / 2; horizontalAlignment: Text.AlignRight; text: { const v = g.tope * parent.index / 4; return F.coma(v, g.tope < 4 ? 1 : g.tope < 10 && v % 1 ? 1 : 0) } font.pixelSize: Tema.chica; color: Tema.tenue }
        }
    }
    Canvas {
        id: lienzo
        anchors.fill: parent
        readonly property var cambio: [g.puntos, g.tope, Tema.fondo, width, height]
        onCambioChanged: requestPaint()
        onPaint: {
            const c = getContext("2d")
            c.reset()
            if (g.puntos.length < 2) return
            for (const [i, tono] of [[1, Tema.bajada], [2, Tema.subida]]) {
                c.beginPath()
                g.puntos.forEach((p, n) => n ? c.lineTo(g.px(p[0]), g.py(p[i])) : c.moveTo(g.px(p[0]), g.py(p[i])))
                c.lineWidth = 1.6; c.lineJoin = "round"; c.strokeStyle = tono
                c.stroke()
                c.lineTo(g.px(g.t1), g.py(0)); c.lineTo(g.px(g.t0), g.py(0)); c.closePath()
                c.fillStyle = Qt.alpha(tono, 0.16)
                c.fill()
            }
        }
    }
    Repeater {
        model: g.puntos.length > 1 ? 4 : 0
        Texto {
            required property int index
            readonly property real t: g.t0 + (g.t1 - g.t0) * index / 3
            text: index === 3 ? "Ahora" : g.t1 - g.t0 > 90000 ? F.fecha(t) : F.hora(t)
            font.pixelSize: Tema.chica; color: Tema.tenue
            x: index === 0 ? g.izq : index === 3 ? g.width - width : g.px(t) - width / 2
            y: g.height - height
        }
    }
    MouseArea { id: raton; anchors.fill: parent; hoverEnabled: true }
    Item {
        visible: !!g.en
        Rectangle { x: g.en ? g.px(g.en[0]) : 0; y: 4; width: 1; height: g.alto - 4; color: Tema.suave }
        Repeater { model: g.en ? [[1, Tema.bajada], [2, Tema.subida]] : []; Rectangle { required property var modelData; x: g.en ? g.px(g.en[0]) - 4 : 0; y: g.en ? g.py(g.en[modelData[0]]) - 4 : 0; width: 9; height: 9; radius: 4.5; color: modelData[1]; border { width: 2; color: Tema.plano } } }
        Rectangle {
            x: g.en ? Math.max(g.izq, Math.min(g.width - width, g.px(g.en[0]) + (g.px(g.en[0]) > g.width * 0.6 ? -width - 10 : 10))) : 0; y: 6
            width: nota.implicitWidth + 14; height: nota.implicitHeight + 8; radius: 4; color: Tema.alzado; border { width: 1; color: Tema.borde }
            Texto { id: nota; anchors.centerIn: parent; font.pixelSize: Tema.chica; text: g.en ? F.momento(g.en[0]) + "\nBajada " + F.velocidad(g.en[1] * 1e6) + "\nSubida " + F.velocidad(g.en[2] * 1e6) : "" }
        }
    }
}
