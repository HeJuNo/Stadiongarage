# Stadiongarage – Arbeitsregeln

## Verifikation im Simulator (verbindlich)
- Jede Änderung an der App (UI, Logik, Netzwerk) wird **im Simulator auf dem „iPhone 18 Pro“** geprüft, bevor sie als fertig gemeldet, committet oder gepusht wird.
- Nur ein Typecheck/Build genügt nicht. Die App wird gestartet und die betroffenen Screens werden angesehen (Screenshot via `xcrun simctl io <UDID> screenshot`).
- Demo-Modus für Tests: Launch-Argumente `-demo -demoLoggedIn` (optional `-tabDashboard`).
- Projekt vorher mit `xcodegen generate` neu erzeugen (neue Dateien), Build mit `xcodebuild … -destination 'platform=iOS Simulator,name=iPhone 18 Pro'`.
- Kann etwas nicht im Simulator geprüft werden (z. B. echte API ohne Login), das ausdrücklich so melden – nicht als „getestet“ ausgeben.
