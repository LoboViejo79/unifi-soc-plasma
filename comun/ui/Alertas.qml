import QtQuick
import "Formato.js" as F
import "Paises.js" as P

// Lo que está pasando ahora y lo que ya se avisó.
Flickable {
    id: v
    property var d: ({})
    property double ahora
    signal elegir(string pais)
    signal configurar()
    readonly property var cfg: d.config || {}
    readonly property var regla: cfg.persistente || {}
    contentHeight: columna.implicitHeight
    clip: true
    boundsBehavior: Flickable.StopAtBounds
    Column {
        id: columna
        width: v.width; spacing: Tema.aire
        Texto { text: "Ataques prolongados en curso"; font { pixelSize: Tema.media; weight: Font.DemiBold } }
        Texto { visible: !(v.d.ataques || []).length; width: parent.width; wrapMode: Text.Wrap; color: Tema.suave; text: "Ningún origen insiste en este momento." }
        Repeater {
            model: v.d.ataques || []
            Rectangle {
                id: at
                required property var modelData
                width: columna.width; height: cont.implicitHeight + Tema.aire * 1.6
                radius: Tema.radio; color: Tema.mezcla(Tema.fondo, Tema.serio, 0.12); border { width: 1; color: Qt.alpha(Tema.serio, zona.containsMouse ? 1 : 0.55) }
                MouseArea { id: zona; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: v.elegir(at.modelData.pais) }
                Column {
                    id: cont
                    x: Tema.aire; y: Tema.aire * 0.8; width: parent.width - 2 * Tema.aire; spacing: 3
                    Texto { width: parent.width; font.weight: Font.DemiBold; text: (P.bandera(at.modelData.pais) + "  " + at.modelData.ip).trim() + (at.modelData.equipos > 1 ? "  (" + at.modelData.equipos + " direcciones de la misma red)" : "") }
                    Texto { width: parent.width; wrapMode: Text.Wrap; color: Tema.suave; text: P.nombre(at.modelData.pais) + ": " + F.plural(at.modelData.n, "intento", "intentos") + " en " + F.duracion(at.modelData.hasta - at.modelData.desde) + ", último " + F.hace(v.ahora - at.modelData.hasta) + ". Contra " + (at.modelData.servicios.join(", ") || "varios puertos") + "." }
                }
            }
        }
        Texto { topPadding: Tema.aire; text: "Alertas enviadas"; font { pixelSize: Tema.media; weight: Font.DemiBold } }
        Texto { visible: !(v.d.avisos || []).length; width: parent.width; wrapMode: Text.Wrap; color: Tema.suave
            text: v.d.demo ? "En la demostración no se mandan alertas." : "Todavía ninguna. Se avisa ante eventos sospechosos, preocupantes o ataques prolongados." }
        Repeater {
            model: v.d.avisos || []
            Item {
                id: av
                required property var modelData
                width: columna.width; height: texto.implicitHeight + 6
                Rectangle { y: 4; width: 3; height: parent.height - 8; radius: 1.5; color: Tema.deNivel(av.modelData.nivel) }
                Column {
                    id: texto
                    x: 12; y: 3; width: parent.width - 12
                    Item { width: parent.width; height: t1.height
                        Texto { id: t2; anchors.right: parent.right; text: F.momento(av.modelData.t); font.pixelSize: Tema.chica; color: Tema.tenue }
                        Texto { id: t1; anchors { left: parent.left; right: t2.left; rightMargin: 8 } text: av.modelData.titulo; font.weight: Font.DemiBold } }
                    Texto { width: parent.width; text: av.modelData.texto; wrapMode: Text.Wrap; font.pixelSize: Tema.chica; color: Tema.suave }
                }
            }
        }
        Texto {
            topPadding: Tema.aire; width: parent.width; wrapMode: Text.Wrap; font.pixelSize: Tema.chica; color: Tema.tenue
            text: "Se considera ataque prolongado: " + (v.regla.intentos || 10) + " intentos o más desde el mismo origen, sostenidos al menos " + (v.regla.minutos || 10) + " minutos dentro de una ventana de " + (v.regla.ventana || 60) + " minutos."
        }
        Boton { texto: "Cambiar alertas"; icono: "configure"; onPulsado: v.configurar() }
    }
}
