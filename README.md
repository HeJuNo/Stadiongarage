# Stadiongarage – iOS-App

Native SwiftUI-App (iOS 17+) für das Arivo-Serviceportal https://stadiongarage.arivo.app.
Sie spricht direkt mit derselben API wie das Web-Portal.

## Funktionen
- **Garagen**: Karte und Parkprodukte mit Preisen (öffentlich, live), Route planen
- **Login** per E-Mail-Code (wie im Portal), Token im Schlüsselbund
- **Übersicht**: offene Kosten, aktuelle Parkvorgänge, Verträge (kündigen), Vertragsanfragen, QR-Zugangscode
- **Verträge**: Kennzeichen pro Vertrag aktivieren/deaktivieren, neue hinzufügen, löschen („Kennzeichen verwalten“);
  QR-Zugangscode pro Vertrag
- **Fahrzeuge**: Kennzeichen hinzufügen/löschen (mit Rückfrage), Beschreibung, Pay-per-Use ein/aus
- **Rechnungen**: offene Kosten, nicht abgerechnete Parkvorgänge, Rechnungs-PDFs
- **Konto**: persönliche Daten bearbeiten, Betreiberkontakt, Rechtliches, Abmelden
- **Demo-Modus** (Konto → Demo-Modus) mit Beispieldaten

Zahlungsmittel hinterlegen, Vertrag neu buchen und Registrierung öffnen das Web-Portal in der App
(Zahlungsanbieter / 3-D Secure).

## Projektstruktur

```
swift_space/              XcodeGen-Projekt der iOS-App
  project.yml
  Sources/App/            App-Einstieg, AppState
  Sources/Models/         Datenmodelle
  Sources/Networking/     API-Client, Portal-/Demo-Service, Schlüsselbund
  Sources/Views/          SwiftUI-Screens
  Assets.xcassets/        App-Icon und Farben
tools/icon/render_icon.swift   Erzeugt das App-Icon neu (CoreGraphics)
fastlane/, .github/workflows/  Build- und TestFlight-Pipeline (wie MIH / LightPods)
```

## Lokal bauen

```bash
brew install xcodegen
cd swift_space && xcodegen generate
open Stadiongarage.xcodeproj
```

Das `.xcodeproj` wird erzeugt und ist nicht eingecheckt. Unter *Signing & Capabilities* das eigene Team wählen und dann Run.
Das Launch-Argument `-demo` startet die App direkt im Demo-Modus.

App-Icon neu erzeugen:
`swift tools/icon/render_icon.swift swift_space/Assets.xcassets/AppIcon.appiconset/AppIcon.png`

## CI/CD (GitHub Actions + Fastlane)

