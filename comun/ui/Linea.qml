import QtQuick
import "Formato.js" as F

// Bloqueos a lo largo del periodo. Un punto marca los tramos con eventos sospechosos o preocupantes.
Item {
    id: g
    property var tramos: []            // [[desde, bajos, con riesgo], …]
    readonly property real tope: { let t = 1; for (const x of tramos) t = Math.max(t, x[1] + x[2]); return t }
    readonly property real paso: tramos.length ? width / tramos.length : 0
    readonly property real alto: height - Tema.chica - 6
    property int en: raton.containsMouse && paso ? Math.min(tramos.length - 1, Math.floor(raton.mouseX / paso)) : -1
    readonly property bool largo: tramos.length > 1 && tramos[tramos.length - 1][0] - tramos[0][0] > 90000
    Accessible.role: Accessible.Chart
    Accessible.name: "Bloqueos en el tiempo, máximo " + tope + " por tramo"
    Repeater {
        model: g.tramos
        Item {
            required property var modelData
            required property int index
            readonly property real n: modelData[1] + modelData[2]
            x: index * g.paso; width: g.paso; height: g.alto
            Rectangle { anchors.bottom: parent.bottom; width: Math.max(1, parent.width - 2); height: parent.n ? Math.max(2, (g.alto - 9) * parent.n / g.tope) : 1; radius: Math.min(2, width / 2); color: parent.n ? g.en === parent.index ? Qt.lighter(Tema.critico, 1.25) : Qt.alpha(Tema.critico, 0.85) : Tema.borde }
            Rectangle { visible: parent.modelData[2] > 0; x: (parent.width - 2) / 2 - 2.5; y: g.alto - Math.max(2, (g.alto - 9) * parent.n / g.tope) - 7; width: 5; height: 5; radius: 2.5; color: Tema.aviso }
        }
    }
    Repeater {
        model: g.tramos.length ? 4 : 0
        Texto {
            required property int index
            readonly property var t: g.tramos[Math.round(index * (g.tramos.length - 1) / 3)]
            text: index === 3 ? "Ahora" : g.largo ? F.fecha(t[0]) : F.hora(t[0])
            font.pixelSize: Tema.chica; color: Tema.tenue
            x: index === 0 ? 0 : index === 3 ? g.width - width : g.width * index / 3 - width / 2
            y: g.height - height
        }
    }
    MouseArea { id: raton; anchors.fill: parent; hoverEnabled: true }
    Rectangle {
        visible: g.en >= 0
        readonly property var d: g.en >= 0 ? g.tramos[g.en] : null
        x: Math.max(0, Math.min(g.width - width, g.en * g.paso - width / 2)); y: 0
        width: nota.implicitWidth + 12; height: nota.implicitHeight + 6; radius: 4
        color: Tema.alzado; border { width: 1; color: Tema.borde }
        Texto { id: nota; anchors.centerIn: parent; font.pixelSize: Tema.chica; text: parent.d ? F.momento(parent.d[0]) + ": " + F.plural(parent.d[1] + parent.d[2], "bloqueo", "bloqueos") + (parent.d[2] ? ", " + parent.d[2] + " con riesgo" : "") : "" }
    }
}
