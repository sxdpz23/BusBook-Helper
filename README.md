# BusBook

Flutter Android app and web preview for searching MSRTC departures and booking on the official reservation portal.

## Run

```sh
flutter pub get
flutter run
flutter build apk --debug
```

For Chrome development on Windows, start Flutter and its local MSRTC relay together:

```powershell
./tool/run_chrome.ps1
```

To use `flutter run -d chrome` directly, first run `dart run tool/serve_web.dart 8765` in a separate terminal and keep it running. The relay is required for Chrome stop and bus searches; Android connects directly to MSRTC.

For the web preview, build the site and serve it with the included local relay:

```sh
flutter build web
dart run tool/serve_web.dart 8082
```

Open http://127.0.0.1:8082. The relay serves the web build and forwards searches to MSRTC over HTTPS because the browser cannot reuse the reservation site's session across origins. A plain static server can render the UI but cannot look up buses.

## Search and booking

Pick a city or stop from MSRTC's live suggestions, choose a date, then tap **Find buses**. BusBook displays the bus options returned by the public MSRTC reservation search. Each option includes service type and number, departure and arrival, boarding and arrival stops, duration, fare, and seat count at the time of the search. Times are in India Standard Time.

Tap **Book seat** on an available service to open the official MSRTC website in an Android Custom Tab, with a browser fallback where Custom Tabs are unavailable. Close the tab to return to your BusBook results. The public site uses its own search session, so enter the same stops and date and match the service number. MSRTC handles seat selection, passenger details and payment. Availability and fare may change between searches.

BusBook reads the public reservation form. MSRTC does not publish a stable contract for that form. If its markup changes, BusBook reports a search error and offers a retry. The app uses no private mobile API and collects no payment details or MSRTC credentials.

## Check

```sh
flutter analyze
flutter test
```

See [APK inspection](docs/apk-inspection.md) for background and [design decisions](docs/design.md) for the interface and accessibility choices.

