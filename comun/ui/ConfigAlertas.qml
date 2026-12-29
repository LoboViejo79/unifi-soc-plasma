import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM

KCM.SimpleKCM {
    id: pag
    signal configurationChanged()
    property bool listo: false
    property string nota
    Orden { id: orden }
    Component.onCompleted: orden.correr(["estado"], 20, (d, error) => {
        if (!d) { nota = error; return }
        const a = d.config.avisos, p = d.config.persistente
        sospechoso.checked = a.sospechoso; preocupante.checked = a.preocupante; persistente.checked = a.persistente
        intentos.value = p.intentos; minutos.value = p.minutos; ventana.value = p.ventana; silencio.value = p.silencio; red.checked = p.red
        ignorar.text = d.config.ignorar.join("\n")
        listo = true
    })
    function cambio() { if (listo) configurationChanged() }
    function saveConfig() {
        if (listo) orden.correr(["configurar", JSON.stringify({ avisos: { sospechoso: sospechoso.checked, preocupante: preocupante.checked, persistente: persistente.checked },
            persistente: { intentos: intentos.value, minutos: minutos.value, ventana: ventana.value, silencio: silencio.value, red: red.checked }, ignorar: ignorar.text.split(/[\s,;]+/).filter(x => x) })], 20)
    }
    Kirigami.FormLayout {
        QQC2.CheckBox { id: preocupante; Kirigami.FormData.label: "Avisar ante:"; text: "Eventos preocupantes"; onToggled: pag.cambio() }
        QQC2.CheckBox { id: sospechoso; text: "Eventos sospechosos"; onToggled: pag.cambio() }
        QQC2.CheckBox { id: persistente; text: "Ataques repetidos que se prolongan"; onToggled: pag.cambio() }
        QQC2.Label { text: "El tráfico bloqueado de riesgo bajo nunca genera avisos sueltos."; font: Kirigami.Theme.smallFont; opacity: 0.75 }
        Item { Kirigami.FormData.isSection: true; Kirigami.FormData.label: "Qué es un ataque prolongado" }
        QQC2.SpinBox { id: intentos; Kirigami.FormData.label: "Intentos, como mínimo:"; from: 3; to: 1000; enabled: persistente.checked; onValueModified: pag.cambio() }
        QQC2.SpinBox { id: minutos; Kirigami.FormData.label: "Sostenido al menos:"; from: 1; to: 720; enabled: persistente.checked; textFromValue: v => v + " min"; valueFromText: t => parseInt(t) || 10; onValueModified: pag.cambio() }
        QQC2.SpinBox { id: ventana; Kirigami.FormData.label: "Dentro de los últimos:"; from: 10; to: 1440; stepSize: 10; enabled: persistente.checked; textFromValue: v => v + " min"; valueFromText: t => parseInt(t) || 60; onValueModified: pag.cambio() }
        QQC2.CheckBox { id: red; text: "Sumar las IP de una misma red que se turnan"; enabled: persistente.checked; onToggled: pag.cambio() }
        Item { Kirigami.FormData.isSection: true }
        QQC2.SpinBox { id: silencio; Kirigami.FormData.label: "No repetir la misma alerta por:"; from: 5; to: 1440; stepSize: 15; textFromValue: v => v + " min"; valueFromText: t => parseInt(t) || 120; onValueModified: pag.cambio() }
        QQC2.TextArea { id: ignorar; Kirigami.FormData.label: "Direcciones IP sin alertas:"; Layout.preferredWidth: Kirigami.Units.gridUnit * 14; Layout.preferredHeight: Kirigami.Units.gridUnit * 5; placeholderText: "Una por renglón"; onTextChanged: if (activeFocus) pag.cambio() }
        RowLayout {
            QQC2.Button { text: "Probar alerta"; icon.name: "notifications"; onClicked: orden.correr(["probar-aviso"], 20, (d, error) => pag.nota = d ? d.mensaje : error) }
            QQC2.Label { text: pag.nota }
        }
    }
}
