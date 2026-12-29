import QtQuick
import org.kde.plasma.plasma5support as P5Support

// Ejecuta el lector de datos y entrega su respuesta ya interpretada.
P5Support.DataSource {
    id: d
    engine: "executable"
    readonly property string programa: decodeURIComponent(Qt.resolvedUrl("../code/unifi_soc.py").toString().replace(/^file:\/\//, ""))
    property var esperan: ({})
    function comillas(t) { return "'" + String(t).replace(/'/g, "'\\''") + "'" }
    // partes: ["leer", "--periodo", "DAY"]. Cada parte viaja entre comillas: nada de lo que llega de la red se ejecuta.
    function correr(partes, limite, listo) {
        const o = "timeout " + limite + " python3 -I " + comillas(programa) + " " + partes.map(comillas).join(" ")
        if (esperan[o]) return false
        esperan[o] = listo || (() => {})
        connectSource(o)
        return true
    }
    onNewData: (o, r) => {
        disconnectSource(o)
        const listo = esperan[o]
        delete esperan[o]
        if (!listo) return
        let d2 = null
        try { d2 = JSON.parse(r.stdout) } catch (e) { }
        const error = String(r.stderr || "").trim().split("\n").pop()
        listo(d2, r["exit code"] === 124 ? "La consola tardó demasiado en responder." : /python3.*(not found|no encontrad)/.test(error) ? "Falta Python 3." : error || "El lector de datos no respondió.")
    }
}
