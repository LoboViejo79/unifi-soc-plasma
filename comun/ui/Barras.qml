import QtQuick
import "Formato.js" as F
import "Paises.js" as P

// Ranking: nombre, valor y una barra fina proporcional al primero.
ListView {
    id: l
    property var filas: []             // [{ nombre, n, pais? }]
    property bool bytes: false
    property color tono: Tema.bajada
    property string vacio: "Sin datos en este periodo"
    readonly property real tope: filas.length ? Math.max(1, filas[0].n) : 1
    clip: true
    boundsBehavior: Flickable.StopAtBounds
    model: filas
    spacing: Math.round(Tema.u * 0.28)
    delegate: Item {
        required property var modelData
        width: l.width
        height: Math.round(Tema.normal * 1.45) + 5
        Texto { id: valor; anchors.right: parent.right; text: l.bytes ? F.tamano(parent.modelData.n) : F.numero(parent.modelData.n); color: Tema.suave }
        Texto { anchors { left: parent.left; right: valor.left; rightMargin: Tema.aire } text: ((parent.modelData.pais ? P.bandera(parent.modelData.pais) + " " : "") + (parent.modelData.nombre || "Sin nombre")).trim() }
        Rectangle { y: parent.height - 4; width: parent.width; height: 3; radius: 1.5; color: Tema.alzado }
        Rectangle { y: parent.height - 4; width: Math.max(3, parent.width * parent.modelData.n / l.tope); height: 3; radius: 1.5; color: l.tono }
    }
    Texto { visible: !l.filas.length; width: parent.width; text: l.vacio; color: Tema.tenue; wrapMode: Text.Wrap }
}
