# DJI Goggles 3 SimView

[English](README.md) · **Español**

Emisor de vídeo para simuladores FPV en Mac. Elige el simulador entre las aplicaciones con ventanas visibles o comparte la pantalla principal. SimView captura la fuente con ScreenCaptureKit, codifica el vídeo en H.264 con VideoToolbox y lo envía a un receptor Eyepiece v1 por un enlace USB ya disponible. Puedes elegir español o inglés en la app.

[Web y descargas](https://knpuma.github.io/dji-goggles-3-simview/?lang=es) · [Versiones](https://github.com/knpuma/dji-goggles-3-simview/releases)

![Telemetría de SimView durante una prueba local del códec](docs/assets/signal-es.png)

## Conexión y permisos

1. Descarga la versión preliminar para Apple Silicon y macOS 14 o posterior. Descomprime la app, muévela a Aplicaciones y ábrela. Tiene firma local. La notarización de Apple está pendiente.
2. Enciende las DJI Goggles 3, conéctalas con un cable USB de datos y desbloquea el Mac. Si macOS pregunta por el accesorio, pulsa **Permitir**. **Gafas conectadas** confirma que el Mac las detecta por USB.
3. El receptor compatible Eyepiece v1 debe estar instalado previamente en las gafas. SimView activa su modo USB temporal y vuelve a iniciar automáticamente el receptor instalado; no redistribuye sus archivos de terceros. Si no está disponible, la app lo indica antes de empezar a capturar.
4. En **Ajustes del Sistema → Privacidad y seguridad → Grabación de pantalla y del audio del sistema**, activa **DJI Goggles 3 SimView**. Si falta, pulsa **+** y elige la app. Si macOS lo solicita, cierra SimView y vuelve a abrirla. En esta compilación, **Guía de conexión** muestra el estado del permiso y permite abrir los ajustes. [Guía de permisos de Apple](https://support.apple.com/es-es/guide/mac-help/mchld6aa7d23/mac)
5. Abre el simulador, elige su nombre e icono en **Fuente de vídeo** y pulsa **Transmitir**. Elige **Pantalla principal** para compartir el escritorio. **Imagen confirmada** significa que el receptor ha confirmado un fotograma reciente de esta sesión.

Durante el arranque verás si la app está buscando el receptor, preparando el vídeo o esperando la primera imagen. Puedes cancelar o detener la sesión. El indicador de vídeo vuelve a rojo al pasar cuatro segundos sin confirmaciones nuevas. Un escritorio estático puede generar pocos fotogramas.

## Qué miden los contadores

**FPS enviados** cuenta los fotogramas codificados que se entregaron al enlace por segundo. **FPS en gafas** cuenta los que confirmó el receptor. El bitrate mide los datos H.264 en Mb/s. El tiempo en receptor abarca desde la recepción hasta la presentación del fotograma, según el propio receptor. Los descartes proceden de su contador. La gráfica conserva las últimas 60 muestras.

El perfil de transmisión apunta a 40 Mb/s a 1080p/100 Hz, desactiva la reordenación de frames y limita el encoder a dos frames en vuelo. Una pantalla estática puede quedar muy por debajo de ese objetivo porque H.264 necesita menos bits cuando la imagen no cambia. Es intencionado: deja margen para las escenas del simulador sin crear una cola que aumente la latencia.

## Compilación y pruebas

Desde la raíz del proyecto, con el SDK de macOS 14 o posterior y Swift 5.9 o posterior:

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

Las pruebas locales cubren la codificación, la decodificación y el intercambio con un receptor simulado que demora once segundos la primera confirmación válida. La validación física con las DJI Goggles 3 alcanzó **Imagen confirmada** con 60 FPS enviados / 60 confirmados y 2,6 ms de tiempo reportado por el receptor en la prueba optimizada. Un segundo ciclo real alcanzó 58 enviados, 58 confirmados y 2,7 ms en el receptor. Ese intervalo no es la latencia completa de las gafas. El receptor ya estaba instalado en las gafas y SimView gestionó el ciclo del puente USB.

## Créditos

**Roberto Muñoz · KNPuma**, autor del proyecto. Código y web bajo [licencia MIT](LICENSE). Proyecto independiente de DJI. Referencia de compatibilidad del protocolo: [Shramko Goggles Link](https://github.com/AndriiShramko/shramko-goggles-link).
