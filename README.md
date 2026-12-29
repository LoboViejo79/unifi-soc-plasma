# SOC UniFi para KDE Plasma 6

Dos widgets que muestran la seguridad de tu red UniFi sin salir de Plasma: uno para la barra de tareas y otro para el escritorio. Ves quién intenta entrar, desde qué país, qué bloqueó tu consola y cuánto consume tu red.

![Los dos widgets en Plasma: el mapa de ataques en el escritorio y el resumen en la barra](capturas/escritorio.png)

> **Todas las capturas y los ejemplos usan datos inventados.** Las direcciones IP públicas son de los bloques reservados para documentación, los dominios son los de ejemplo, y los equipos «-Demo», la red `10.20.30.0/24` y el país no pertenecen a nadie.

## Contenido

- [Objetivo](#objetivo)
- [Requisitos](#requisitos)
- [Instalación](#instalación)
- [Crear la API Key](#crear-la-api-key)
- [Conectar el widget](#conectar-el-widget)
- [Funciones](#funciones)
- [Alertas](#alertas)
- [Configuración](#configuración)
- [Cómo funciona](#cómo-funciona)
- [Privacidad y seguridad](#privacidad-y-seguridad)
- [Problemas frecuentes](#problemas-frecuentes)
- [Actualizar y desinstalar](#actualizar-y-desinstalar)
- [Colaborar](#colaborar)
- [Licencia y créditos](#licencia-y-créditos)

## Objetivo

**Que te enteres de lo que amenaza a tu red sin tener que vigilar la consola.**

Una red conectada a internet recibe miles de intentos de intrusión por día. La consola UniFi los bloquea sola, pero para verlos hay que entrar a su página, y ahí un ataque serio queda mezclado con el ruido de siempre. Este proyecto resuelve tres cosas:

1. **Ver el estado de un vistazo.** Un escudo de color en la barra de tareas dice si está todo tranquilo.
2. **Entender qué pasa.** Un mapa interactivo, listas y gráficos muestran el origen de cada ataque, los puertos que buscan y qué regla los frenó, al estilo de un centro de operaciones de seguridad (SOC).
3. **Avisar sólo cuando importa.** Llega una notificación ante un evento sospechoso, uno preocupante o alguien que insiste. El resto queda registrado, en silencio.

El widget **sólo mira**: no cambia reglas, no bloquea direcciones y no reemplaza a la protección de tu consola.

## Requisitos

- **KDE Plasma 6** en Wayland, en cualquier distribución.
- **Una consola UniFi con la aplicación Network 9.0 o más nueva**: Cloud Gateway, Dream Machine o similar. La API Key existe desde esa versión.
- **Estar en la misma red que la consola**, o llegar a ella por VPN.
- **Python 3.9 o más nuevo** y cuatro programas que casi siempre vienen con KDE:

| Programa | Para qué se usa |
|---|---|
| `kpackagetool6` | Instala los widgets |
| `kdialog` | Pide la API Key en una ventana |
| `secret-tool` | Guarda la API Key cifrada en el llavero |
| `notify-send` | Muestra las alertas |

**Estado de las pruebas.** Está probado en Fedora 45 con Plasma 6.8.4 en Wayland y UniFi Network 11.1.65. En otras distribuciones y versiones debería funcionar, pero no se probó. Si algo falla, abrí un *issue* e indicá qué versión de UniFi Network usás.

## Instalación

### 1. Instalá los programas que usa

Si ya los tenés, el comando no cambia nada.

| Distribución | Comando |
|---|---|
| Fedora | `sudo dnf install python3 kf6-kpackage kdialog libsecret libnotify` |
| Arch, Manjaro, EndeavourOS | `sudo pacman -S --needed python kpackage kdialog libsecret libnotify` |
| Debian 13, Kubuntu, KDE neon | `sudo apt install python3 kpackagetool6 kdialog libsecret-tools libnotify-bin` |
| openSUSE | `sudo zypper install python3 kf6-kpackage kdialog secret-tool libnotify-tools` |
| Otra | Los paquetes que traigan los programas de la tabla anterior |

### 2. Descargá el proyecto

En esta página, presioná **Code**, **Download ZIP**, y descomprimilo. También podés clonarlo con `git clone`.

### 3. Ejecutá el instalador

Abrí una terminal en la carpeta del proyecto. Usá tu usuario, **sin `sudo`**:

```bash
bash instalar.sh --agregar
```

El instalador comprueba los requisitos, instala los dos widgets, y pone uno en la barra de tareas y otro en el escritorio. Antes de tocar tus paneles guarda una copia de su disposición.

¿Querés verlo antes de conectarlo? Así arranca con datos inventados:

```bash
bash instalar.sh --agregar --demo
```

### 4. Conectalo a tu consola

Seguí con [Crear la API Key](#crear-la-api-key) y [Conectar el widget](#conectar-el-widget).

### Opciones del instalador

| Opción | Efecto |
|---|---|
| *(ninguna)* | Instala los dos; los ponés vos donde quieras |
| `--agregar` | Además los pone en la barra y en el escritorio |
| `--en-cada-barra` | Como `--agregar`, en todas las barras que tengan bandeja del sistema. Sirve con varias pantallas |
| `--solo-barra` | Instala sólo el widget de la barra |
| `--solo-escritorio` | Instala sólo el widget del escritorio |
| `--consola 10.20.30.1` | Guarda la dirección de tu consola. Poné la tuya |
| `--demo` | Muestra datos inventados |
| `--reiniciar` | Reinicia Plasma al terminar. Hace falta al actualizar |
| `--ayuda` | Muestra estas opciones |

### Otras formas de instalarlo

- **Sin la terminal.** Clic derecho en el escritorio, **Agregar elementos gráficos**, y elegí instalar desde un archivo local. Los dos archivos `.plasmoid` están en la carpeta `paquetes/`.
- **Ponerlos a mano.** Una vez instalados, clic derecho en el escritorio o en la barra, **Agregar elementos gráficos**, y buscá «SOC UniFi».

## Crear la API Key

La API Key es la clave con la que el widget lee tu consola. Se crea una sola vez.

1. **Entrá a tu consola** desde el navegador: `https://` seguido de su dirección local, por ejemplo `https://10.20.30.1`. Usá una cuenta de administrador. Es normal que el navegador advierta sobre el certificado: la consola usa uno propio.

   ¿No sabés la dirección? Casi siempre es la puerta de enlace de tu red. Ejecutá `ip route` y buscá la que sigue a «default via».

2. **Abrí la aplicación Network** y, en el menú, entrá en **Integrations**.
3. Presioná **Create New API Key**.
4. **Completá el formulario:**

   | Campo | Qué poner |
   |---|---|
   | Name | `Widget_KDE`, o el nombre que prefieras. Sirve para reconocerla |
   | Description | Por ejemplo, `Widget de seguridad para KDE` |
   | Expiry | `Never Expires` para no renovarla. Si elegís un plazo, al vencer vas a tener que crear otra |

5. Presioná **Create**.
6. **Copiá la clave en ese momento.** La consola la muestra una sola vez. Si la perdés, borrala de la lista y creá otra.

> **Cuidá la API Key como una contraseña de administrador.** El widget sólo la usa para leer, pero la API de UniFi también permite hacer cambios con ella. No la pegues en un chat, en una captura ni en un *issue*. Si creés que alguien la vio, borrala en **Integrations**: deja de funcionar en el momento.

## Conectar el widget

![Sección Conexión de la configuración del widget](capturas/configuracion.png)

1. Abrí la configuración: clic en el botón de ajustes del panel, o clic derecho en el widget y **Configurar SOC UniFi**.
2. En **Consola UniFi**, escribí la dirección de tu consola.
3. Presioná **Ingresar…** y pegá la API Key en la ventana que se abre. El widget la prueba y la guarda.
4. Cuando veas «Conexión correcta», presioná **Aceptar**.
5. Si estabas viendo la demostración, destildala.

Lo hacés una sola vez: los dos widgets comparten la conexión.

**Para cambiar la clave** más adelante, entrá al mismo lugar y presioná **Cambiar…**. El widget prueba la nueva antes de reemplazar la anterior.

## Funciones

### El widget de la barra de tareas

![Resumen en la barra: escudo, cantidad de bloqueos y estado](capturas/barra.png)

El color del escudo resume la última hora:

| Color | Significado |
|---|---|
| Verde | Sin intrusiones. La consola puede estar bloqueando intentos comunes |
| Amarillo | Hubo un evento sospechoso |
| Naranja | Hay un ataque prolongado en curso |
| Rojo | Hubo un evento preocupante |
| Gris | No hay datos recientes. El widget no afirma que todo esté bien |

- **Al lado del escudo** va la cantidad de bloqueos, la velocidad de internet o ambas, según elijas. Si pasa algo, el segundo renglón lo dice.
- **Al pasar el mouse** aparece un resumen: bloqueos, direcciones atacantes, quiénes insisten y la velocidad de bajada y subida.
- **Un clic** abre el panel completo. El **alfiler** lo mantiene abierto mientras usás otras ventanas.
- **Se adapta** a barras horizontales, verticales y muy finas.

### El encabezado y las cifras

El widget del escritorio y el panel de la barra muestran lo mismo. Arriba están:

- **El estado**, en palabras, con la dirección que más insiste si hay un ataque.
- **El periodo**: 1 hora, 1 día, 1 semana o 1 mes. Vale para todas las vistas.
- **Los botones** para actualizar en el momento y para abrir la configuración.

| Cifra | Qué cuenta |
|---|---|
| Bloqueos | Conexiones que la consola frenó en el periodo |
| Sospechosos | Eventos que la consola clasificó con riesgo medio |
| Preocupantes | Eventos que la consola clasificó con riesgo alto |
| IP atacantes | Direcciones distintas que intentaron entrar |
| Países | Países de donde vienen esas direcciones |
| Flujos totales | Todas las conexiones, permitidas y bloqueadas |

### Ataques

![Vista Ataques: mapa, línea de tiempo y lista de direcciones](capturas/ataques.png)

**El mapa interactivo.** Cuanto más intenso es el color de un país, más ataques bloqueados vienen de ahí. Los arcos van de cada país atacante a tu red, y son naranjas cuando alguien insiste. Si llega un ataque nuevo, un punto recorre su arco.

| Acción | Resultado |
|---|---|
| Rueda del mouse, o los botones del mapa | Acerca y aleja |
| Arrastrar | Mueve el mapa |
| Pasar el mouse por un país | Muestra bloqueos, direcciones IP y cuándo fue el último |
| Un clic en un país | Muestra sólo sus direcciones en la lista |
| Doble clic en un país | Lo acerca |
| **Ataques** o **Tráfico**, arriba | Cambia entre ataques bloqueados y todas las conexiones por país |
| Flechas, `+`, `-` y `Esc` | Mueven, acercan, alejan y quitan el filtro |

**La línea de tiempo.** Muestra los bloqueos a lo largo del periodo. Un punto amarillo marca los momentos con eventos sospechosos o preocupantes. Pasando el mouse ves la cantidad de cada tramo.

**Las listas.** Ordenan los ataques de tres maneras:

- **IP**: cada dirección, con su país, los servicios que buscó y hace cuánto fue el último intento. La marca **Insiste** señala un ataque prolongado.
- **Países**: el total de cada uno. Un clic muestra sus direcciones.
- **Puertos**: los diez más buscados.

**El detalle de una dirección.** Un clic en una IP lo abre:

![Detalle de una dirección IP atacante, con sus datos y tres botones](capturas/detalle-ip.png)

| Dato o botón | Qué es |
|---|---|
| Bloqueos | Cuántas veces la frenó la consola, y cuántos intentos juntan esos bloqueos |
| Puertos | Qué puertos probó |
| Primer y último intento | Desde cuándo y hasta cuándo |
| Bloqueado por | La regla de la consola que la frenó |
| **Copiar IP** | La copia, por ejemplo para crear una regla en la consola |
| **Ver reputación** | Abre AbuseIPDB en el navegador, donde otras personas denuncian direcciones |
| **No alertar** | Deja de avisar por esa dirección. La consola la sigue bloqueando |

Los intentos pueden ser más que los bloqueos: la consola junta en un solo registro los que llegan seguidos.

### Flujos

![Vista Flujos: tabla de conexiones](capturas/flujos.png)

Es la lista de conexiones de tu red, con tres filtros:

- **Todos, en vivo**: la última hora, permitido y bloqueado. Mientras la tenés abierta, se actualiza cada 10 segundos.
- **Bloqueados**: lo que la consola frenó en el periodo elegido, hasta los 300 más recientes.
- **Sospechosos y preocupantes**: sólo lo que tiene riesgo medio o alto.

El **buscador** encuentra por IP, nombre de equipo, puerto, servicio, aplicación, regla o país.

| Columna | Contenido |
|---|---|
| Hora | Cuándo ocurrió |
| Riesgo | Una marca es bajo, dos es sospechoso y tres es preocupante |
| Origen y Destino | El equipo, dominio o dirección de cada punta, con la bandera del país |
| Servicio | El protocolo o el puerto: SSH, HTTPS, DNS y otros |
| Aplicación | La que identificó la consola |
| Política | La regla que actuó, o la amenaza detectada |
| Datos | Cuánto se transfirió |
| Salida | Por qué conexión a internet salió |
| Acción | Permitido o bloqueado |

En tamaños chicos se ocultan las columnas menos importantes. Pasando el mouse por un renglón ves todos los datos.

### Actividad

![Vista Actividad: gráfico de internet y consumo por aplicación, destino y equipo](capturas/actividad.png)

- **Internet**: la bajada y la subida a lo largo del periodo, en Mbps. Pasando el mouse ves los valores de cada momento.
- **Aplicaciones**: cuánto consumió cada una y qué equipo la usó más.
- **Destinos**: los sitios con más conexiones.
- **Equipos**: los que más conexiones hicieron.

### Vista Alertas

![Vista Alertas: un ataque prolongado en curso y la regla que lo define](capturas/alertas.png)

Arriba están los ataques prolongados que ocurren ahora; un clic te lleva a las direcciones de ese país. Abajo quedan las últimas alertas que se mandaron, con su fecha.

### Tamaño

![El widget en tamaño chico](capturas/chico.png)

Los dos se adaptan al tamaño que les des, desde un cuadro chico hasta pantalla completa. En tamaños chicos queda lo esencial. Para cambiar el del escritorio, mantené presionado el botón del mouse sobre el widget y arrastrá un borde. El panel de la barra se ajusta desde sus bordes.

### Demostración

Con **Demostración** activada, el widget muestra una red inventada y no se conecta a nada. Sirve para probarlo sin consola, o para hacer capturas sin mostrar tu red.

## Alertas

Llega una notificación sólo en estos casos:

| Alerta | Cuándo |
|---|---|
| **Preocupante** | La consola clasificó un evento con riesgo alto. Se muestra con prioridad máxima |
| **Sospechoso** | La consola clasificó un evento con riesgo medio |
| **Ataque prolongado** | Un mismo origen insiste: 10 intentos o más, sostenidos durante al menos 10 minutos, dentro de la última hora |

También cuenta como ataque prolongado que tres o más direcciones de una misma red se turnen, con el doble de intentos.

La alerta de un evento dice de dónde viene, contra qué equipo y puerto, qué detectó la consola y si lo bloqueó. **Si la consola lo permitió, lo aclara**, porque conviene revisarlo. La de un ataque prolongado dice cuántos intentos hubo, durante cuánto tiempo y contra qué servicios.

Para no llenarte de avisos:

- El bloqueo de riesgo bajo nunca genera avisos sueltos.
- La misma alerta no se repite durante 2 horas, salvo que los intentos se tripliquen.
- Si llegan muchas juntas, ves las tres más graves y un resumen del resto.
- La primera vez que lo conectás no avisa sobre lo que ya pasó.

Todos estos valores se cambian en la configuración.

## Configuración

Clic derecho en el widget, **Configurar SOC UniFi**. Conexión y Alertas valen para los dos widgets; Aspecto se elige en cada uno.

### Conexión

| Opción | Para qué sirve | De fábrica |
|---|---|---|
| Consola UniFi | La dirección de tu consola | |
| API Key | Ingresarla, cambiarla o borrarla | |
| Probar conexión | Comprueba la dirección, la clave y los permisos | |
| Actualizar cada | De 10 segundos a 5 minutos | 30 segundos |
| Sitio | Cuál leer, si tu consola maneja varios | `default` |
| País de tu red | El punto de llegada en el mapa, con dos letras | Automático |
| Guardar historial | Cuántos días de bloqueos se guardan en tu equipo, de 1 a 90 | 30 días |
| Borrar historial local | Lo vacía; se vuelve a completar desde la consola | |
| Demostración | Muestra datos inventados, sin conectarse | Apagada |

### Alertas

![Sección Alertas de la configuración](capturas/configuracion-alertas.png)

| Opción | Para qué sirve | De fábrica |
|---|---|---|
| Avisar ante | Activa o apaga cada tipo de alerta por separado | Los tres |
| Intentos, como mínimo | Cuántos hacen falta para un ataque prolongado, de 3 a 1000 | 10 |
| Sostenido al menos | Cuánto tiempo tiene que durar | 10 min |
| Dentro de los últimos | La ventana en la que se cuenta | 60 min |
| Sumar las IP de una misma red | Detecta a varias direcciones que se turnan | Sí |
| No repetir la misma alerta por | El silencio después de avisar | 120 min |
| Direcciones IP sin alertas | Por cuáles no avisar nunca, una por renglón | Ninguna |
| Probar alerta | Manda una de ejemplo | |

### Aspecto

| Opción | Para qué sirve | De fábrica |
|---|---|---|
| En la barra mostrar | Bloqueos, velocidad de internet o ambos | Ambos |
| Tamaño del texto | De 70 % a 160 % | 100 % |
| Opacidad en el escritorio | De 30 % a 100 % | 96 % |
| Usar los colores del tema de Plasma | Reemplaza el fondo oscuro propio | No |
| Mostrar la fila de cifras | La fila de totales, arriba | Sí |
| Animar los ataques nuevos en el mapa | El punto que recorre los arcos | Sí |

## Cómo funciona

- **Una sola lectura para los dos.** Un programa en Python consulta la consola y los dos widgets comparten el resultado. Así la consola recibe una sola consulta y cada ataque genera una sola alerta.
- **Historial propio.** La primera lectura trae las últimas 24 horas. Después se completa hacia atrás, de a un día por vez, hasta los días que elegiste o hasta donde la consola lo conserve.
- **Si algo falla, lo dice.** Cuando no hay una lectura reciente, el escudo se pone gris. Si falla una sola parte, esa muestra un aviso y el resto sigue.

**De dónde salen los datos.** La [API oficial de UniFi Network](https://developer.ui.com/network) informa la versión, los sitios, las aplicaciones y los equipos, pero no publica los flujos ni los bloqueos. El widget los lee de las mismas rutas internas que usa la interfaz web de la consola, con la misma API Key.

**Esas rutas no están documentadas y Ubiquiti puede cambiarlas en una actualización.** Si pasa, la parte afectada va a dejar de mostrar datos hasta que se adapte el widget.

## Privacidad y seguridad

- **Tus datos no salen de tu red.** El widget se conecta sólo a tu consola. No hay servidores intermedios, estadísticas ni telemetría. La única salida es el botón **Ver reputación**, que abre AbuseIPDB en tu navegador si lo presionás.
- **La API Key se guarda cifrada** en el llavero del sistema (KWallet). Si no tenés `secret-tool`, queda en `~/.config/unifi-soc/clave`, legible sólo por tu usuario.
- **Sólo lee.** No cambia nada en la consola.
- **Reconoce tu consola.** La primera vez guarda la huella de su certificado. Si más adelante cambia, no manda la clave y te pregunta. Hacé esa primera conexión desde una red de confianza.

| Lugar | Qué guarda |
|---|---|
| Llavero del sistema | La API Key |
| `~/.config/unifi-soc/` | La configuración, sin la API Key |
| `~/.local/state/unifi-soc/` | El historial de bloqueos y alertas |
| `~/.local/share/plasma/plasmoids/` | Los dos widgets instalados |

Nada de eso está en la carpeta del proyecto.

**Antes de abrir un *issue*:** no subas capturas de tu red. Muestran nombres de equipos, direcciones y sitios visitados. Activá **Demostración** y hacé la captura con eso, o tapá esos datos.

## Problemas frecuentes

| Qué ves | Qué hacer |
|---|---|
| **Falta la API Key** | Creala con [estos pasos](#crear-la-api-key) y cargala en Conexión |
| **API Key rechazada** | Está mal copiada, venció o la borraron. Creá otra y usá **Cambiar…** |
| **La API Key no tiene permiso** | Creá otra con una cuenta de administrador de la consola |
| **Sin conexión con la consola** | Comprobá que `https://` más la dirección abra en el navegador desde ese mismo equipo |
| **El certificado cambió** | Es normal si reinstalaste la consola o renovaste su certificado: aceptalo en Conexión. Si no hiciste nada de eso, averiguá por qué cambió antes de aceptarlo |
| **El llavero no respondió** | Abrí la cartera de KWallet y volvé a intentar |
| **El mapa no muestra «Tu red»** | Escribí tu país en Conexión, con dos letras: `CL`, `ES`, `MX` |
| **El total no es igual a la suma de los países** | El total lo calcula la consola y las listas salen del historial del widget. Una diferencia chica es normal, y el primer día puede ser mayor |
| **No llegan alertas** | Usá **Probar alerta** y revisá que Plasma no esté en modo No molestar |
| **Llegan demasiadas alertas** | Subí los intentos mínimos, o usá **No alertar** en esa dirección |
| **Actualicé y se ve igual** | Reiniciá Plasma: `systemctl --user restart plasma-plasmashell.service` |

**Desde la terminal**, en la carpeta del proyecto:

| Orden | Qué hace |
|---|---|
| `python3 comun/code/unifi_soc.py probar` | Prueba la conexión y muestra el error exacto |
| `python3 comun/code/unifi_soc.py clave --terminal` | Pide la API Key sin abrir una ventana |
| `python3 comun/code/unifi_soc.py probar-aviso` | Manda una alerta de ejemplo |
| `python3 comun/code/unifi_soc.py borrar-historial` | Borra el historial local |

El [manual completo](manual/index.html) explica lo mismo con más detalle, un armador del comando de instalación y un simulador de alertas. GitHub no lo muestra como página: descargá el proyecto y abrí `manual/index.html` en tu navegador.

## Actualizar y desinstalar

```bash
bash instalar.sh --reiniciar    # actualiza y conserva la clave, la configuración y el historial
bash desinstalar.sh             # quita los widgets y conserva la clave, la configuración y el historial
bash desinstalar.sh --todo      # quita también la clave, la configuración y el historial
```

Si dejás de usarlo, borrá también la API Key en la consola, en **Integrations**.

## Colaborar

| Carpeta | Contenido |
|---|---|
| `comun/ui/` | La interfaz, en QML. Los dos widgets usan el mismo código |
| `comun/code/` | El lector de la consola, en Python sin dependencias, y la consola simulada |
| `comun/config/` | Las opciones de aspecto y las secciones de la configuración |
| `escritorio/`, `barra/` | Los datos que identifican a cada widget |
| `paquetes/` | Los dos widgets listos para instalar |
| `manual/`, `capturas/` | El manual completo y sus imágenes |
| `herramientas/` | El generador del mapa y el control de datos personales |
| `pruebas/` | Pruebas automáticas con una consola simulada |

```bash
python3 pruebas/test_unifi_soc.py            # pruebas; necesitan openssl
bash construir.sh                            # arma los .plasmoid en paquetes/
python3 herramientas/revisar_datos.py        # busca datos personales antes de publicar
```

El último compara los archivos con los nombres, las direcciones y las redes WiFi que conoce tu consola, y te avisa si alguno quedó en el proyecto. Lo hace en tu equipo y no muestra esos datos. **Ejecutalo antes de cada cambio que publiques**, y mirá las imágenes a mano: no las lee por dentro.

## Licencia y créditos

Hecho por [LoboViejo79](https://github.com/LoboViejo79). Licencia [GPL-3.0 o posterior](LICENSE).

Los contornos del mapa son de [Natural Earth](https://www.naturalearthdata.com/), de dominio público.

Para entender las rutas internas fueron de ayuda [unifi-flow-exporter](https://github.com/faradayfan/unifi-flow-exporter), [unifi-mcp-server](https://github.com/enuno/unifi-mcp-server), [unifi-mcp](https://github.com/sirkirby/unifi-mcp), [unifi-exporter](https://github.com/rogly-net/unifi-exporter), [unifly](https://github.com/hyperb1iss/unifly) y [unifi-dashboard](https://github.com/irqnet/unifi-dashboard).

Este proyecto es independiente. No está hecho ni respaldado por Ubiquiti. UniFi es una marca de Ubiquiti Inc.
