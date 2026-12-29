import QtQuick

// Muchos textos vienen de la red (nombres de equipos, dominios): siempre se muestran tal cual, sin formato.
Text {
    textFormat: Text.PlainText
    color: Tema.texto
    elide: Text.ElideRight
    verticalAlignment: Text.AlignVCenter
    font { pixelSize: Tema.normal; features: { "tnum": 1 } }
}
