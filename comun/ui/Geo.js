.pragma library
.import "Paises.js" as P

// Contornos como listas de puntos, para saber qué país está bajo el puntero. Se arman una sola vez.
var formas = null
function preparar() {
    if (formas) return
    formas = []
    for (const c in P.paises) {
        for (const parte of P.paises[c][3].split("M")) {
            if (!parte) continue
            const pts = parte.replace("Z", "").split("L").map(x => x.split(" ").map(Number))
            let a = 1e9, b = 1e9, d = -1e9, e = -1e9
            for (const p of pts) { a = Math.min(a, p[0]); d = Math.max(d, p[0]); b = Math.min(b, p[1]); e = Math.max(e, p[1]) }
            formas.push([c, a, b, d, e, pts])
        }
    }
}
function dentro(pts, x, y) {
    let r = false
    for (let i = 0, j = pts.length - 1; i < pts.length; j = i++) {
        const a = pts[i], b = pts[j]
        if ((a[1] > y) !== (b[1] > y) && x < (b[0] - a[0]) * (y - a[1]) / (b[1] - a[1]) + a[0]) r = !r
    }
    return r
}
function buscar(x, y) {
    preparar()
    for (const f of formas) if (x >= f[1] && x <= f[3] && y >= f[2] && y <= f[4] && dentro(f[5], x, y)) return f[0]
    return ""
}
function centro(c) { return P.paises[c] ? [P.paises[c][1], P.paises[c][2]] : null }
