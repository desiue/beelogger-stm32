# Payload: was in einer LoRa-Nachricht steht

[← Übersicht](README.md)

Stand: 08.11.2026 · gilt für: STM32 261107 (Uplink identisch mit 260705 und ATmega 250326/261107) ·
geprüft gegen Code: Commit 325d02b (danach bis 9a536c5 in `src/` nur Kommentare, geprüft 19.11.2026) (`src/STM32_LORA.ino`, `prep_payload()`, `onEvent()`; · Code-Änderungen danach (Sendeplan d3b1d87/03b4724/f2d7d3a, Include-Fix bb70cf4, BME280-Filter e5c87d0, `l_ID` 261122 a3eb246): Durchsicht 18.12.2026 nach Stichwörtern, Widersprüche berichtigt, nicht Zeile für Zeile neu geprüft
`docs/ttn/payload_decoder_ttn.js`, `server/lora_downlink.php`)

Überblick: [architektur.md](architektur.md)

```mermaid
flowchart LR
  L[Logger] -->|"FPort 1: 9–28 Byte Messwerte"| T[TTN<br/>Payload-Decoder]
  T -->|"Webhook (JSON)"| S[Server<br/>beelogger_log.php]
  K[TTN-Konsole / API] -.->|"FPort 10: 1 Byte Intervall"| L
  S -.->|"FPort 11: 7 Byte Uhr + Intervall<br/>(lora_downlink.php)"| L
```

## Übersicht der Ports

| Richtung | FPort | Länge | Inhalt |
|---|---|---|---|
| Uplink (Logger → Server) | 1 | 9–28 Byte | Messwerte, Header am Ende |
| Downlink (Server → Logger) | 10 | 1 Byte | Fern-Intervall in Minuten |
| Downlink (Server → Logger) | 11 | 7 Byte | Serverquittung: Uhrzeit + Intervall |
| Downlink (TTN-Konsole → Logger) | 12 | 3–51 Byte | Sendeplan-Kommandos (F4, ab 261119), siehe [fern_einstellungen.md](fern_einstellungen.md) |

Alle Mehrbyte-Werte sind **big endian** (höchstwertiges Byte zuerst).

## Uplink FPort 1

### Aufbau

Die Nachricht besteht aus den Messwerten, die tatsächlich vorhanden sind, und am **Ende** einem
**2-Byte-Header**. Jedes gesetzte Bit im Header sagt: dieses Feld ist dabei. Die Felder stehen in der
Reihenfolge der Bitnummern hintereinander. Fehlt ein Sensor, fehlt sein Feld, und das Bit ist 0.

| Bit | Feld (Decoder) | Byte | Typ | Umrechnung | Wann dabei |
|---|---|---|---|---|---|
| 0 | `TempOut` | 2 | int16 | ÷ 100 → °C | Außentemperatur vorhanden |
| 1 | `FeuchteOut` | 1 | uint8 | % | Außenfeuchte vorhanden |
| 2 | `VBatt` | 2 | uint16 | ÷ 1000 → V | immer |
| 3 | `VSolar` | 2 | uint16 | ÷ 1000 → V | immer |
| 4 | `Licht` | 2 | uint16 | Lux (max. 65500) | Lichtsensor vorhanden |
| 5 | `Gewicht` | 2 | int16 | ÷ 100 → kg | immer (Waage 1) |
| 6 | `TempIn` | 2 | int16 | ÷ 100 → °C | Beutensensor 1, bei 3–4 Waagen nur mit `Beute1` > 0 (`src/STM32_LORA.ino:565`) |
| 7 | `FeuchteIn` | 1 | uint8 | % | Beutensensor 1, wie `TempIn`, nur mit Feuchtesensor (`src/STM32_LORA.ino:565`) |
| 8 | `Gewicht2` | 2 | int16 | ÷ 100 → kg | ab 2 Waagen |
| 9 | `TempIn2` | 2 | int16 | ÷ 100 → °C | Beutensensor 2, nur bei 2 Waagen |
| 10 | `FeuchteIn2` | 1 | uint8 | % | Beutensensor 2, nur bei 2 Waagen |
| 11 | `Gewicht3` | 2 | int16 | ÷ 100 → kg | ab 3 Waagen |
| 12 | `Gewicht4` | 2 | int16 | ÷ 100 → kg | 4 Waagen |
| 13 | `Aux1` | 2 | uint16 | ÷ 10 → hPa | Luftdrucksensor vorhanden |
| 14 | `Service` | 1 | uint8 | siehe unten | immer |
| 15 | `Aux3` | 4 | uint32 | Sketch-ID, z. B. 261107 | jeder 10. Uplink |

