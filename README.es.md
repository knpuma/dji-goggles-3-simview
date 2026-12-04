<p align="center">
  <img src="docs/assets/icon.png" width="88" alt="Icono de SimView">
</p>

<h1 align="center">DJI Goggles 3 SimView</h1>

<p align="center">
  <strong>Streaming de simuladores FPV desde tu Mac a las DJI Goggles 3.</strong><br>
  Elige la ventana del simulador, inicia el enlace y confirma la transmisión desde la aplicación.
</p>

<p align="center">
  <a href="https://github.com/knpuma/dji-goggles-3-simview/releases/download/v0.3.1/SimView-macOS-arm64.zip"><strong>Descargar v0.3.1</strong></a> ·
  <a href="https://github.com/knpuma/dji-goggles-3-simview/releases/tag/v0.3.1">Notas de la versión</a> ·
  <a href="https://knpuma.github.io/dji-goggles-3-simview/">Web del proyecto</a>
</p>

<p align="center">
  <strong>Español</strong> · <a href="README.md">English</a>
</p>

<p align="center">
  <img src="docs/assets/ready-es.webp" alt="Ventana principal de SimView con una fuente seleccionada, estado de conexión y controles de transmisión" width="1100">
</p>

## Qué hace SimView

SimView es un emisor de vídeo nativo para simuladores FPV en macOS. Muestra las aplicaciones que tienen ventanas visibles para que elijas el simulador que quieres transmitir, o permite compartir la pantalla principal. La app captura la fuente seleccionada con ScreenCaptureKit, codifica H.264 con VideoToolbox y la envía por el enlace USB local al receptor compatible dentro de las DJI Goggles 3. La app incluye el `adb` necesario e instala el receptor automáticamente la primera vez.

La interfaz deja claros los dos estados importantes:

- **Conectado** — las gafas se han detectado por USB.
- **Transmitiendo** — el receptor ha confirmado un fotograma reciente de esta sesión.

El panel de telemetría muestra FPS enviados, FPS confirmados, bitrate, tiempo en receptor y la gráfica reciente. La aplicación y la web están disponibles en español e inglés.

## Versión actual

| | |
| --- | --- |
| Versión | **0.3.1** (versión preliminar) |
| Mac | Apple Silicon |
| macOS | 14 o posterior |
| Vídeo | H.264 · 1080p · VideoToolbox / codificación con aceleración de GPU |
| Enlace | USB · receptor Eyepiece v1 compatible |
| Licencia | MIT (SimView) · AGPL-3.0 (payload del receptor) |

## Descarga

- **[Descargar SimView 0.3.1 para Apple Silicon](https://github.com/knpuma/dji-goggles-3-simview/releases/download/v0.3.1/SimView-macOS-arm64.zip)**
- [Ver la versión completa y sus hashes](https://github.com/knpuma/dji-goggles-3-simview/releases/tag/v0.3.1)
- [Abrir la web bilingüe del proyecto](https://knpuma.github.io/dji-goggles-3-simview/)

Esta versión preliminar tiene una firma local y todavía no está notarizada por Apple. macOS puede pedirte confirmar el primer arranque en **Ajustes del Sistema → Privacidad y seguridad**.

## Primer uso

1. Descarga el ZIP, descomprímelo y mueve **DJI Goggles 3 SimView.app** a **Aplicaciones**.
2. Enciende las DJI Goggles 3 y conéctalas con un cable USB de datos. SimView incluye el componente USB; no necesitas Android Studio, Homebrew ni el Terminal.
3. En la primera transmisión, SimView activa el modo de servicio USB temporal, instala el receptor compatible Eyepiece v1 en las gafas y lo inicia. En las siguientes sesiones verifica los archivos instalados y los reutiliza. El payload de las gafas conserva sus avisos AGPL-3.0.
4. Si macOS pide permiso de captura, autoriza **DJI Goggles 3 SimView** en **Ajustes del Sistema → Privacidad y seguridad → Grabación de pantalla y del audio del sistema**. Es el único permiso que macOS no permite conceder automáticamente a otra app.
5. Abre el simulador. En **Aplicación / Fuente**, elige su nombre e icono, o selecciona **Pantalla principal**, y pulsa **Transmitir**.
6. Espera a que **Conectado** y después **Transmitiendo** se pongan en verde. El segundo estado depende de un fotograma confirmado, no solo de haber pulsado el botón.

La primera imagen puede tardar varios segundos mientras arranca el receptor. SimView informa de cada fase en el registro de actividad para que la espera sea visible y no parezca que el botón se ha quedado bloqueado.

## Qué miden los contadores

Los FPS enviados cuentan los fotogramas codificados entregados al enlace. Los FPS confirmados cuentan los fotogramas reconocidos por el receptor durante el intervalo de muestreo. El bitrate son los datos H.264 en Mb/s decimales. El tiempo en receptor es el intervalo entre la recepción y la presentación que comunica el receptor; no es una medición completa de latencia de las gafas. La gráfica conserva las últimas 60 muestras y vuelve a cero al detener la transmisión.

El perfil apunta a 40 Mb/s a 1080p/100 Hz, desactiva la reordenación de frames y limita el encoder a dos frames en vuelo. Una pantalla estática puede utilizar muchos menos bits porque H.264 necesita menos datos cuando la imagen no cambia; es normal y deja margen para las escenas del simulador sin crear una cola que aumente la latencia.

## Seguridad y alcance

- Este repositorio no contiene tokens de acceso, API keys, contraseñas, secretos de firma ni claves privadas.
- SimView no necesita una cuenta online ni un servicio en la nube para transmitir.
- El instalador de primer uso incluye el receptor de las gafas como componente independiente bajo AGPL-3.0. Verifica cada archivo antes de copiarlo por ADB y no instala ningún arranque permanente.
- La app incluye el `adb` para Apple Silicon y sus avisos Apache-2.0, así que el usuario no tiene que instalar Android Studio ni Homebrew.
- El emisor, la interfaz y el instalador de SimView son código propio bajo la licencia MIT raíz; el payload de las gafas conserva su licencia y avisos en `ThirdParty/Receiver/`.
- El proyecto es independiente de DJI. “DJI Goggles 3” identifica el hardware previsto.

## Compilar y verificar

Usa el SDK de macOS 14 o posterior y Swift 5.9 o posterior:

```sh
swift build -c release
swift test
swift run -c release SimView --self-test
bash scripts/package.sh
```

La app y el ZIP se generan en `dist/`. La prueba de integración requiere Python 3 y FFmpeg en el Mac de desarrollo:

```sh
python3 scripts/test_delayed_receiver.py "$(swift build -c release --show-bin-path)/SimView"
```

Las pruebas automáticas cubren la codificación, la decodificación y el formato de red frente a un receptor simulado que retrasa la primera confirmación válida. Una sesión real con las DJI Goggles 3 alcanzó **Transmitiendo** y el usuario observó un movimiento fluido después de aparecer la primera imagen. Esa sesión no produjo una medición independiente de FPS dentro de las lentes ni de latencia completa.

## Créditos

**Roberto Muñoz · KNPuma**, autor independiente del proyecto. El código y la web de SimView se publican bajo [licencia MIT](LICENSE); el receptor de las gafas conserva su licencia AGPL-3.0 y sus avisos en `ThirdParty/Receiver/`. Referencia de compatibilidad del protocolo: [Shramko Goggles Link](https://github.com/AndriiShramko/shramko-goggles-link).
