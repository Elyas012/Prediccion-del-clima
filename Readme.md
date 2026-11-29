# Siembra a Tiempo

An Android application for checking possible rainfall on agricultural plots without an account. Add a plot using GPS or the map, then view a 15-day forecast or rainfall from past months. Each plot can have its own rain alerts. The most recently downloaded forecast and previously opened historical months are stored on the device for offline use, with their update time.

## Run

Install the Flutter SDK and Android SDK, then run:

```sh
flutter pub get
flutter run
flutter test
```

The device needs an internet connection to load map tiles and new weather data. GPS and notification permissions are requested only when those features are used. Android may delay background checks to conserve battery, and no new alert can be generated without connectivity. Forecasts can change and historical observations do not guarantee future rainfall.

Weather data is provided by [Open-Meteo](https://open-meteo.com/); map data is © [OpenStreetMap contributors](https://www.openstreetmap.org/copyright). Review the providers' usage terms before any commercial release.