Hinweise:
- Gewichte haben **2 Byte** in 1/100 kg, also −327,68 bis 327,67 kg. Die Kommentare im Code
  („3 bytes“) sind veraltet, Firmware und Decoder nutzen 2 Byte.
- `Service` setzt die Firmware als `int8_t` ein, über 255 wird es 255. Der Decoder liest das Byte
  vorzeichenlos (0–255), ein eigener Decoder sollte das auch tun.
- Die Firmware nennt das Bit 15 `TYPE_AUX2`, der Decoder legt den Wert als `Aux3` ab.
- Die Sketch-ID geht mit, wenn der Frame-Counter durch 10 teilbar ist (`LoRaSeqCounter % 10 == 0`).
  In 260705 stand dort `LMIC.seqnoUp % 10`. Das war zu diesem Zeitpunkt noch 0, und die ID ging in
  **jedem** Uplink mit (siehe [entwicklung.md](entwicklung.md)).

### Beispiel: Quad (4 Waagen), Außensensor, ohne Licht und Luftdruck

Werte: 8,50 °C, 81 %, Akku 4,012 V, Solar 5,230 V, Waagen 42,17 / 38,90 / −0,25 / 51,03 kg, Service 0.

```
03 52  51  0F AC  14 6E  10 79  0F 32  FF E7  13 EF  00  59 2F      (18 Byte)
TempOut  │  VBatt  VSolar  Gew.1  Gew.2  Gew.3  Gew.4  │   Header
      FeuchteOut                                     Service
```

- `03 52` = 850 → 8,50 °C
- `FF E7` = −25 (Zweierkomplement) → −0,25 kg
- Header `59 2F` = 0101 1001 0010 1111b → Bits 0, 1, 2, 3, 5, 8, 11, 12, 14

Derselbe Uplink als jeder 10. mit Sketch-ID: vor dem Header kommt `00 03 FB F3` (= 261107), der Header
wird `D9 2F` (Bit 15 dazu), zusammen 22 Byte.

Der Decoder in TTN macht daraus:

```json
{"TempOut":8.5,"FeuchteOut":81,"VBatt":4.012,"VSolar":5.23,"Gewicht":42.17,"Gewicht2":38.9,
 "Gewicht3":-0.25,"Gewicht4":51.03,"Service":0,"Aux3":261107}
```

(beide Beispiele mit `docs/ttn/payload_decoder_ttn.js` unter Node.js nachgeprüft)

**Weitere Prüfwerte** für einen eigenen Decoder (echte Uplinks älterer Firmware, Format gleich, mit dem
Decoder oben am 10.11.2026 nachgeprüft):

| Payload (hex) | Header | Ergebnis |
|---|---|---|
| `04B26410111259001410010F3B117F109827940B00038537F93F` (26 Byte) | F93F | Quad mit allen Feldern: TempOut 12,02; FeuchteOut 100; VBatt 4,113; VSolar 4,697; Licht 20; Gewicht 40,97 / 38,99 / 44,79 / 42,48; Aux1 1013,2 hPa; Service 11; Aux3 230711 |
| `09C52B0FCE01150100281C0100035CA6E02F` (18 Byte) | E02F | eine Waage mit Luftdruck (Testpayload von beelogger.de): TempOut 25,01; FeuchteOut 43; VBatt 4,046; VSolar 0,277; Gewicht 2,56; Aux1 1026,8; Service 1; Aux3 220326 |
| `042010591237115C0F7C000000000800000001D92D` (21 Byte) | D92D | ohne FeuchteOut (Bit 1 aus): TempOut 10,56; VBatt 4,185; VSolar 4,663; Gewicht 44,44 / 39,64 / 0 / 0; Service 8; Aux3 1 |

**Selbst prüfen:** In der TTN-Konsole unter *Live data* steht bei jedem Uplink das Feld `frm_payload`
(Base64) und darunter `decoded_payload`. Im seriellen Monitor (9600 Baud) gibt die Firmware jedes Byte
dezimal aus (`temperature:`, `batt.:` …).

