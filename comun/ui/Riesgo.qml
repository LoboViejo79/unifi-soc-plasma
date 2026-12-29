import QtQuick

// Los tres guiones de la consola UniFi: uno bajo, dos sospechoso, tres preocupante.
Row {
    id: r
    property string nivel: "low"
    readonly property int cuantos: nivel === "high" ? 3 : nivel === "medium" ? 2 : 1
    spacing: 2
    Repeater { model: 3; Rectangle { required property int index; width: Math.round(Tema.u * 0.42); height: 3; radius: 1; color: index < r.cuantos ? Tema.deRiesgo(r.nivel) : Tema.borde } }
}
