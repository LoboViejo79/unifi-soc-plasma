import QtQuick
import org.kde.kirigami as Kirigami
import "Formato.js" as F
import "Paises.js" as P

// Las direcciones que atacan. Al tocar una se ve el detalle y qué se puede hacer con ella.
ListView {
    id: l
    property var filas: []
    property var insisten: ({})
    property var ignoradas: []
    property double ahora
    property string abierta
    signal copiar(string ip)
    signal ignorar(string ip)
    readonly property real tope: filas.length ? Math.max(1, filas[0].n) : 1
    clip: true
    boundsBehavior: Flickable.StopAtBounds
    model: filas
    spacing: 2
    delegate: Rectangle {
        id: f
        required property var modelData
        readonly property bool esta: l.abierta === modelData.ip
        readonly property bool insiste: !!l.insisten[modelData.ip]
        width: l.width
        height: columna.implicitHeight + 8
        radius: 4
        color: esta ? Tema.alzado : zona.containsMouse ? Qt.alpha(Tema.alzado, 0.6) : "transparent"
        border { width: activeFocus ? 2 : 0; color: Tema.acento }
        activeFocusOnTab: true
        Accessible.role: Accessible.Button
        Accessible.name: modelData.ip + ", " + P.nombre(modelData.pais) + ", " + F.plural(modelData.n, "bloqueo", "bloqueos")
        Keys.onReturnPressed: l.abierta = esta ? "" : modelData.ip
        Keys.onSpacePressed: l.abierta = esta ? "" : modelData.ip
        MouseArea { id: zona; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: l.abierta = f.esta ? "" : f.modelData.ip }
        Column {
            id: columna
            x: 6; y: 4; width: parent.width - 12
            spacing: 2
            Item {
                width: parent.width; height: Math.round(Tema.normal * 1.45)
                Texto { id: cuantos; anchors.right: parent.right; text: F.numero(f.modelData.n); font.weight: Font.DemiBold }
                Rectangle { id: marca; visible: f.insiste; anchors { right: cuantos.left; rightMargin: 6; verticalCenter: parent.verticalCenter } width: rotulo.implicitWidth + 10; height: Tema.chica + 6; radius: 3; color: Qt.alpha(Tema.serio, 0.2); border { width: 1; color: Tema.serio }
                    Texto { id: rotulo; anchors.centerIn: parent; text: "Insiste"; font.pixelSize: Tema.chica } }
                Texto { anchors { left: parent.left; right: marca.visible ? marca.left : cuantos.left; rightMargin: 6 } text: (P.bandera(f.modelData.pais) + "  " + f.modelData.ip).trim() }
            }
            Item {
                width: parent.width; height: Math.round(Tema.chica * 1.4)
                Texto { id: cuando; anchors.right: parent.right; text: F.hace(l.ahora - f.modelData.hasta); font.pixelSize: Tema.chica; color: Tema.tenue }
                Texto { anchors { left: parent.left; right: cuando.left; rightMargin: 6 } font.pixelSize: Tema.chica; color: Tema.suave
                    text: P.nombre(f.modelData.pais) + (f.modelData.servicios.length ? ": " + f.modelData.servicios.join(", ") : "") }
            }
            Rectangle { width: parent.width; height: 2; radius: 1; color: Tema.borde; Rectangle { width: Math.max(2, parent.width * f.modelData.n / l.tope); height: 2; radius: 1; color: f.insiste ? Tema.serio : Tema.critico } }
            Column {
                visible: f.esta
                width: parent.width
                topPadding: 6; spacing: 4
                Repeater {
                    model: f.esta ? [["Bloqueos", F.numero(f.modelData.n) + (f.modelData.intentos > f.modelData.n ? ", con " + F.plural(f.modelData.intentos, "intento", "intentos") : "")], ["Puertos", (f.modelData.puertos.join(", ") || "sin dato") + (f.modelData.npuertos > f.modelData.puertos.length ? " y " + (f.modelData.npuertos - f.modelData.puertos.length) + " más" : "")],
                        ["Primer intento", F.momento(f.modelData.desde)], ["Último intento", F.momento(f.modelData.hasta)], ["Bloqueado por", f.modelData.politica || "la consola"]] : []
                    Item {
                        required property var modelData
                        width: parent.width; height: Math.round(Tema.chica * 1.45)
                        Texto { id: k; width: Tema.u * 5; text: parent.modelData[0]; font.pixelSize: Tema.chica; color: Tema.tenue }
                        Texto { anchors { left: k.right; right: parent.right } text: parent.modelData[1]; font.pixelSize: Tema.chica }
                    }
                }
                Flow {
                    width: parent.width; spacing: 4
                    Boton { texto: "Copiar IP"; onPulsado: l.copiar(f.modelData.ip) }
                    Boton { texto: "Ver reputación"; ayuda: "Abre AbuseIPDB en el navegador con esta dirección"; onPulsado: Qt.openUrlExternally("https://www.abuseipdb.com/check/" + encodeURIComponent(f.modelData.ip)) }
                    Boton { texto: l.ignoradas.indexOf(f.modelData.ip) >= 0 ? "Sin alertas" : "No alertar"; enabled: l.ignoradas.indexOf(f.modelData.ip) < 0; ayuda: "Deja de avisar por esta dirección. La consola la sigue bloqueando."; onPulsado: l.ignorar(f.modelData.ip) }
                }
            }
        }
    }
}
