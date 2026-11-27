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

## Starten
`Stadiongarage.xcodeproj` in Xcode öffnen → unter *Signing & Capabilities* eigenes Team wählen → Run.
Launch-Argument `-demo` startet direkt im Demo-Modus.

## Hinweis
Die API ist nicht öffentlich dokumentiert; Endpunkte wurden aus dem Web-Portal abgeleitet und
können sich ändern. Für eine Veröffentlichung im App Store braucht es die Zustimmung des Betreibers.
