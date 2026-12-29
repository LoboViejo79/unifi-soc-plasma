import QtQuick

// Un sector del panel con su título. El contenido ocupa lo que queda debajo.
Rectangle {
    id: c
    property string titulo
    property string nota
    default property alias contenido: dentro.data
    color: Tema.plano
    radius: Tema.radio
    border { width: 1; color: Tema.borde }
    Texto { id: rotulo; visible: !!c.titulo; x: Tema.aire; y: Math.round(Tema.aire * 0.8); width: Math.min(implicitWidth, parent.width - 2 * Tema.aire); text: c.titulo; font.weight: Font.DemiBold }
    Texto { visible: !!c.nota; anchors { right: parent.right; rightMargin: Tema.aire; left: rotulo.right; leftMargin: Tema.aire; baseline: rotulo.baseline } horizontalAlignment: Text.AlignRight; text: c.nota; font.pixelSize: Tema.chica; color: Tema.tenue }
    Item {
        id: dentro
        clip: true
        anchors { fill: parent; leftMargin: Tema.aire; rightMargin: Tema.aire; bottomMargin: Math.round(Tema.aire * 0.7); topMargin: c.titulo ? Math.round(rotulo.y + rotulo.height + Tema.aire * 0.5) : Math.round(Tema.aire * 0.7) }
    }
}