### Service-Feld

| Wert | Bedeutung |
|---|---|
| 0 | erster Zyklus nach einem Reset |
| 1 – ca. 12 | Wachzeit in s des letzten normalen Messzyklus |
| ca. 15 – 80 | Wachzeit in s des letzten Sendezyklus |
| 99 | Arbeitsschalter erkannt (Durchsicht am Volk) |

Der Server behandelt 99 besonders: Er speichert sofort und unterdrückt den Schwarmalarm
(siehe [server.md](server.md)).

### Länge und Sendezeit

Kleinste Nachricht: Akku, Solar, Gewicht, Service, Header = 9 Byte. Ein Quad mit Außensensor hat
18 Byte, mit Sketch-ID 22 Byte. Am längsten wird ein Duo mit allen Sensoren und Sketch-ID: 28 Byte. LoRaWAN legt 13 Byte Rahmen dazu. Bei SF7/125 kHz dauert ein
Uplink damit etwa 72–82 ms. Bei 5 min Intervall sind das 288 Uplinks und etwa 21 s Sendezeit pro Tag (Quad mit Außensensor, [Rechnung](lorawan.md)),
unter der TTN-Grenze von 30 s.

## Downlink FPort 10: Fern-Intervall

1 Byte, Minuten.

| Wert | Wirkung |
|---|---|
| `0` | Fern-Intervall aus, der Logger rechnet wieder selbst (Tag/Nacht/Winter) |
| 5 – 180 | feste Minuten, auf 5 abgerundet |

Auch `server/lora_downlink.php` sendet FPort 10, wenn der Aufruf kein `Z=2` enthält (mit dem Höchstwert des Servers, siehe [server.md](server.md)).

Beispiel: 15 min = `0F`, in der TTN-Konsole unter *Messaging → Downlink*: FPort 10, Payload `0F`.
Über die TTN-API ist `frm_payload` Base64, also `"Dw=="`. Im seriellen Monitor erscheint `DL Port 10: 15`.
Der Wert bleibt im RTC-Backup-Register erhalten, auch über den Tiefschlaf hinweg, nicht aber
über einen Stromausfall. Details: [intervalle.md](intervalle.md).

## Downlink FPort 11: Serverquittung (Uhr + Intervall)

7 Byte, gesendet von `server/lora_downlink.php` (siehe [server.md](server.md)), nur wenn der Aufruf `Z=2`
enthält. Das Skript sendet, wenn sich das Intervall ändert, die Uhr heute noch nicht gestellt wurde, nach einem
Wechsel Sommer-/Winterzeit oder nach einem Neustart des Loggers.

| Byte | Inhalt |
|---|---|
| 0 | unteres Byte des Frame-Counters des Uplinks, zu dem der Downlink gehört |
| 1–4 | Empfangszeit dieses Uplinks: Ortszeit als Unixzeit: UTC + 3600 s (MEZ), in der Sommerzeit + 7200 s (MESZ), wie die WLAN-Antwort; `0` = keine Zeit |
| 5 | Abstand der letzten beiden Uplinks in Minuten, `0` = unbekannt |
| 6 | Messintervall in Minuten (5–60), `0` = unverändert |

So wertet der Logger aus (`onEvent()`, `EV_TXCOMPLETE`):
- Byte 0 = eigener Frame-Counter: Uhr auf Byte 1–4 (+1 s für das Empfangsfenster).
- Byte 0 = eigener Frame-Counter − 1 (Downlink kam erst nach dem nächsten Uplink an) und Abstand > 0:
  Uhr auf Byte 1–4 + Abstand.
- Sonst bleibt die Uhr unverändert.
- Byte 6 zwischen 5 und 60: neues Fern-Intervall, auf 5 abgerundet.

Beispiel: Uplink mit FCnt 42 (`2A`), empfangen am 08.11.2026 14:50:00 UTC = 15:50:00 MEZ (Winterzeit, + 3600 s),
Abstand 10 min, Intervall 10 min:

```
2A  6A F0 9A 28  0A  0A        Base64: KmrwmigKCg==
```

Serieller Monitor: `DL Port 11: 42 1794153000 10 10`, danach `Uhr gestellt`.

Die ATmega-Version zeigt beide Downlinks nur an und wertet sie nicht aus.
