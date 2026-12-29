.pragma library

function numero(n) { return String(Math.round(n || 0)).replace(/\B(?=(\d{3})+(?!\d))/g, ".") }
function corto(n) { return n >= 1e6 ? coma(n / 1e6, 1) + " M" : n >= 1e4 ? coma(n / 1e3, n >= 1e5 ? 0 : 1) + " mil" : numero(n) }
function coma(n, d) { return Number(n).toFixed(d).replace(".", ",") }
function tamano(b) {
    const u = ["B", "KB", "MB", "GB", "TB"]
    let i = 0
    while (b >= 1000 && i < 4) { b /= 1000; i++ }
    return (i === 0 || b >= 100 ? Math.round(b) : coma(b, b >= 10 ? 1 : 2)) + " " + u[i]
}
function velocidad(bps) {
    const m = (bps || 0) / 1e6
    return m >= 1000 ? coma(m / 1000, 2) + " Gbps" : m >= 100 ? Math.round(m) + " Mbps" : m >= 0.1 ? coma(m, 1) + " Mbps" : Math.round(m * 1000) + " kbps"
}
function hace(s) {
    s = Math.max(0, Math.round(s))
    return s < 60 ? "hace " + s + " s" : s < 3600 ? "hace " + Math.floor(s / 60) + " min" : s < 86400 ? "hace " + Math.floor(s / 3600) + " h" : "hace " + Math.floor(s / 86400) + " d"
}
function dos(n) { return (n < 10 ? "0" : "") + n }
function hora(t, conSegundos) {
    const d = new Date(t * 1000)
    return dos(d.getHours()) + ":" + dos(d.getMinutes()) + (conSegundos ? ":" + dos(d.getSeconds()) : "")
}
function fecha(t) { const d = new Date(t * 1000); return dos(d.getDate()) + "/" + dos(d.getMonth() + 1) }
function momento(t) { return Date.now() / 1000 - t < 72000 && new Date().getDate() === new Date(t * 1000).getDate() ? hora(t, true) : fecha(t) + " " + hora(t) }
function duracion(s) {
    const m = Math.floor(s / 60)
    return m < 1 ? "menos de 1 min" : m < 60 ? m + " min" : m < 1440 ? Math.floor(m / 60) + " h" + (m % 60 ? " " + m % 60 + " min" : "") : Math.floor(m / 1440) + " d"
}
function plural(n, uno, varios) { return numero(n) + " " + (n === 1 ? uno : varios) }
var periodos = [["HOUR", "1 h", "la última hora"], ["DAY", "1 d", "las últimas 24 h"], ["WEEK", "1 sem", "los últimos 7 días"], ["MONTH", "1 mes", "los últimos 30 días"]]
function periodo(p) { for (const x of periodos) if (x[0] === p) return x[2]; return "" }
function riesgo(r) { return r === "high" ? "Preocupante" : r === "medium" ? "Sospechoso" : "Bajo" }
