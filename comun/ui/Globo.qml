import QtQuick
import QtQuick.Controls as QQC2

QQC2.ToolTip {
    id: g
    property string texto
    delay: 500
    padding: Math.round(Tema.u * 0.4)
    contentItem: Texto { text: g.texto; font.pixelSize: Tema.chica; wrapMode: Text.Wrap; elide: Text.ElideNone }
    background: Rectangle { color: Tema.alzado; border { width: 1; color: Tema.borde } radius: 4 }
}
