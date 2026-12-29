import QtQuick

// Pide los datos cada tantos segundos. Los widgets comparten la lectura: la consola recibe una sola consulta.
Item {
    id: lector
    property string periodo: "DAY"
    property bool rapido: false            // con los flujos a la vista se lee cada 10 segundos
    property var datos: ({})
    property var falla: null
    property bool ocupado: false
    property double ahora: Date.now() / 1000
    property double pedidoEn: 0
    property string mensaje
    readonly property int cada: rapido ? 10 : datos.config ? datos.config.intervalo : 30
    readonly property bool hay: (datos.leido || 0) > 0
    // Sin una lectura reciente no se afirma que todo está bien.
    readonly property bool viejo: !hay || ahora - datos.leido > Math.max(90, cada * 4)
    readonly property string nivel: viejo ? "" : datos.nivel || "normal"

    Orden { id: orden }

    function pedir(forzar) {
        if (ocupado) return
        const partes = ["leer", "--periodo", periodo, "--max", String(cada)]
        if (forzar) partes.push("--forzar")
        ocupado = true
        pedidoEn = Date.now() / 1000
        const cual = periodo
        orden.correr(partes, 90, (d, error) => {
            ocupado = false
            ahora = Date.now() / 1000
            if (cual !== periodo) { pedir(false); return }
            if (!d) { falla = { clase: "programa", mensaje: error }; return }
            falla = d.falla
            datos = d
        })
    }
    onPeriodoChanged: if (pedidoEn) pedir(false)
    onRapidoChanged: if (rapido && pedidoEn) pedir(false)
    Component.onCompleted: pedir(false)

    function decir(t) { mensaje = t; olvido.restart() }
    function accion(partes, limite) { orden.correr(partes, limite || 60, (d, error) => { decir(d ? d.mensaje || "" : error); pedir(true) }) }
    function ponerClave() { accion(["clave"], 900) }
    function confiar() { accion(["confiar"]) }
    function configurar(cambios, texto) { orden.correr(["configurar", JSON.stringify(cambios)], 20, (d, error) => { decir(d ? texto || "" : error); pedir(false) }) }
    function ignorar(ip) { configurar({ ignorar: ((datos.config || {}).ignorar || []).concat([ip]) }, "Ya no se avisa por " + ip + ". Se cambia en la configuración.") }

    Timer { id: olvido; interval: 7000; onTriggered: lector.mensaje = "" }
    Timer {
        interval: 1000; running: true; repeat: true
        onTriggered: {
            lector.ahora = Date.now() / 1000
            const c = lector.falla ? lector.falla.clase : ""
            // Con un problema que necesita a la persona no se insiste a cada rato.
            const pausa = c === "clave" || c === "espera" || c === "rechazo" || c === "certificado" || c === "host" ? 60 : lector.cada
            if (!lector.ocupado && lector.ahora - lector.pedidoEn >= pausa) lector.pedir(false)
        }
    }
}
