# Zirkel

Eine kleine macOS-App, die **GeoGebra Classic** in ein eigenes Fenster packt und um eine
**KI-Zeile** ergänzt: Man stellt der KI eine Aufgabe, sie rechnet still im CAS, zeichnet bei
Bedarf in die Konstruktion und erklärt den Lösungsweg – direkt neben dem Graphen.

Die KI-Eingabe liegt dabei genau über GeoGebras eigener Eingabezeile, die Lösung erscheint als
Karte darunter. Dazu gibt es einen **Prüfungsmodus** (Vollbild, mitzählendes Protokoll).

## Aufbau

| Datei | Zweck |
|-------|-------|
| `app/Zirkel.swift` | Das macOS-Fenster (WKWebView) + Menüs; startet den lokalen Dienst und zeigt dessen Seite. |
| `app/server.js` | Lokaler Node-Server (nur `127.0.0.1`). Liefert die Seite aus und reicht KI-Fragen an die Claude-CLI weiter. |
| `app/seite.html` | Die eigentliche Oberfläche: eingebettetes GeoGebra, KI-Zeile, Lösungskarte, Prüfungsmodus. |
| `app/icon.svg` | App-Icon. |
| `app/bauen.sh` | Baut `Zirkel.app` aus diesem Ordner. |

## Voraussetzungen

- **macOS 12+** mit Xcode-Kommandozeilenwerkzeugen (`swiftc`)
- **Node.js** (unter `/usr/local/bin/node` oder `/opt/homebrew/bin/node`)
- **Claude Code CLI** (`claude`) – wird für die KI-Antworten lokal aufgerufen

## Bauen & Starten

```bash
cd app
./bauen.sh          # erzeugt ../Zirkel.app
open ../Zirkel.app
```

Die App startet den lokalen Dienst selbst; es wird kein Schlüssel und keine Cloud benötigt –
die KI läuft über die lokal installierte Claude-CLI.

## Datenschutz

Der Server lauscht ausschließlich auf `127.0.0.1` und nimmt Anfragen nur mit einem
Zufallstoken an, das beim Start in die ausgelieferte Seite eingesetzt wird. Es werden keine
Daten nach außen geschickt außer dem, was GeoGebra selbst von seinem CDN lädt.