Gleiche Pipeline wie [MIH](https://github.com/HeJuNo/MIH): Builds werden im Browser gestartet, auf dem
self-hosted Runner `xcode-27` gebaut und zu TestFlight hochgeladen.

| # | Workflow | Zweck |
|---|---|---|
| 1 | **Validate Secrets** | Prüft GH_PAT, Match-Secrets, den App Store Connect API Key und TEAMID |
| 2 | **Add Identifiers** | Legt die App ID `com.<TEAMID>.Stadiongarage` an |
| 3 | **Create Certificates** | Distribution-Zertifikat und Profil über Fastlane Match |
| 4 | **Build Stadiongarage Manual / Auto** | Bauen, signieren, zu TestFlight hochladen (manuell, bei Push auf `main` oder monatlich) |

Benötigte Secrets: `GH_PAT`, `TEAMID`, `FASTLANE_KEY_ID`, `FASTLANE_ISSUER_ID`, `FASTLANE_KEY`, `MATCH_PASSWORD`.
Optionale Variablen: `SCHEDULED_BUILD`, `ENABLE_NUKE_CERTS`, `FORCE_NUKE_CERTS`.

### Ersteinrichtung
1. **1. Validate Secrets** ausführen.
2. **2. Add Identifiers** ausführen.
3. In App Store Connect die App anlegen (**Apps → +**) mit der Bundle-ID `com.<TEAMID>.Stadiongarage`.
   TestFlight-Uploads brauchen diesen App-Eintrag, und der API Key kann ihn nicht selbst anlegen.
4. **3. Create Certificates** ausführen.
5. **4. Build Stadiongarage Manual** ausführen.

Die App braucht keine App-ID-Capabilities.

## API-Erkenntnisse

Es gibt keine öffentliche Dokumentation. Alles stammt aus dem Quelltext des Web-Portals (Angular-Bundle,
lokal unter `_Analyse/`, gitignored) und ist **nicht** vollständig gegen das echte Backend geprüft.
Basis-URL: `https://stadiongarage.arivo.app`.

### Authentifizierung
- Login per E-Mail-Code über allauth: `POST /api/user/auth/app/v1/auth/code/request/` antwortet mit **401** und
  offenem `login_by_code`-Flow. Das ist der Erfolgsfall; der Session-Token steckt in `meta.session_token`.
- Bestätigen: `POST …/auth/code/confirm` mit `{code}`; Abmelden: `DELETE …/auth/session`.
- Jede Anfrage trägt `Authorization: Token <token>`. Jede Antwort, auch Fehler, kann einen neuen Token in
  `meta.session_token` liefern; `meta.is_authenticated == false` bei 410 bedeutet abgemeldet.
- Token liegt im Schlüsselbund; Cookies werden bewusst nicht verwendet.

### Endpunkte (alle unter `/api/…`)

| Zweck | Methode und Pfad |
|---|---|
| Betreiberdaten / Produkte (öffentlich) | `GET backoffice/v2/customer_portal/provider_data/`, `…/products/` |
| Session prüfen | `GET backoffice/v2/customer_portal/core/` |
| Übersicht | `GET backoffice/v2/customer_portal/dashboard_data/` |
| Rechnungen und offene Parkvorgänge | `GET invoice/v2/customer_portal/billing_data/` |
| Fahrzeuge | `GET backoffice/v2/customer/license_plate/`, `DELETE …/{id}/`, `PUT …/{id}/description/` |
| Pay-per-Use | `POST …/customer_portal/pay_per_use/get_or_create/`, `PUT …/pay_per_use/delete_if_exists/` (Body: Kennzeichen und Land) |
| Vertrag bearbeiten laden | `GET backoffice/v2/customer_portal/contract/{id}/update/` → `{garage_contract, license_plates}` |
| Kennzeichen eines Vertrags setzen | `PUT backoffice/v2/customer_portal/contract/{id}/license_plates/` mit `{license_plates:[{license_plate, license_plate_country}]}` |
| Vertrag kündigen | `PUT backoffice/v2/garage_contract/{id}/terminate/` mit `{end: "yyyy-MM-dd"}` |
| Kunde | `GET backoffice/v2/customer/self/`, `PUT …/customer/update/` |

### Wichtige Details
- **Kennzeichen-Format:** `Bezirk:Nummer`, z. B. `G:121YK`; das Land als Kürzel (`A`, `D`, …).
- **Neue Kennzeichen** für einen Vertrag werden nicht separat angelegt, sondern mit der Liste im `PUT …/license_plates/`
  mitgeschickt. `group_limit` ist die Anzahl der Stellplätze; die Zahl der aktiven Kennzeichen wird nicht hart begrenzt
  (Live-Verträge können mehr aktive Kennzeichen als `group_limit` haben).
- **Kennzeichen löschen** (`DELETE customer/license_plate/{id}/`) entfernt es aus dem ganzen Konto, auch aus anderen Verträgen und Pay-per-Use.
- **QR-Zugangscode:** Der Code steht pro Vertrag im Feld `qr_src` der `dashboard_data` (Base64-Data-URI eines PNG).
  Der Endpunkt `customer_portal/door_opener_qr_code/` ist beim Betreiber per Feature-Flag (`door_opener_qr_code: false`)
  abgeschaltet und liefert 403/404. Die App zeigt deshalb `qr_src` und nutzt den Endpunkt nur als Rückfall.
- **Parkvorgänge:** Es gibt **keine Historie** abgeschlossener Vorgänge. Verfügbar sind nur laufende (`open_parking_sessions`),
  beendete aber noch nicht abgerechnete (`unpaid_parking_sessions` mit Ein- und Ausfahrt) und danach die Rechnungen (PDF).
- **Rechnungen:** `costs` ist bei aktuellen Rechnungen ein Objekt, bei archivierten ein Array; die Modelle behandeln beides.
- Beträge kommen teils als String, teils als Zahl; Datumswerte in mehreren Formaten (siehe `Models.swift`, `APIDate`).
- Feature-Flags des Portals (z. B. `enable_contract_creation_dashboard`, `enable_ppu`, `enable_external_billing`) bestimmen,
  was der Betreiber freigeschaltet hat.

## Bekannte Grenzen
- Zahlungsmittel hinterlegen, neue Verträge buchen und Registrierung laufen im eingebetteten Web-Portal.
- Die Kennzeichen-Verwaltung und der Vertrags-QR-Code sind aus dem Portal-Code abgeleitet und noch nicht mit einem echten Konto verifiziert.
- Das `.xcodeproj` ist generiert und gitignored; nach neuen Dateien `xcodegen generate` ausführen.

## Hinweis
Die API ist nicht öffentlich dokumentiert; Endpunkte wurden aus dem Web-Portal abgeleitet und
können sich ändern. Für eine Veröffentlichung im App Store braucht es die Zustimmung des Betreibers.
`credentials.txt` (lokal, gitignored) enthält Zugangsdaten und darf nie eingecheckt werden.
