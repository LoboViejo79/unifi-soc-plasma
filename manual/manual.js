// Mejora el manual: copiar comandos, pestañas, armador del comando, simulador de alertas y buscador. Sin esto también se lee completo.
"use strict"
const $ = (s, d = document) => d.querySelector(s), $$ = (s, d = document) => [...d.querySelectorAll(s)]

for (const pre of $$("pre")) {
  const b = document.createElement("button")
  b.type = "button"; b.textContent = "Copiar"
  b.addEventListener("click", async () => {
    try { await navigator.clipboard.writeText($("code", pre).textContent); b.textContent = "Copiado" }
    catch { getSelection().selectAllChildren($("code", pre)); b.textContent = "Seleccionado" }   // sin permiso para copiar: queda elegido para Ctrl+C
    setTimeout(() => b.textContent = "Copiar", 1800)
  })
  pre.append(b)
}

$$(".fichas").forEach((caja, n) => {
  const hojas = $$(":scope > section", caja), barra = document.createElement("div")
  barra.className = "pestanas"; barra.setAttribute("role", "tablist"); barra.setAttribute("aria-label", caja.dataset.fichas)
  const botones = hojas.map((h, i) => {
    const b = document.createElement("button")
    Object.assign(b, { type: "button", id: `p${n}-${i}`, textContent: h.dataset.ficha }); b.setAttribute("role", "tab"); b.setAttribute("aria-controls", h.id = `h${n}-${i}`)
    h.setAttribute("role", "tabpanel"); h.setAttribute("aria-labelledby", b.id)
    b.addEventListener("click", () => ver(i))
    b.addEventListener("keydown", e => {
      const d = { ArrowRight: 1, ArrowLeft: -1 }[e.key]
      if (d) { const j = (i + d + hojas.length) % hojas.length; ver(j); botones[j].focus(); e.preventDefault() }
    })
    return b
  })
  const ver = i => { hojas.forEach((h, j) => h.hidden = j !== i); botones.forEach((b, j) => { b.setAttribute("aria-selected", j === i); b.tabIndex = j === i ? 0 : -1 }) }
  barra.append(...botones); caja.prepend(barra); ver(0)
})

const armador = $("#armador"), consola = $("#consola")
function armar() {
  const op = $$("input[type=checkbox]:checked", armador).map(x => x.value), t = consola.value.trim().replace(/^https?:\/\//i, "").split("/")[0]
  const bien = !t || /^[A-Za-z0-9._-]+(:\d{1,5})?$/.test(t)
  consola.setAttribute("aria-invalid", !bien)
  const partes = op.includes("--en-cada-barra") ? op.filter(x => x !== "--agregar") : op
  $("#orden").textContent = ["bash instalar.sh", ...partes, ...(t && bien ? ["--consola " + t] : [])].join(" ")
}
armador.addEventListener("input", armar); armar()

const pasos = $$("#pasos li")
function paso(li) { pasos.forEach(x => x.classList.toggle("activo", x === li)); $$("#pasos [data-zona]").forEach(z => z.classList.toggle("ahora", z.dataset.zona === li.dataset.marca)) }
pasos.forEach(li => { li.tabIndex = 0; for (const e of ["click", "focus", "mouseenter"]) li.addEventListener(e, () => paso(li)) })
paso(pasos[0])

const riesgo = $("#riesgo"), intentos = $("#intentos"), minutos = $("#minutos"), veredicto = $("#veredicto")
function juzgar() {
  const n = +intentos.value, m = +minutos.value, insiste = n >= 10 && m >= 10
  $("[for=intentos]").textContent = n; $("[for=minutos]").textContent = m
  const [clase, texto] = riesgo.value === "preocupante" ? ["grave", "Avisa como evento preocupante, con prioridad alta" + (insiste ? ". También como ataque prolongado." : ", aunque sea un solo intento.")]
    : riesgo.value === "sospechoso" ? ["medio", "Avisa como evento sospechoso" + (insiste ? ". También como ataque prolongado." : ", aunque sea un solo intento.")]
    : insiste ? ["serio", "Avisa como ataque prolongado: insiste con " + n + " intentos durante " + m + " minutos."]
    : ["bien", "No avisa. " + (n < 10 && m < 10 ? "Son pocos intentos en poco tiempo." : n < 10 ? "Son menos de 10 intentos." : "Es una ráfaga de menos de 10 minutos.") + " La consola lo bloqueó y queda en el historial."]
  veredicto.className = clase; veredicto.textContent = texto
}
for (const x of [riesgo, intentos, minutos]) x.addEventListener("input", juzgar)
juzgar()

const llano = t => t.toLowerCase().normalize("NFD").replace(/[\u0300-\u036f]/g, "")
$("#filtro").addEventListener("input", e => {
  const p = llano(e.target.value).split(/\s+/).filter(Boolean)
  let n = 0
  for (const d of $$("#lista-problemas details")) { d.hidden = !p.every(x => llano(d.textContent).includes(x)); if (!d.hidden) n++ }
  $("#sin-problemas").hidden = n > 0
})

const visor = $("#visor")
for (const i of $$("figure img")) {
  i.tabIndex = 0; i.setAttribute("role", "button")
  const abrir = () => { $("img", visor).src = i.src; $("img", visor).alt = i.alt; visor.showModal() }
  i.addEventListener("click", abrir); i.addEventListener("keydown", e => { if (e.key === "Enter") abrir() })
}
visor.addEventListener("click", e => { if (e.target.tagName !== "IMG") visor.close() })

const enlaces = new Map($$(".cabeza nav a").map(a => [a.hash.slice(1), a]))
const vigia = new IntersectionObserver(vistas => {
  for (const v of vistas) if (v.isIntersecting) enlaces.forEach((a, id) => id === v.target.id ? a.setAttribute("aria-current", "true") : a.removeAttribute("aria-current"))
}, { rootMargin: "-30% 0px -65% 0px" })
$$("main > section").forEach(s => vigia.observe(s))
