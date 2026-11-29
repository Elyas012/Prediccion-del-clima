# Siembra a Tiempo

Aplicación móvil para Android que ayuda a agricultores a consultar posibles lluvias en sus terrenos y organizar sus actividades. Permite guardar varias parcelas sin crear una cuenta, consultar un pronóstico de hasta 15 días y revisar lluvias históricas.

Los pronósticos son orientativos y pueden cambiar. Los datos históricos sirven como referencia; no garantizan que vaya a llover en el futuro.

## Funcionalidades

- **Inicio:** consulta el pronóstico del terreno seleccionado, incluyendo lluvia estimada, probabilidad de precipitación y temperaturas máxima y mínima. Muestra cinco días y permite abrir la vista de hasta 15 días.
- **Terrenos:** registra varios terrenos con nombre, zona y coordenadas. La ubicación se elige mediante el GPS del dispositivo o seleccionando un punto en el mapa. También permite cambiar de terreno y eliminarlo.
- **Avisos:** activa o desactiva las notificaciones para cada terreno. Android realiza comprobaciones periódicas cuando hay conexión y puede mostrar un aviso si se pronostica lluvia para ese día.
- **Historial y tendencias:** consulta precipitaciones de meses anteriores y presenta una gráfica con los totales mensuales del año seleccionado. La referencia de tendencia identifica el mes más lluvioso entre los datos disponibles de ese año.
- **Consulta sin conexión:** guarda los terrenos y las últimas consultas exitosas en el dispositivo. Si una consulta falla, muestra los datos guardados para ese terreno y período, junto con la fecha de actualización, cuando estén disponibles.

La primera consulta de cada pronóstico o período histórico necesita conexión. Los mapas también necesitan conexión para descargar sus imágenes. No se crean pronósticos ni avisos nuevos sin acceso al servicio meteorológico.

## Requisitos

