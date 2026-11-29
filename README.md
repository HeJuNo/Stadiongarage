# Stadiongarage – iOS-App

Native SwiftUI-App (iOS 17+) für das Arivo-Serviceportal https://stadiongarage.arivo.app.
Sie spricht direkt mit derselben API wie das Web-Portal.

## Funktionen
- **Garagen**: Karte und Parkprodukte mit Preisen (öffentlich, live), Route planen
- **Login** per E-Mail-Code (wie im Portal), Token im Schlüsselbund
- **Übersicht**: offene Kosten, aktuelle Parkvorgänge, Verträge (kündigen), Vertragsanfragen, QR-Zutrittskarte
- **Fahrzeuge**: Kennzeichen hinzufügen/löschen, Beschreibung, Pay-per-Use ein/aus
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

## Hinweis
Die API ist nicht öffentlich dokumentiert; Endpunkte wurden aus dem Web-Portal abgeleitet und
können sich ändern. Für eine Veröffentlichung im App Store braucht es die Zustimmung des Betreibers.
