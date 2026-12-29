import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM

KCM.SimpleKCM {
    property alias cfg_escala: escala.value
    property alias cfg_opacidad: opacidad.value
    property alias cfg_coloresPlasma: plasma.checked
    property alias cfg_animar: animar.checked
    property alias cfg_cifras: cifras.checked
    property string cfg_muestra
    property string cfg_periodo
    property string cfg_vista
    property bool cfg_fijo
    property int cfg_escalaDefault
    property int cfg_opacidadDefault
    property bool cfg_coloresPlasmaDefault
    property bool cfg_animarDefault
    property bool cfg_cifrasDefault
    property string cfg_muestraDefault
    property string cfg_periodoDefault
    property string cfg_vistaDefault
    property bool cfg_fijoDefault
    Kirigami.FormLayout {
        QQC2.ComboBox {
            Kirigami.FormData.label: "En la barra mostrar:"
            textRole: "t"; valueRole: "v"
            model: [{ t: "Bloqueos", v: "bloqueos" }, { t: "Velocidad de internet", v: "velocidad" }, { t: "Bloqueos y velocidad", v: "ambos" }]
            Component.onCompleted: currentIndex = Math.max(0, indexOfValue(cfg_muestra))
            onActivated: cfg_muestra = currentValue
        }
        Item { Kirigami.FormData.isSection: true }
        RowLayout {
            Kirigami.FormData.label: "Tamaño del texto:"
            QQC2.Slider { id: escala; from: 70; to: 160; stepSize: 5; Layout.preferredWidth: Kirigami.Units.gridUnit * 12 }
            QQC2.Label { text: Math.round(escala.value) + " %" }
        }
        RowLayout {
            Kirigami.FormData.label: "Opacidad en el escritorio:"
            QQC2.Slider { id: opacidad; from: 30; to: 100; stepSize: 1; Layout.preferredWidth: Kirigami.Units.gridUnit * 12 }
            QQC2.Label { text: Math.round(opacidad.value) + " %" }
        }
        QQC2.CheckBox { id: plasma; text: "Usar los colores del tema de Plasma" }
        QQC2.CheckBox { id: cifras; text: "Mostrar la fila de cifras" }
        QQC2.CheckBox { id: animar; text: "Animar los ataques nuevos en el mapa" }
    }
}