- [Flutter SDK](https://docs.flutter.dev/get-started/install) con soporte para Android y Dart compatible con la restricción `^3.11.4` de `pubspec.yaml`. El proyecto se verificó con Flutter **3.41.6** y Dart **3.11.4**.
- [Android Studio](https://developer.android.com/studio) o Android SDK con las herramientas necesarias y licencias aceptadas. Android Studio permite configurar y ejecutar un emulador.
- JDK 17 compatible con la configuración de Android. Se puede utilizar el JDK incluido en Android Studio.
- Un teléfono Android con depuración USB activada o un emulador Android. Para probar el GPS y las notificaciones, el dispositivo debe tener habilitados los servicios y permisos correspondientes.
- Conexión a internet para obtener dependencias, imágenes del mapa y datos meteorológicos nuevos.

El proyecto usa el Gradle Wrapper incluido para descargar y ejecutar Gradle **8.14**. La configuración declara Android Gradle Plugin **8.11.1**, Kotlin **2.2.20** y Java **17**. Las versiones de compilación, destino y Android mínimo se toman del SDK de Flutter mediante `flutter.compileSdkVersion`, `flutter.targetSdkVersion` y `flutter.minSdkVersion`.

## Instalación y ejecución

1. Clona o descarga este repositorio y abre una terminal en su carpeta:

   ```sh
   git clone <URL_DEL_REPOSITORIO>
   cd prediccion_del_clima
   ```

   Si ya tienes el proyecto descargado, abre una terminal en la carpeta que contiene `pubspec.yaml`.

2. Comprueba la instalación de Flutter y acepta las licencias de Android si es necesario:

   ```sh
   flutter doctor
   flutter doctor --android-licenses
   ```

3. Descarga las dependencias:

   ```sh
   flutter pub get
   ```

4. Conecta un teléfono o inicia un emulador y comprueba que Flutter lo detecta:

   ```sh
   flutter devices
   ```

5. Ejecuta la aplicación:

   ```sh
   flutter run
   ```

   Si hay varios dispositivos disponibles, utiliza `flutter run -d <ID_DEL_DISPOSITIVO>` con el identificador mostrado por `flutter devices`.

La implementación actual consulta Open-Meteo sin configurar una clave de API. Las coordenadas del terreno se envían al servicio para obtener su información meteorológica.

## Cómo usar la aplicación

1. Abre **Terrenos** y pulsa **Agregar terreno**.
2. Escribe el nombre y la zona. Elige **Usar ubicación actual** o **Elegir en el mapa**, confirma el punto y guarda el terreno.
3. En **Inicio**, selecciona un terreno para cargar su pronóstico. Pulsa **Ver pronóstico de 15 días** para ampliar la consulta.
4. En **Avisos**, selecciona el terreno y activa o desactiva sus notificaciones. Si Android solicita permiso, acéptalo para recibirlas.
5. En **Historial**, selecciona el año para consultar los meses disponibles y su referencia de tendencia.

Para consultar información guardada sin conexión, primero debes haber abierto ese pronóstico o año con internet. La disponibilidad histórica depende de la respuesta del proveedor. Si solo hay datos para algunos meses, la gráfica lo indica.

## Tecnologías y dependencias

Las versiones indicadas son las restricciones directas de `pubspec.yaml`; las versiones resueltas de todas las dependencias se registran en `pubspec.lock`.

| Tecnología o biblioteca | Versión declarada | Uso en el proyecto |
| --- | --- | --- |
| Flutter y Dart | Dart `^3.11.4` | Interfaz móvil, navegación, dibujo del logo y lógica de la aplicación. |
| `flutter_localizations` | Incluida en Flutter | Textos y controles de Flutter en español. |
| `http` | `^1.5.0` | Solicitudes HTTP a los servicios de pronóstico e historial de Open-Meteo. |
| `shared_preferences` | `^2.5.3` | Almacenamiento local de terrenos, preferencias de avisos y consultas meteorológicas en formato JSON. |
| `geolocator` | `^14.0.2` | Consulta del GPS y gestión del permiso de ubicación. |
| `flutter_local_notifications` | `^19.5.0` | Creación de notificaciones locales de lluvia en Android. |
| `workmanager` | `^0.9.0+3` | Programación de las comprobaciones periódicas en segundo plano mediante Android. |
| `flutter_test` | Incluida en Flutter | Pruebas automatizadas de la aplicación. |
| `flutter_lints` | `^6.0.0` | Reglas de análisis estático para el código Dart. |

En Android se utiliza `desugar_jdk_libs` **2.1.4** y se activa *core library desugaring* en `android/app/build.gradle.kts`, como parte de la configuración necesaria para las notificaciones.

## Servicios externos y datos

### Open-Meteo

La aplicación usa [Open-Meteo](https://open-meteo.com/) a través de HTTPS:

- **Pronóstico:** `api.open-meteo.com/v1/forecast`. Envía latitud y longitud y solicita hasta 15 días de `precipitation_sum`, `precipitation_probability_max`, `temperature_2m_max` y `temperature_2m_min`, con zona horaria automática.
- **Historial:** `archive-api.open-meteo.com/v1/archive`. Consulta la precipitación diaria de cada mes solicitado y suma los valores disponibles para la gráfica anual.

El repositorio espera hasta 15 segundos por cada solicitud. Si falla, intenta recuperar la última respuesta guardada para la misma consulta. La fecha mostrada corresponde al momento en que la app guardó esa respuesta, no a una garantía de actualidad del proveedor.

### Mapa

El selector muestra teselas de [OpenStreetMap](https://www.openstreetmap.org/copyright) desde `tile.openstreetmap.org`. Los datos del mapa son © colaboradores de OpenStreetMap. La pantalla convierte entre coordenadas geográficas y teselas Web Mercator para seleccionar el punto; el mapa no utiliza una clave de API en la configuración actual.

Antes de una publicación o uso comercial, revisa las condiciones de uso, atribución, límites y posibles costos de Open-Meteo y del servicio de teselas utilizado.

## Permisos y avisos en Android

Los permisos se declaran en `android/app/src/main/AndroidManifest.xml`:

| Permiso | Uso |
| --- | --- |
| `INTERNET` | Consultar datos meteorológicos y descargar teselas del mapa. |
| `ACCESS_FINE_LOCATION` y `ACCESS_COARSE_LOCATION` | Obtener la ubicación cuando se elige usar el GPS. |
| `POST_NOTIFICATIONS` | Solicitar permiso para mostrar notificaciones en las versiones de Android que lo requieran. |

Al activar los avisos, la app programa una tarea periódica con una frecuencia de **12 horas** y condición de conexión. La tarea consulta los terrenos que tienen avisos activos y notifica si el primer día del pronóstico indica precipitación mayor que cero. Android decide el momento real de ejecución y puede retrasarla por batería, conectividad o restricciones del dispositivo; por tanto, no hay garantía de una hora exacta ni de recibir el aviso con 24 horas de anticipación.

Si el permiso de ubicación o de notificaciones fue rechazado permanentemente, revisa los permisos de la aplicación en los ajustes de Android. Si falla el GPS, también puedes elegir manualmente el punto en el mapa.

## Almacenamiento y privacidad

No se solicita cuenta ni contraseña. Los terrenos, coordenadas, ajustes de avisos y respuestas descargadas se guardan localmente con `shared_preferences`. Al consultar el clima, la app transmite las coordenadas del terreno a Open-Meteo; al cargar el mapa, el dispositivo solicita las teselas al servicio de OpenStreetMap. Los permisos de ubicación y notificaciones dependen de la elección del usuario y de la configuración de Android.

Los datos locales pertenecen a la instalación de la app: si se borran los datos de la aplicación o se desinstala, pueden perderse. No se implementa sincronización entre dispositivos ni copia de seguridad propia.

## Estructura del proyecto

```text
lib/
  main.dart                 Inicio de Flutter, configuración, formulario y mapa.
  dashboard.dart            Navegación y pantallas principales.
  weather_repository.dart   Modelos, consultas de clima y almacenamiento local.
  notifications.dart        Permisos y tareas de avisos en Android.
assets/images/
  fields.png                Imagen agrícola utilizada en la interfaz.
  app_icon.png              Versión de referencia del ícono en 1024 × 1024.
android/                    Configuración y recursos de la aplicación Android.
test/widget_test.dart       Pruebas de almacenamiento y navegación.
pubspec.yaml                Dependencias y recursos de Flutter.
pubspec.lock                Versiones de dependencias resueltas.
```

Los recursos del ícono de Android se encuentran en `android/app/src/main/res/`: incluyen una versión vectorial adaptable y PNG para distintas densidades de pantalla. Aunque el repositorio contiene archivos de plataforma generados para iOS, el alcance y las comprobaciones de esta versión están centrados en Android.

## Pruebas y compilación

Ejecuta el análisis estático y las pruebas automatizadas:

```sh
flutter analyze
flutter test
```

Las pruebas actuales comprueban la persistencia de terrenos, la serialización de datos de pronóstico y la navegación básica. También es necesario probar manualmente GPS, selección en el mapa, consultas con y sin internet y notificaciones en un dispositivo o emulador Android.

Para generar un APK de depuración instalable en Android:

```sh
flutter build apk --debug
```

El archivo se genera en `build/app/outputs/flutter-apk/app-debug.apk`. Es un APK de prueba. La configuración actual de `release` utiliza la firma de depuración; antes de distribuir una versión de producción se debe configurar una identidad de aplicación y una firma de publicación propias.

## Solución de problemas

- **Flutter no detecta el dispositivo:** revisa `flutter doctor`, inicia un emulador o activa la depuración USB y acepta la conexión en el teléfono.
- **No se obtienen datos:** comprueba la conexión y vuelve a intentar. Si nunca se consultó ese terreno o período, no habrá datos guardados para mostrar.
- **El mapa no carga:** necesita conexión para descargar sus teselas. Comprueba la conectividad y la disponibilidad del servicio.
- **No funciona la ubicación:** activa los servicios de ubicación, revisa el permiso de la app o selecciona el terreno en el mapa.
- **No llegan avisos:** confirma que estén activados para el terreno, que Android permita notificaciones y que exista conexión. La ejecución en segundo plano puede retrasarse y el aviso solo se genera si la comprobación encuentra lluvia prevista para ese día.
