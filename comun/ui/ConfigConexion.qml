import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM

// La conexión se comparte entre los dos widgets: se guarda una sola vez.
KCM.SimpleKCM {
    id: pag
    signal configurationChanged()
    property bool listo: false
    property bool tieneClave: false
    property bool llavero: true
    property bool ocupado: false
    property var resultado: null
    Orden { id: orden }
    function leer() {
        orden.correr(["estado"], 20, (d, error) => {
            if (!d) { resultado = { bien: false, mensaje: error }; return }
            host.text = d.config.host; sitio.text = d.config.sitio; pais.text = d.config.pais; dias.value = d.config.dias; demo.checked = d.config.demo
            cada.currentIndex = Math.max(0, cada.indexOfValue(d.config.intervalo))
            tieneClave = d.tieneClave; llavero = d.llavero
            listo = true
        })
    }
    Component.onCompleted: leer()
    function cambio() { if (listo) configurationChanged() }
    function cambios() { return { host: host.text, sitio: sitio.text || "default", pais: pais.text, dias: dias.value, demo: demo.checked, intervalo: cada.currentValue } }
    function saveConfig() { if (listo) orden.correr(["configurar", JSON.stringify(cambios())], 20) }
    function tras(partes, limite) {
        ocupado = true; resultado = null
        orden.correr(["configurar", JSON.stringify(cambios())], 20, (c, falla) => {
            if (!c || c.bien === false) { ocupado = false; resultado = c || { bien: false, mensaje: falla }; return }
            orden.correr(partes, limite, (d, error) => { ocupado = false; resultado = d || { bien: false, mensaje: error }; leer() })
        })
    }
    ColumnLayout {
        spacing: Kirigami.Units.largeSpacing
        Kirigami.InlineMessage {
            Layout.fillWidth: true
            visible: !!pag.resultado && !!pag.resultado.mensaje
            type: pag.resultado && pag.resultado.bien ? Kirigami.MessageType.Positive : Kirigami.MessageType.Error
            text: pag.resultado ? pag.resultado.mensaje || "" : ""
            actions: Kirigami.Action { visible: !!pag.resultado && pag.resultado.clase === "certificado"; text: "Aceptar el certificado nuevo"; onTriggered: pag.tras(["confiar"], 60) }
        }
        Kirigami.FormLayout {
            Layout.fillWidth: true
            QQC2.TextField { id: host; Kirigami.FormData.label: "Consola UniFi:"; placeholderText: "10.20.30.1"; onTextEdited: pag.cambio() }
            RowLayout {
                Kirigami.FormData.label: "API Key:"
                Kirigami.Icon { source: pag.tieneClave ? "emblem-ok-symbolic" : "emblem-important-symbolic"; implicitWidth: Kirigami.Units.iconSizes.small; implicitHeight: implicitWidth }
                QQC2.Label { text: pag.tieneClave ? "Guardada" : "Sin cargar" }
                QQC2.Button { text: pag.tieneClave ? "Cambiar…" : "Ingresar…"; icon.name: "password-show-on"; enabled: !!host.text && !pag.ocupado; onClicked: pag.tras(["clave"], 900) }
                QQC2.Button { visible: pag.tieneClave; text: "Borrar"; icon.name: "edit-delete"; enabled: !pag.ocupado; onClicked: pag.tras(["olvidar-clave"], 30) }
            }
            QQC2.Label { Layout.maximumWidth: Kirigami.Units.gridUnit * 22; wrapMode: Text.Wrap; font: Kirigami.Theme.smallFont; opacity: 0.75
                text: pag.llavero ? "Se crea en la consola: Network, Integrations, Create New API Key. Se guarda cifrada en el llavero del sistema (KWallet)." : "Falta secret-tool (paquete libsecret): la API Key quedaría en un archivo legible sólo por tu usuario." }
            QQC2.Button { text: "Probar conexión"; icon.name: "network-connect"; enabled: !!host.text && !pag.ocupado; onClicked: pag.tras(["probar"], 60) }
            Item { Kirigami.FormData.isSection: true }
            QQC2.ComboBox { id: cada; Kirigami.FormData.label: "Actualizar cada:"; textRole: "t"; valueRole: "v"; model: [{ t: "10 segundos", v: 10 }, { t: "30 segundos", v: 30 }, { t: "45 segundos", v: 45 }, { t: "1 minuto", v: 60 }, { t: "5 minutos", v: 300 }]; onActivated: pag.cambio() }
            QQC2.TextField { id: sitio; Kirigami.FormData.label: "Sitio:"; placeholderText: "default"; onTextEdited: pag.cambio() }
            QQC2.TextField { id: pais; Kirigami.FormData.label: "País de tu red:"; placeholderText: "Automático"; maximumLength: 2; inputMethodHints: Qt.ImhUppercaseOnly; onTextEdited: pag.cambio() }
            QQC2.Label { text: "Dos letras, por ejemplo CL o ES. Es el punto de llegada de los ataques en el mapa."; font: Kirigami.Theme.smallFont; opacity: 0.75 }
            Item { Kirigami.FormData.isSection: true }
            QQC2.SpinBox { id: dias; Kirigami.FormData.label: "Guardar historial:"; from: 1; to: 90; textFromValue: v => v + (v === 1 ? " día" : " días"); valueFromText: t => parseInt(t) || 30; onValueModified: pag.cambio() }
            QQC2.Button { text: "Borrar historial local"; icon.name: "edit-clear-history"; enabled: !pag.ocupado; onClicked: pag.tras(["borrar-historial"], 30) }
            QQC2.CheckBox { id: demo; Kirigami.FormData.label: "Demostración:"; text: "Mostrar datos inventados, sin conectarse"; onToggled: pag.cambio() }
        }
    }
}
