# iPad-Dashboard

Native iPad-App (SwiftUI) als Wand-Dashboard: Apple Home (HomeKit), Wetter (WeatherKit), später Apple Music und Sperrbildschirm-Widgets.

## Version 1 kann

- **Home:** alle Räume deines Zuhauses mit Licht (Ein/Aus, Helligkeit), Steckdosen, Schaltern, Temperatur- und Luftfeuchtesensoren und Heizungsthermostaten (Ist-Temperatur, Soll-Temperatur mit +/−). Szenen als Knöpfe oben. Werte aktualisieren sich live.
- **Wetter:** aktuell, 12 Stunden, 7 Tage für deinen Standort.
- **Dashboard-Modus:** Knopf oben rechts (Sonne). Solange er an ist und die App offen ist, sperrt das iPad nicht automatisch.

## Einrichten auf dem Mac

1. XcodeGen installieren (erzeugt das Xcode-Projekt aus `project.yml`):
   ```
   brew install xcodegen
   ```
2. Repository klonen und Projekt erzeugen:
   ```
   git clone <repo-url>
   cd ipad-dashboard
   xcodegen generate
   open Dashboard.xcodeproj
   ```
3. In Xcode: Ziel **Dashboard** › **Signing & Capabilities**
   - **Team:** dein Developer-Team wählen.
   - **Bundle Identifier:** auf etwas Eigenes ändern, z. B. `de.deinname.dashboard` (muss weltweit eindeutig sein).
   - Prüfen, dass **HomeKit** und **WeatherKit** als Capabilities aufgeführt sind.
4. **WeatherKit freischalten** (einmalig): Auf [developer.apple.com › Certificates, IDs & Profiles › Identifiers](https://developer.apple.com/account/resources/identifiers/list) deine App-ID öffnen und bei **Capabilities** *und* **App Services** jeweils **WeatherKit** anhaken, speichern. Es kann bis zu 30 Minuten dauern, bis Wetterdaten kommen.
5. iPad per Kabel anschließen, als Ziel wählen und auf ▶︎ klicken. Beim ersten Mal auf dem iPad **Einstellungen › Datenschutz & Sicherheit › Entwicklermodus** aktivieren.
6. Beim Start der App den Zugriff auf **Home** und **Standort** erlauben.

Tipp: Damit du `xcodegen generate` nicht nach jedem Update ausführen musst, reicht es, das nur zu tun, wenn neue Dateien dazukommen.

## Als Wand-Dashboard nutzen (ohne Entsperren bedienbar)

1. iPad dauerhaft ans Netzteil.
2. **Einstellungen › Bedienungshilfen › Geführter Zugriff** einschalten und einen Code festlegen.
3. Dashboard-App öffnen, Dashboard-Modus an, dann dreimal die obere Taste (bzw. Home-Taste) drücken › **Starten**.

Das iPad bleibt jetzt dauerhaft in der App, der Bildschirm geht nicht aus, und alles ist ohne Entsperren bedienbar. Beenden: wieder dreimal drücken und Code eingeben.

## Grenzen

- HomeKit funktioniert nur, solange die App im Vordergrund ist (Vorgabe von Apple).
- Rollos, Schlösser usw. werden noch nicht angezeigt; können ergänzt werden.

## Nächste Schritte

- Version 2: Apple Music (MusicKit) mit AirPlay-Auswahl.
- Version 3: Sperrbildschirm-Widgets (Wetter, Raumklima).
