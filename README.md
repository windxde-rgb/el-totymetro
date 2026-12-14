# El Totymetro

Tormentas, granizo y viento fuerte en Paraguay, hora a hora. Junta pronósticos gratuitos (Open-Meteo: ECMWF, GFS, ICON y seis modelos más, y 82 versiones del ensemble), el satélite GOES-19 y los rayos de la NOAA, las mediciones de los aeropuertos y los avisos de la DMH. Lo explica en palabras simples, te avisa si se viene algo fuerte y arma flyers para compartir.

Es una guía orientativa, no un pronóstico oficial. Ante alertas, manda la Dirección de Meteorología e Hidrología (DMH).

## Instalar

Bajá el archivo de tu sistema desde la página de **Releases** (o del lugar donde te lo compartieron).

### Mac (macOS 13 o más nuevo, chips Apple o Intel)

1. Abrí `ElTotymetro-mac.zip`: aparece **El Totymetro.app**.
2. Arrastrala a la carpeta **Aplicaciones**.
3. La primera vez, macOS la va a frenar porque no viene de la App Store ni de un desarrollador registrado en Apple:
   - Abrila con doble clic. Va a decir que no se puede abrir: tocá **Listo**.
   - Andá a **Ajustes del Sistema › Privacidad y seguridad**, bajá hasta el final y tocá **Abrir igualmente** al lado de «El Totymetro». Confirmá con tu contraseña.
   - Desde ahí abre normal. Si te pregunta por notificaciones, decí que sí para recibir las alertas.

### Windows (10 u 11, 64 bits)

1. Hacé clic derecho en `ElTotymetro-windows.zip` › **Extraer todo…** y elegí una carpeta (por ejemplo, `Documentos`).
2. Entrá a la carpeta **El Totymetro** y abrí **El Totymetro.exe**.
3. La primera vez, Windows puede mostrar «Windows protegió tu PC». Tocá **Más información › Ejecutar de todas formas**. Pasa porque la app no está firmada con un certificado pago.
4. Para tenerla a mano: clic derecho en `El Totymetro.exe` › **Mostrar más opciones › Enviar a › Escritorio (crear acceso directo)**.

### Android (8 o más nuevo)

1. Bajá `ElTotymetro-android.apk` desde el celular (o pasalo por WhatsApp o Drive) y tocalo para abrirlo.
2. Android te va a pedir permiso para instalar apps de esa fuente (el navegador, WhatsApp o Archivos): tocá **Configuración**, activá **Permitir de esta fuente** y volvé.
3. Tocá **Instalar**. Si Play Protect avisa que no conoce la app, tocá **Más detalles › Instalar de todas formas**. Pasa porque no viene de la Play Store.
4. Al abrirla, aceptá las notificaciones para recibir las alertas.

Para actualizar, instalá el APK nuevo encima: no hace falta desinstalar.

## Qué hace

- **Ahora mismo**: satélite infrarrojo, rayos y avisos de la DMH, cada 10 minutos.
- **En cristiano**: qué va a pasar y qué hacer, en palabras simples.
- **Hora por hora**: riesgo de tormenta y granizo (siempre aclarando que posible no es seguro).
- **Viento**: ráfagas previstas, lo que puede traer una tormenta, escala de daños (ramas, árboles y cables, columnas), mediciones de aeropuertos y chance según 82 versiones del pronóstico.
- **Alertas**: revisa cada 1, 3 o 6 horas y avisa con una notificación. En Mac y Windows, mientras la app está abierta; en Android, también con la app cerrada (si el celular ahorra batería, la revisión se puede atrasar un poco).
- **Flyers**: imágenes cuadradas listas para WhatsApp o Instagram, con la imagen del satélite, el resumen, la franja hora por hora, el viento y qué hacer. Se guardan en `Descargas/El Totymetro` (en Android, en la galería, y se abre el menú para compartirlos).

La app necesita internet. Solo se conecta a estas fuentes públicas: `api.open-meteo.com`, `ensemble-api.open-meteo.com`, `cdn.star.nesdis.noaa.gov`, `aviationweather.gov` y `www.meteorologia.gov.py`. No junta datos de quien la usa.

## Fuentes y créditos

- Pronósticos: [Open-Meteo](https://open-meteo.com) (CC BY 4.0), con modelos de ECMWF, NOAA/NCEP, DWD, UK Met Office, Météo-France, ECCC, CMA y JMA.
- Satélite GOES-19 y rayos GLM: NOAA/NESDIS STAR (dominio público).
- Aeropuertos: partes METAR de [aviationweather.gov](https://aviationweather.gov) (NOAA).
- Avisos: [DMH Paraguay](https://www.meteorologia.gov.py).

## Para quien quiera compilarla

| Qué | Cómo |
| --- | --- |
| Actualizar los datos guardados | `python3 -I compilar_datos.py` |
| App de Mac (Swift, sin dependencias) | `zsh mac/construir.sh --zip` → `dist/ElTotymetro-mac.zip` |
| App de Windows (Electron, necesita Node) | `zsh escritorio/armar.sh` → `dist/ElTotymetro-windows.zip` |
| Probar la versión Electron en la compu actual | `zsh escritorio/armar.sh --probar` |
| App de Android (Java, sin Gradle; necesita JDK 17+ y el Android SDK con `platforms;android-35` y `build-tools;35.0.0`) | `zsh android/armar.sh` → `dist/ElTotymetro-android.apk` |

La página es una sola (`index.html`) y se comparte entre las tres apps. Cada app le da un «puente» para pedir datos a las fuentes de arriba, mostrar notificaciones y guardar los flyers.
