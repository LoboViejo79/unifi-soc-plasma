pragma Singleton
import QtQuick
import org.kde.kirigami as Kirigami

// Colores y medidas de todo el widget. Con `plasma` en verdadero toma los colores del tema de Plasma.
Item {
    property bool plasma: false
    property real escala: 1
    Kirigami.Theme.inherit: false
    Kirigami.Theme.colorSet: Kirigami.Theme.Window

    function mezcla(a, b, f) { return Qt.rgba(a.r + (b.r - a.r) * f, a.g + (b.g - a.g) * f, a.b + (b.b - a.b) * f, 1) }

    readonly property color fondo: plasma ? Kirigami.Theme.backgroundColor : "#0e1825"
    readonly property color texto: plasma ? Kirigami.Theme.textColor : "#e9eff6"
    readonly property color plano: mezcla(fondo, texto, 0.045)
    readonly property color alzado: mezcla(fondo, texto, 0.10)
    readonly property color borde: mezcla(fondo, texto, 0.14)
    readonly property color suave: mezcla(fondo, texto, 0.68)
    readonly property color tenue: mezcla(fondo, texto, 0.46)
    readonly property color tierra: mezcla(fondo, texto, 0.10)

    // Series del gráfico de internet
    readonly property color bajada: "#338ced"
    readonly property color subida: "#00a888"
    readonly property color acento: "#4b9cf5"
    // Estados: nunca se usan para otra cosa, y siempre van con un texto o un dibujo
    readonly property color bien: "#2fb457"
    readonly property color aviso: "#fbb315"
    readonly property color serio: "#f18a59"
    readonly property color critico: "#ee5253"

    readonly property int u: Math.round(Kirigami.Units.gridUnit * escala)
    readonly property int chica: Math.max(9, Math.round(u * 0.61))
    readonly property int normal: Math.max(10, Math.round(u * 0.72))
    readonly property int media: Math.round(u * 0.86)
    readonly property int grande: Math.round(u * 1.2)
    readonly property int aire: Math.round(u * 0.5)
    readonly property int radio: 6

    function deNivel(n) { return n === "preocupante" ? critico : n === "ataque" ? serio : n === "sospechoso" ? aviso : n === "normal" ? bien : tenue }
    function deRiesgo(r) { return r === "high" ? critico : r === "medium" ? aviso : bien }
    // Intensidad en escala logarítmica: un país con 3 intentos se distingue de otro con 3.000.
    function intensidad(n, tope) { return n > 0 ? Math.pow(Math.log(n + 1) / Math.log(Math.max(tope, 2) + 1), 2.2) : 0 }
    function rampa(color, f) { return f > 0 ? mezcla(tierra, color, 0.2 + 0.8 * f) : tierra }
}
