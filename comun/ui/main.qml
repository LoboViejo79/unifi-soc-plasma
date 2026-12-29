import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasmoid
import "Formato.js" as F

// El mismo código sirve a los dos widgets: en la barra se ve la pastilla y se abre el panel; en el escritorio, el panel entero.
PlasmoidItem {
    id: raiz
    readonly property var cfg: Plasmoid.configuration
    readonly property bool enBarra: Plasmoid.formFactor === PlasmaCore.Types.Horizontal || Plasmoid.formFactor === PlasmaCore.Types.Vertical
    Lector {
        id: lectura
        periodo: raiz.cfg.periodo || "DAY"
        onPeriodoChanged: if (raiz.cfg.periodo !== periodo) raiz.cfg.periodo = periodo
        rapido: !!raiz.fullRepresentationItem && raiz.fullRepresentationItem.flujosALaVista && (raiz.expanded || !raiz.enBarra)
    }
    Binding { target: Tema; property: "plasma"; value: raiz.cfg.coloresPlasma }
    Binding { target: Tema; property: "escala"; value: raiz.cfg.escala / 100 }

    Plasmoid.icon: "security-high"
    Plasmoid.status: lectura.nivel === "preocupante" || lectura.nivel === "ataque" ? PlasmaCore.Types.NeedsAttentionStatus : PlasmaCore.Types.ActiveStatus
    Plasmoid.constraintHints: Plasmoid.CanFillArea
    Plasmoid.backgroundHints: PlasmaCore.Types.NoBackground
    preferredRepresentation: enBarra ? compactRepresentation : fullRepresentation
    hideOnWindowDeactivate: !cfg.fijo
    toolTipTextFormat: Text.PlainText
    toolTipMainText: lectura.viejo ? "SOC UniFi: sin datos recientes" : "SOC UniFi: " + ({ normal: "sin intrusiones", sospechoso: "actividad sospechosa", ataque: "ataque prolongado en curso", preocupante: "intrusión preocupante" })[lectura.nivel]
    toolTipSubText: {
        const d = lectura.datos, r = d.resumen || {}
        if (lectura.falla && lectura.viejo) return lectura.falla.mensaje
        if (!lectura.hay) return "Leyendo la consola"
        const t = [F.plural(r.bloqueados, "bloqueo", "bloqueos") + " de " + F.plural(d.ipsDistintas, "dirección", "direcciones") + " en " + F.periodo(d.periodo)]
        for (const a of (d.ataques || []).slice(0, 3)) t.push("Insiste " + a.ip + ": " + F.plural(a.n, "intento", "intentos"))
        t.push("Internet: ↓ " + F.velocidad(d.tasa.baja) + "  ↑ " + F.velocidad(d.tasa.sube))
        return t.join("\n")
    }
    function configurar() { const a = Plasmoid.internalAction("configure"); if (a) a.trigger() }

    compactRepresentation: MouseArea {
        id: zona
        readonly property bool vertical: Plasmoid.formFactor === PlasmaCore.Types.Vertical
        Layout.minimumWidth: vertical ? 0 : pastilla.implicitWidth
        Layout.maximumWidth: vertical ? Infinity : pastilla.implicitWidth
        Layout.minimumHeight: vertical ? pastilla.implicitHeight : 0
        Layout.maximumHeight: vertical ? pastilla.implicitHeight : Infinity
        hoverEnabled: true
        activeFocusOnTab: true
        Accessible.role: Accessible.Button
        Accessible.name: "SOC UniFi: " + pastilla.principal + ", " + pastilla.detalle
        property bool estaba: false
        onPressed: estaba = raiz.expanded
        onClicked: raiz.expanded = !estaba
        Keys.onReturnPressed: raiz.expanded = !raiz.expanded
        Keys.onSpacePressed: raiz.expanded = !raiz.expanded
        Pastilla { id: pastilla; anchors.fill: parent; lector: lectura; muestra: raiz.cfg.muestra; vertical: zona.vertical; abierto: raiz.expanded; encima: zona.containsMouse }
    }

    fullRepresentation: Item {
        id: hoja
        readonly property bool flujosALaVista: panel.flujosALaVista
        readonly property var ventana: Window.window
        // En la ventana de la barra se usa el fondo sólido: con el translúcido, lo de atrás tapa los datos.
        onVentanaChanged: if (raiz.enBarra && ventana && "backgroundHints" in ventana) ventana.backgroundHints = PlasmaCore.AppletPopup.SolidBackground
        Layout.minimumWidth: Kirigami.Units.gridUnit * 16
        Layout.minimumHeight: Kirigami.Units.gridUnit * 14
        Layout.preferredWidth: Kirigami.Units.gridUnit * (raiz.enBarra ? 56 : 54)
        Layout.preferredHeight: Kirigami.Units.gridUnit * (raiz.enBarra ? 36 : 34)
        Rectangle {
            anchors { fill: parent; margins: raiz.enBarra ? -Kirigami.Units.smallSpacing : 0 }
            color: Tema.fondo; opacity: raiz.enBarra ? 1 : raiz.cfg.opacidad / 100
            radius: raiz.enBarra ? 4 : 12
            border { width: raiz.enBarra ? 0 : 1; color: Tema.borde }
        }
        Panel {
            id: panel
            anchors { fill: parent; margins: raiz.enBarra ? Math.round(Tema.aire * 0.6) : Math.round(Tema.u * 0.75) }
            lector: lectura
            vista: raiz.cfg.vista || "ataques"
            onVistaChanged: if (raiz.cfg.vista !== vista) raiz.cfg.vista = vista
            animar: raiz.cfg.animar && (raiz.expanded || !raiz.enBarra)
            conCifras: raiz.cfg.cifras
            fijable: raiz.enBarra; fijo: raiz.cfg.fijo
            onFijar: si => raiz.cfg.fijo = si
            onConfigurar: raiz.configurar()
        }
    }
}
