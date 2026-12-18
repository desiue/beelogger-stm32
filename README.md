# beelogger STM32 – LoRaWAN-Firmware (PlatformIO)

Die beelogger-Firmware **STM32_LORA_260705** von [beelogger.de](https://beelogger.de) als PlatformIO-Projekt für VS Code, mit Erweiterungen. Gefundene Fehler werden behoben und dokumentiert, damit die beelogger-Entwickler sie übernehmen können.

**Download für die Arduino IDE:** [beelogger_STM32_LORA_261119.zip](https://github.com/desiue/beelogger-stm32/releases/download/STM32_LORA_261119/beelogger_STM32_LORA_261119.zip) ([Release](https://github.com/desiue/beelogger-stm32/releases/tag/STM32_LORA_261119)) – Sketch-Ordner wie bei beelogger.de, ohne Schlüssel. Neu gegenüber 261107: Sendeplan und Fern-Einstellungen per Downlink ([Übersicht](docs/fern_einstellungen.md)); die OTAA-Anleitung (PDF) liegt nicht im ZIP, sie steht unter [docs/ttn/](docs/ttn/STM32_LORA_OTAA_Einrichtung_261107.pdf). Neu bauen mit `scripts/lieferpaket.sh`. Beim Update die `Config_LORA.h` aus dem neuen Paket nehmen und nur Schlüssel und Namen aus der alten übertragen (eine alte Config mit `#include <lmic.h>` bricht in der Arduino IDE beim Linken ab, siehe [bauen_flashen.md](docs/bauen_flashen.md)).

**Übersicht: was geht wohin** (Einzelheiten in [Architektur](docs/architektur.md))

```mermaid
flowchart LR
  subgraph Logger["beelogger (STM32 oder ATmega)"]
    F[Firmware<br/>bauen_flashen.md]
  end
  F -->|"Uplink FPort 1 (Messwerte)"| T[TTN<br/>ttn_einrichten.md]
  T -->|Webhook| C[Community-Server<br/>beelogger_log.php]
  T -->|"Webhook 2 (optional)"| E[eigener Server<br/>server.md]
  T -.->|"Downlink FPort 10 (Intervall, von Hand)"| F
  E -.->|"Downlink FPort 11 (Uhr + Intervall)"| T
```
## Wo fange ich an?

| Ich will … | Seite |
|---|---|
| verstehen, wie die Daten vom Logger zum Server und zurück laufen | [Architektur](docs/architektur.md) |
| die Firmware auf einen STM32-Logger bringen | [Bauen und flashen](docs/bauen_flashen.md) |
| den Logger in TTN anlegen | [TTN einrichten](docs/ttn_einrichten.md) |
| wissen, ob ABP oder OTAA | [ABP oder OTAA](docs/abp_otaa.md) |
| Uhrzeit und Intervall vom eigenen Server schicken | [Server](docs/server.md) |
| einen ATmega-Logger (Universal 1.x, beeloggerSMD) | [ATmega](atmega_lora/README.md) |
| einen Fehler finden | [Häufige Fehler](docs/haeufige_fehler.md), [Fehlersuche](docs/fehlersuche.md), [Häufige Fragen](docs/fragen.md) |

**Alle Seiten, Änderungen gegenüber dem Original, Dateien im Repo:** [Dokumentation – Übersicht](docs/README.md)

**Doku zum Repo (mit Suche):** <https://desiue.github.io/beelogger-stm32/> – Stand `main`.

## Kurz gesagt

- Kompatibel zum Original 260705: Messablauf (ohne Sendeplan), Waagenzahl, Payload und beelogger-Server bleiben gleich.
- Neu: Sendeintervall per Downlink, Sendeplan per Downlink FPort 12 (nur Black Pill, ab 261119, [Fern-Einstellungen](docs/fern_einstellungen.md)), OTAA neben ABP, Fehlerkorrekturen; BluePill und BlackPill.
- Keine Schlüssel im Repo, nur Vorlagen `*.example` ([Schlüssel](docs/README.md#schlüssel)).

## Lizenz

Firmware: (C) R. Schick – beelogger.de, **GNU GPL v3 oder später**, Änderungen unter derselben Lizenz ([`LICENSE`](LICENSE), [Einzelheiten](docs/lizenz.md)). Kein offizielles Projekt von beelogger.de. Original: https://beelogger.de

Stand der Arbeit: [Entwicklung → Stand](docs/entwicklung.md#stand).
