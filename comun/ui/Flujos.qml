import QtQuick
import org.kde.kirigami as Kirigami
import "Formato.js" as F
import "Paises.js" as P

// La tabla de la consola: qué equipo habló con quién, por qué servicio y si se permitió. Las columnas se acomodan al ancho.
Item {
    id: v
    property var todos: []
    property var bloqueos: []
    property var riesgos: []
    property string filtro: "todos"
    property string busca
    signal filtrar(string f)
    readonly property var lista: {
        const base = filtro === "bloqueados" ? bloqueos : filtro === "riesgo" ? riesgos : todos
        const b = busca.trim().toLowerCase()
        return b ? base.filter(f => [f.de.nombre, f.de.ip, f.a.nombre, f.a.ip, f.serv, f.proto, f.app, f.politica, f.firma, String(f.a.puerto), P.nombre(f.de.pais), P.nombre(f.a.pais)].join(" ").toLowerCase().indexOf(b) >= 0) : base
    }
    readonly property var columnas: {
        const u = Tema.u, w = width - 12, c = [["hora", "Hora", 4.1]]
        if (w > u * 24) c.push(["riesgo", "Riesgo", 2.6])
        c.push(["de", "Origen", 0], ["a", "Destino", 0])
        if (w > u * 19) c.push(["serv", "Servicio", 4.6])
        if (w > u * 46) c.push(["app", "Aplicación", 7])
        if (w > u * 56) c.push(["politica", "Política", 7.5])
        if (w > u * 40) c.push(["bytes", "Datos", 4.2])
        if (w > u * 62) c.push(["salida", "Salida", 5])
        c.push(["accion", w > u * 30 ? "Acción" : "", w > u * 30 ? 5 : 1.2])
        const fijo = c.reduce((s, x) => s + x[2] * u, 0), libre = (w - fijo - (c.length - 1) * 8) / 2
        return c.map(x => [x[0], x[1], x[2] ? x[2] * u : Math.max(u * 3, libre)])
    }
    function dato(f, k) {
        switch (k) {
        case "hora": return F.momento(f.t)
        case "de": return (P.bandera(f.de.pais) + " " + f.de.nombre).trim()
        case "a": return (P.bandera(f.a.pais) + " " + f.a.nombre).trim() + (f.a.puerto && f.bloqueado ? " :" + f.a.puerto : "")
        case "serv": return f.serv || (f.a.puerto ? f.proto + " " + f.a.puerto : f.proto) || "Otro"
        case "app": return f.app || "Sin dato"
        case "politica": return f.firma || f.politica || "Ninguna"
        case "bytes": return f.bytes ? F.tamano(f.bytes) : "0 B"
        case "salida": return f.salida || "Local"
        case "accion": return v.width > Tema.u * 30 ? f.bloqueado ? "Bloqueado" : "Permitido" : ""
        }
        return ""
    }
    Flow {
        id: barra
        width: parent.width; spacing: Tema.aire
        Segmentos { opciones: [["todos", v.width > Tema.u * 28 ? "Todos, en vivo" : "Todos"], ["bloqueados", "Bloqueados"], ["riesgo", v.width > Tema.u * 28 ? "Sospechosos y preocupantes" : "Con riesgo"]]; valor: v.filtro; onElegido: f => v.filtrar(f) }
        Rectangle {
            width: Math.min(barra.width, Tema.u * 13); height: Math.round(Tema.u * 1.45); radius: Tema.radio
            color: Tema.plano; border { width: campo.activeFocus ? 2 : 1; color: campo.activeFocus ? Tema.acento : Tema.borde }
            Kirigami.Icon { id: lupa; source: "search"; fallback: "edit-find"; isMask: true; color: Tema.tenue; x: 7; width: Math.round(Tema.u * 0.8); height: width; anchors.verticalCenter: parent.verticalCenter }
            Texto { visible: !campo.text; anchors { left: lupa.right; leftMargin: 6; verticalCenter: parent.verticalCenter } text: "Buscar IP, equipo, puerto o país"; color: Tema.tenue; width: parent.width - x - 6 }
            TextInput { id: campo; anchors { left: lupa.right; leftMargin: 6; right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter } color: Tema.texto; selectionColor: Tema.acento; clip: true; font.pixelSize: Tema.normal; activeFocusOnTab: true; onTextChanged: v.busca = text; Accessible.name: "Buscar en los flujos" }
        }
    }
    Row {
        id: titulos
        x: 6; y: barra.height + Tema.aire; spacing: 8
        Repeater { model: v.columnas; Texto { required property var modelData; width: modelData[2]; text: modelData[1]; font.pixelSize: Tema.chica; color: Tema.tenue } }
    }
    Rectangle { y: titulos.y + titulos.height + 4; width: parent.width; height: 1; color: Tema.borde }
    ListView {
        id: tabla
        anchors { fill: parent; topMargin: titulos.y + titulos.height + 6 }
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        reuseItems: true
        model: v.lista
        delegate: Rectangle {
            id: fila
            required property var modelData
            required property int index
            width: tabla.width; height: Math.round(Tema.normal * 1.9); radius: 3
            color: zona.containsMouse ? Tema.alzado : modelData.riesgo !== "low" ? Qt.alpha(Tema.deRiesgo(modelData.riesgo), 0.13) : "transparent"
            Row {
                x: 6; height: parent.height; spacing: 8
                Repeater {
                    model: v.columnas
                    Item {
                        required property var modelData
                        width: modelData[2]; height: fila.height
                        Riesgo { visible: parent.modelData[0] === "riesgo"; nivel: fila.modelData.riesgo; anchors.verticalCenter: parent.verticalCenter }
                        Rectangle { id: punto; visible: parent.modelData[0] === "accion"; width: 7; height: 7; radius: fila.modelData.bloqueado ? 1 : 3.5; color: fila.modelData.bloqueado ? Tema.critico : Tema.bien; anchors.verticalCenter: parent.verticalCenter }
                        Texto { anchors { fill: parent; leftMargin: punto.visible ? 12 : 0 } visible: parent.modelData[0] !== "riesgo"; text: v.dato(fila.modelData, parent.modelData[0]); color: parent.modelData[0] === "hora" ? Tema.suave : text === "Sin dato" || text === "Ninguna" ? Tema.tenue : Tema.texto }
                    }
                }
            }
            MouseArea { id: zona; anchors.fill: parent; hoverEnabled: true; acceptedButtons: Qt.NoButton }
            Globo {
                visible: zona.containsMouse && !tabla.moving
                texto: {
                    const f = fila.modelData
                    return [f.de.nombre + (f.de.ip && f.de.ip !== f.de.nombre ? " (" + f.de.ip + ")" : "") + (f.de.pais ? ", " + P.nombre(f.de.pais) : ""), "hacia " + f.a.nombre + (f.a.ip && f.a.ip !== f.a.nombre ? " (" + f.a.ip + ")" : "") + (f.a.puerto ? ", puerto " + f.a.puerto : "") + (f.a.pais ? ", " + P.nombre(f.a.pais) : ""),
                        "Riesgo " + F.riesgo(f.riesgo).toLowerCase() + ", " + (f.bloqueado ? "bloqueado" : "permitido") + (f.politica ? " por " + f.politica : ""), f.firma].filter(x => x).join("\n")
                }
            }
        }
        Texto { visible: !tabla.count; width: parent.width; y: Tema.u; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.Wrap; color: Tema.suave
            text: v.busca ? "Nada coincide con «" + v.busca + "»" : v.filtro === "riesgo" ? "Ningún evento sospechoso ni preocupante en este periodo" : v.filtro === "bloqueados" ? "Nada bloqueado en este periodo" : "Sin flujos en la última hora. En la consola, revisá que el registro de flujos incluya todo el tráfico." }
    }
}
