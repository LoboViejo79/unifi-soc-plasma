import QtQuick
import org.kde.kirigami as Kirigami

Rectangle {
    id: b
    property string texto
    property string icono
    property string ayuda
    property bool activo: false
    property bool fuerte: false
    property bool gira: false
    signal pulsado()
    implicitHeight: Math.round(Tema.u * 1.45)
    implicitWidth: fila.implicitWidth + (texto ? Tema.u : Math.round(Tema.u * 0.6))
    radius: Tema.radio
    opacity: enabled ? 1 : 0.5
    color: fuerte ? (zona.containsMouse ? Qt.lighter(Tema.acento, 1.12) : Tema.acento) : activo ? Qt.alpha(Tema.acento, 0.22) : zona.containsMouse ? Tema.alzado : "transparent"
    border { width: activeFocus ? 2 : fuerte ? 0 : 1; color: activeFocus ? Tema.texto : activo ? Qt.alpha(Tema.acento, 0.6) : Tema.borde }
    activeFocusOnTab: true
    Accessible.role: Accessible.Button
    Accessible.name: texto || ayuda
    Accessible.onPressAction: pulsado()
    Keys.onReturnPressed: pulsado()
    Keys.onSpacePressed: pulsado()
    Row {
        id: fila
        anchors.centerIn: parent
        spacing: Math.round(Tema.u * 0.35)
        Kirigami.Icon {
            visible: !!b.icono
            source: b.icono
            isMask: true
            color: b.fuerte ? "#ffffff" : b.activo ? Tema.texto : Tema.suave
            width: Math.round(Tema.u * 0.9); height: width
            anchors.verticalCenter: parent.verticalCenter
            id: dibujo
            RotationAnimation { target: dibujo; property: "rotation"; running: b.gira && b.visible; from: 0; to: 360; duration: 900; loops: Animation.Infinite; onStopped: dibujo.rotation = 0 }
        }
        Texto { visible: !!b.texto; text: b.texto; color: b.fuerte ? "#ffffff" : b.activo ? Tema.texto : Tema.suave; font.weight: b.fuerte || b.activo ? Font.DemiBold : Font.Normal; anchors.verticalCenter: parent.verticalCenter }
    }
    MouseArea { id: zona; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: b.pulsado() }
    Globo { visible: zona.containsMouse && !!b.ayuda; texto: b.ayuda }
}
