import QtQuick
import org.kde.kirigami as Kirigami
import "Formato.js" as F

// El panel completo. Se adapta desde el tamaño de una tarjeta hasta pantalla completa.
Item {
    id: p
    property var lector
    property string vista: "ataques"
    property string filtro: "todos"
    property bool animar: true
    property bool fijable: false
    property bool fijo: false
    property bool conCifras: true
    signal configurar()
    signal fijar(bool si)
    readonly property var d: lector.datos
    readonly property var r: d.resumen || {}
    readonly property bool angosto: width < Tema.u * 32
    readonly property bool flujosALaVista: visible && vista === "flujos"
    readonly property string clase: lector.falla ? lector.falla.clase : ""
    readonly property bool sinDatos: !lector.hay
    readonly property var ataques: d.ataques || []

    readonly property string titular: {
        if (clase && lector.viejo) return ({ clave: "Falta la API Key", host: "Falta la dirección de la consola", rechazo: "API Key rechazada", certificado: "El certificado cambió", red: "Sin conexión con la consola", permiso: "La API Key no tiene permiso", espera: "En espera" })[clase] || "No se pudieron leer los datos"
        if (!lector.hay) return "Conectando con la consola"
        if (lector.viejo) return "Datos desactualizados"
        return { preocupante: "Intrusión preocupante", ataque: "Ataque prolongado", sospechoso: "Actividad sospechosa", normal: "Sin intrusiones" }[lector.nivel] || ""
    }
    readonly property string bajada: {
        if (clase === "clave" && lector.viejo) return "Todavía no se leyó nada de " + (lector.datos.config || {}).host + "."
        if (clase === "host" && lector.viejo) return "Es la IP con la que entrás a UniFi desde el navegador."
        if (clase && lector.viejo) return lector.falla.mensaje
        if (!lector.hay) return "La primera lectura puede tardar unos segundos."
        if (lector.nivel === "ataque" && ataques.length) return ataques[0].ip + (ataques.length > 1 ? " y " + F.plural(ataques.length - 1, "origen más insisten", "orígenes más insisten") : " insiste") + ". La consola lo está bloqueando."
        if (lector.nivel === "preocupante" || lector.nivel === "sospechoso") return "Hubo eventos de este nivel en la última hora."
        return F.plural(r.bloqueados, "bloqueo", "bloqueos") + " en " + F.periodo(d.periodo) + "."
    }

    // --- encabezado ---
    Item {
        id: cabeza
        width: parent.width
        height: Math.max(estado.height, botones.height) + (p.angosto ? periodos.height + Tema.aire : 0)
        Row {
            id: estado
            spacing: Tema.aire
            width: parent.width - (p.angosto ? botones.width : botones.width + periodos.width + Tema.aire) - Tema.aire
            Rectangle {
                id: disco
                width: Math.round(Tema.u * 2.1); height: width; radius: width / 2
                color: Qt.alpha(Tema.deNivel(p.lector.nivel), 0.18); border { width: 1.5; color: Tema.deNivel(p.lector.nivel) }
                Kirigami.Icon { anchors.centerIn: parent; width: parent.width * 0.55; height: width; isMask: true; color: Tema.deNivel(p.lector.nivel); source: p.lector.nivel === "normal" ? "security-high" : p.lector.nivel === "" ? "network-disconnect" : p.lector.nivel === "sospechoso" ? "security-medium" : "security-low" }
            }
            Column {
                width: parent.width - disco.width - Tema.aire
                anchors.verticalCenter: disco.verticalCenter
                Texto { width: parent.width; text: p.titular; font { pixelSize: p.angosto ? Math.round(Tema.u * 1.02) : Tema.grande; weight: Font.DemiBold } }
                Texto { width: parent.width; text: p.bajada; color: Tema.suave }
            }
        }
        Segmentos {
            id: periodos
            opciones: F.periodos; valor: p.lector.periodo
            x: p.angosto ? 0 : botones.x - width - Tema.aire
            y: p.angosto ? parent.height - height : (Math.max(estado.height, botones.height) - height) / 2
            onElegido: v => p.lector.periodo = v
        }
        Row {
            id: botones
            anchors.right: parent.right; spacing: 4
            y: ((p.angosto ? estado.height : parent.height) - height) / 2
            Boton { icono: "view-refresh"; gira: p.lector.ocupado; ayuda: p.lector.hay ? "Actualizar. Última lectura " + F.hace(p.lector.ahora - p.d.leido) : "Actualizar"; onPulsado: p.lector.pedir(true) }
            Boton { visible: p.fijable; icono: "window-pin"; activo: p.fijo; ayuda: "Mantener abierto"; onPulsado: p.fijar(!p.fijo) }
            Boton { icono: "configure"; ayuda: "Configurar"; onPulsado: p.configurar() }
        }
    }

    // --- cifras ---
    Flow {
        id: cifras
        visible: p.conCifras && p.lector.hay && p.height > Tema.u * (p.angosto ? 24 : 20)
        y: cabeza.height + Tema.aire
        width: parent.width; height: visible ? implicitHeight : 0
        spacing: Tema.aire
        readonly property var lista: [["Bloqueos", F.numero(p.r.bloqueados), ""], ["Sospechosos", F.numero(p.r.sospechosos), p.r.sospechosos ? "sospechoso" : ""], ["Preocupantes", F.numero(p.r.preocupantes), p.r.preocupantes ? "preocupante" : ""],
            ["IP atacantes", F.numero(p.d.ipsDistintas), ""], ["Países", F.numero(Object.keys(p.d.paises || {}).length), ""], ["Flujos totales", p.r.total === null || p.r.total === undefined ? "Sin dato" : F.numero(p.r.total), ""]]
        readonly property int porFila: width > Tema.u * 34 ? 6 : 3
        Repeater {
            model: cifras.lista
            Item {
                required property var modelData
                width: (cifras.width - (cifras.porFila - 1) * cifras.spacing) / cifras.porFila - 0.01
                height: Math.round(Tema.grande * 1.35 + Tema.chica * 1.5)
                Rectangle { width: 2; height: parent.height - 4; y: 2; radius: 1; color: parent.modelData[2] ? Tema.deNivel(parent.modelData[2]) : Tema.borde }
                Texto { id: valor; x: 10; width: parent.width - 10; text: parent.modelData[1]; font { pixelSize: Tema.grande; weight: Font.DemiBold } }
                Texto { x: 10; y: Math.round(Tema.grande * 1.3); width: parent.width - 10; text: parent.modelData[0]; font.pixelSize: Tema.chica; color: Tema.suave }
            }
        }
    }

    Segmentos {
        id: solapas
        visible: p.lector.hay
        y: cifras.y + (cifras.visible ? cifras.height + Tema.aire : 0)
        width: p.angosto ? parent.width : implicitWidth
        repartido: p.angosto
        opciones: [["ataques", "Ataques"], ["flujos", "Flujos"], ["actividad", "Actividad"], ["alertas", "Alertas", p.ataques.length]]
        valor: p.vista
        onElegido: v => p.vista = v
    }
    Texto {
        visible: !p.angosto && p.lector.hay
        anchors { right: parent.right; left: solapas.right; leftMargin: Tema.aire; verticalCenter: solapas.verticalCenter }
        horizontalAlignment: Text.AlignRight; font.pixelSize: Tema.chica; color: Tema.tenue
        text: p.d.demo ? "Demostración con datos inventados" : ((p.d.info || {}).sitio ? "Sitio " + p.d.info.sitio + ", UniFi Network " + p.d.info.version + ". " : "") + "Leído " + F.hace(p.lector.ahora - (p.d.leido || 0))
    }

    // --- contenido ---
    Item {
        id: cuerpo
        visible: p.lector.hay
        anchors { fill: parent; topMargin: solapas.y + solapas.height + Tema.aire }
        Ataques { id: va; anchors.fill: parent; visible: p.vista === "ataques"; d: p.d; ahora: p.lector.ahora; animar: p.animar; onCopiar: ip => p.copiar(ip); onIgnorar: ip => p.lector.ignorar(ip) }
        Loader { anchors.fill: parent; active: p.vista === "flujos"; sourceComponent: Flujos { todos: p.d.flujos || []; bloqueos: p.d.bloqueos || []; riesgos: p.d.riesgos || []; filtro: p.filtro; onFiltrar: f => p.filtro = f } }
        Loader { anchors.fill: parent; active: p.vista === "actividad"; sourceComponent: Actividad { d: p.d } }
        Loader { anchors.fill: parent; active: p.vista === "alertas"; sourceComponent: Alertas { d: p.d; ahora: p.lector.ahora; onConfigurar: p.configurar(); onElegir: c => { va.elegido = c; va.lista = "ips"; p.vista = "ataques" } } }
    }

    // --- sin datos todavía ---
    Column {
        visible: !p.lector.hay && !!p.clase
        anchors.centerIn: parent
        width: Math.min(parent.width - 2 * Tema.u, Tema.u * 24)
        spacing: Tema.u * 0.8
        Texto { width: parent.width; wrapMode: Text.Wrap; horizontalAlignment: Text.AlignHCenter; color: Tema.suave
            text: ({ host: "Abrí la configuración y escribí la dirección de tu consola UniFi, por ejemplo 10.20.30.1.", clave: "Creala en la consola: Network, Integrations, Create New API Key. Después pegala acá.", rechazo: "Creá una API Key nueva en la consola y cargala acá.",
                certificado: "Si reinstalaste la consola o renovaste su certificado, podés aceptarlo. Si no hiciste ningún cambio, revisá la red antes de seguir." })[p.clase] || "Se reintenta solo cada unos segundos." }
        Row {
            anchors.horizontalCenter: parent.horizontalCenter; spacing: Tema.aire
            Boton { visible: ["clave", "rechazo", "permiso"].indexOf(p.clase) >= 0; fuerte: true; texto: "Ingresar API Key"; onPulsado: p.lector.ponerClave() }
            Boton { visible: p.clase === "certificado"; fuerte: true; texto: "Aceptar certificado"; onPulsado: p.lector.confiar() }
            Boton { visible: p.clase === "host"; fuerte: true; texto: "Abrir configuración"; onPulsado: p.configurar() }
            Boton { visible: ["host", "clave"].indexOf(p.clase) < 0; texto: "Reintentar"; onPulsado: p.lector.pedir(true) }
            Boton { visible: ["host", "clave"].indexOf(p.clase) >= 0; texto: "Ver demostración"; onPulsado: p.lector.configurar({ demo: true }) }
        }
    }

    // --- avisos breves ---
    Rectangle {
        readonly property string t: p.lector.mensaje || (p.clase && p.lector.hay ? p.lector.falla.mensaje : "")
        visible: !!t && (p.lector.hay || !!p.lector.mensaje)
        anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 8 }
        width: Math.min(parent.width - 16, linea.implicitWidth + arreglo.width + 28); height: Math.max(linea.implicitHeight + 14, arreglo.visible ? arreglo.height + 8 : 0)
        radius: Tema.radio; color: Tema.alzado; border { width: 1; color: p.lector.mensaje ? Tema.acento : Tema.aviso }
        Texto { id: linea; x: 12; anchors.verticalCenter: parent.verticalCenter; width: Math.min(implicitWidth, p.width - arreglo.width - 44); text: parent.t; wrapMode: Text.Wrap }
        Boton { id: arreglo; visible: !p.lector.mensaje && ["clave", "rechazo", "certificado"].indexOf(p.clase) >= 0; width: visible ? implicitWidth : 0; anchors { right: parent.right; rightMargin: 6; verticalCenter: parent.verticalCenter } texto: p.clase === "certificado" ? "Aceptar" : "Cambiar API Key"; onPulsado: p.clase === "certificado" ? p.lector.confiar() : p.lector.ponerClave() }
    }
    TextEdit { id: porta; visible: false }
    function copiar(ip) { porta.text = ip; porta.selectAll(); porta.copy(); lector.decir("Se copió " + ip) }
}
