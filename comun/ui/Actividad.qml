import QtQuick
import QtQuick.Layouts
import "Formato.js" as F

// Consumo de internet: velocidad, aplicaciones, destinos y equipos.
Flickable {
    id: a
    property var d: ({})
    readonly property bool ancho: width > Tema.u * 38
    readonly property real cuerpo: Math.max(height, Tema.u * (ancho ? 27 : 52))
    contentHeight: cuerpo
    clip: true
    boundsBehavior: Flickable.StopAtBounds
    GridLayout {
        width: a.width; height: a.cuerpo
        columns: a.ancho ? 3 : 1
        rowSpacing: Tema.aire; columnSpacing: Tema.aire
        Caja {
            Layout.columnSpan: a.ancho ? 3 : 1
            Layout.fillWidth: true; Layout.fillHeight: true
            Layout.preferredHeight: a.ancho ? 45 : 26
            titulo: "Internet, en Mbps"
            Row {
                id: leyenda
                anchors.right: parent.right; spacing: Tema.aire
                Repeater {
                    model: [["Bajada", Tema.bajada, (a.d.tasa || {}).baja], ["Subida", Tema.subida, (a.d.tasa || {}).sube]]
                    Row { required property var modelData; spacing: 5
                        Rectangle { width: 10; height: 3; radius: 1.5; color: parent.modelData[1]; anchors.verticalCenter: parent.verticalCenter }
                        Texto { text: parent.modelData[0] + " " + F.velocidad(parent.modelData[2]); font.pixelSize: Tema.chica; color: Tema.suave } }
                }
            }
            Grafico { visible: (a.d.wan || []).length > 1; anchors { fill: parent; topMargin: leyenda.height + 4 } puntos: a.d.wan || [] }
            Texto { visible: (a.d.wan || []).length < 2; anchors.centerIn: parent; width: parent.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.Wrap; color: Tema.suave; text: (a.d.parcial || {}).wan || "Sin historial de internet en este periodo" }
        }
        Caja {
            Layout.columnSpan: 1
            Layout.fillWidth: true; Layout.fillHeight: true
            Layout.preferredHeight: a.ancho ? 55 : 32; Layout.preferredWidth: 46
            titulo: "Aplicaciones"
            ListView {
                id: apps
                anchors.fill: parent; clip: true; boundsBehavior: Flickable.StopAtBounds
                readonly property var filas: (a.d.actividad || []).length ? a.d.actividad : (a.d.apps || []).map(x => ({ app: x.nombre, total: x.n, baja: 0, sube: 0, clientes: 0, principal: "" }))
                readonly property real tope: filas.length ? Math.max(1, filas[0].total) : 1
                model: filas; spacing: Math.round(Tema.u * 0.3)
                delegate: Item {
                    id: ap
                    required property var modelData
                    width: apps.width; height: Math.round(Tema.normal * 1.45 + Tema.chica * 1.4) + 6
                    Texto { id: total; anchors.right: parent.right; text: F.tamano(ap.modelData.total) }
                    Texto { anchors { left: parent.left; right: total.left; rightMargin: 8 } text: ap.modelData.app }
                    Texto { id: partes; visible: ap.modelData.baja + ap.modelData.sube > 0; anchors.right: parent.right; y: total.height; font.pixelSize: Tema.chica; color: Tema.suave; text: "↓ " + F.tamano(ap.modelData.baja) + "  ↑ " + F.tamano(ap.modelData.sube) }
                    Texto { anchors { left: parent.left; right: partes.left; rightMargin: 8 } y: total.height; font.pixelSize: Tema.chica; color: Tema.tenue; text: ap.modelData.principal ? ap.modelData.principal + (ap.modelData.clientes > 1 ? " y " + F.plural(ap.modelData.clientes - 1, "equipo más", "equipos más") : "") : "" }
                    Rectangle { y: parent.height - 4; width: parent.width; height: 3; radius: 1.5; color: Tema.alzado }
                    Rectangle { y: parent.height - 4; width: Math.max(2, parent.width * (ap.modelData.baja || ap.modelData.total) / apps.tope); height: 3; radius: 1.5; color: Tema.bajada; id: b1 }
                    Rectangle { visible: ap.modelData.sube > 0; x: b1.width + 1; y: parent.height - 4; width: Math.max(1, parent.width * ap.modelData.sube / apps.tope - 1); height: 3; radius: 1.5; color: Tema.subida }
                }
                Texto { visible: !apps.count; width: parent.width; wrapMode: Text.Wrap; color: Tema.suave; text: (a.d.parcial || {}).actividad || "Sin consumo registrado. En la consola, activá la identificación de tráfico." }
            }
        }
        Caja { Layout.fillWidth: true; Layout.fillHeight: true; Layout.preferredHeight: a.ancho ? 55 : 21; Layout.preferredWidth: 27; titulo: "Destinos, por flujos"; Barras { anchors.fill: parent; filas: a.d.destinos || [] } }
        Caja { Layout.fillWidth: true; Layout.fillHeight: true; Layout.preferredHeight: a.ancho ? 55 : 21; Layout.preferredWidth: 27; titulo: "Equipos, por flujos"; Barras { anchors.fill: parent; filas: a.d.clientes || [] } }
    }
}
