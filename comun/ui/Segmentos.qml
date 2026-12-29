import QtQuick

// Botonera de una sola elección: periodos, pestañas y filtros.
Rectangle {
    id: s
    property var opciones: []      // [[valor, texto, contador?], …]
    property string valor
    property bool repartido: false
    signal elegido(string v)
    implicitHeight: Math.round(Tema.u * 1.45)
    implicitWidth: fila.implicitWidth + 4
    radius: Tema.radio
    color: Tema.plano
    border { width: 1; color: Tema.borde }
    Row {
        id: fila
        x: 2; y: 2; height: parent.height - 4
        Repeater {
            model: s.opciones
            Rectangle {
                id: op
                required property var modelData
                readonly property bool esta: modelData[0] === s.valor
                width: s.repartido ? (s.width - 4) / s.opciones.length : rotulo.implicitWidth + Math.round(Tema.u * 0.95)
                height: fila.height
                radius: Tema.radio - 2
                color: esta ? Tema.mezcla(Tema.fondo, Tema.acento, 0.34) : zona.containsMouse ? Tema.alzado : "transparent"
                border { width: activeFocus ? 2 : 0; color: Tema.texto }
                activeFocusOnTab: true
                Accessible.role: Accessible.RadioButton
                Accessible.name: modelData[1]
                Accessible.checked: esta
                Keys.onReturnPressed: s.elegido(modelData[0])
                Keys.onSpacePressed: s.elegido(modelData[0])
                Row {
                    id: rotulo
                    anchors.centerIn: parent
                    spacing: 5
                    Texto { text: op.modelData[1]; color: op.esta ? Tema.texto : Tema.suave; font.weight: op.esta ? Font.DemiBold : Font.Normal; anchors.verticalCenter: parent.verticalCenter }
                    Rectangle {
                        visible: (op.modelData[2] || 0) > 0
                        width: Math.max(height, cuenta.implicitWidth + 8); height: Math.round(Tema.u * 0.8); radius: height / 2
                        color: Tema.serio
                        anchors.verticalCenter: parent.verticalCenter
                        Texto { id: cuenta; anchors.centerIn: parent; text: op.modelData[2] || ""; color: "#14100d"; font { pixelSize: Tema.chica; weight: Font.Bold } }
                    }
                }
                MouseArea { id: zona; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: s.elegido(op.modelData[0]) }
            }
        }
    }
}
