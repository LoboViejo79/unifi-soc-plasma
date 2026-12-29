import QtQuick
import org.kde.kirigami as Kirigami
import "Formato.js" as F

// Lo que se ve en la barra de tareas: el estado por color y dos renglones con lo importante.
Item {
    id: p
    property var lector
    property string muestra: "bloqueos"    // bloqueos | velocidad | ambos
    property bool vertical: false
    property bool abierto: false
    property bool encima: false
    readonly property var d: lector.datos
    readonly property string nivel: lector.nivel
    readonly property color tono: Tema.deNivel(nivel)
    readonly property string principal: {
        if (!lector.hay) return "SOC"
        if (muestra === "velocidad") return "↓ " + F.velocidad((d.tasa || {}).baja)
        return F.corto((d.resumen || {}).bloqueados)
    }
    readonly property string detalle: {
        const c = lector.falla ? lector.falla.clase : ""
        if (lector.viejo) return c === "clave" || c === "rechazo" ? "Falta API Key" : c === "host" ? "Configurar" : c === "certificado" ? "Certificado" : c ? "Sin conexión" : "Leyendo"
        if (nivel === "preocupante") return "Preocupante"
        if (nivel === "ataque") return "Ataque en curso"
        if (nivel === "sospechoso") return "Sospechoso"
        return muestra === "velocidad" ? "↑ " + F.velocidad((d.tasa || {}).sube) : muestra === "ambos" ? "↓ " + F.velocidad((d.tasa || {}).baja) : "bloqueos"
    }
    readonly property real grueso: vertical ? width : height
    readonly property bool dos: grueso >= 34
    readonly property real letra: Math.max(10, Math.min(17, grueso * (dos ? 0.34 : 0.5)))
    implicitWidth: vertical ? 0 : Math.ceil(icono.width + textos.width + 25)
    implicitHeight: vertical ? Math.ceil(icono.height + textos.height + 14) : 0

    Rectangle {
        anchors { fill: parent; topMargin: p.vertical ? 1 : 3; bottomMargin: p.vertical ? 1 : 3; leftMargin: p.vertical ? 3 : 1; rightMargin: p.vertical ? 3 : 1 }
        radius: Math.min(9, height / 2)
        color: Qt.alpha(p.tono, p.abierto ? 0.32 : p.encima ? 0.26 : 0.15)
        border { width: 1; color: Qt.alpha(p.tono, 0.5) }
        Behavior on color { ColorAnimation { duration: 300 } }
    }
    Kirigami.Icon {
        id: icono
        width: Math.round(Math.max(14, Math.min(26, p.grueso * 0.48))); height: width
        x: p.vertical ? (p.width - width) / 2 : 9
        y: p.vertical ? 6 : (p.height - height) / 2
        isMask: true; color: p.tono
        source: p.nivel === "normal" ? "security-high" : p.nivel === "" ? "network-disconnect" : p.nivel === "sospechoso" ? "security-medium" : "security-low"
    }
    Column {
        id: textos
        x: p.vertical ? (p.width - width) / 2 : icono.x + icono.width + 7
        y: p.vertical ? icono.y + icono.height + 2 : (p.height - height) / 2
        spacing: -1
        Text { text: p.principal; textFormat: Text.PlainText; color: Kirigami.Theme.textColor; anchors.horizontalCenter: p.vertical ? parent.horizontalCenter : undefined; font { pixelSize: p.vertical ? Math.max(9, p.width * 0.25) : p.letra; weight: Font.DemiBold; features: { "tnum": 1 } } }
        Text { visible: p.dos && !p.vertical; text: p.detalle; textFormat: Text.PlainText; color: Kirigami.Theme.textColor; opacity: 0.8; font { pixelSize: Math.max(9, p.letra * 0.74); features: { "tnum": 1 } } }
    }
}
