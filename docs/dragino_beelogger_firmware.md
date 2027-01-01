# Dragino LSN50 v2 mit eigener Firmware: 4 Waagen, Akku, Solar, Arbeitsschalter

[← Übersicht](README.md) · [Dragino mit Original-Firmware](dragino_lsn50.md)

Stand: 01.01.2027 · gilt für: Dragino LSN50 v2 mit eigener Firmware „beelogger“ (Betriebsart `AT+MOD=10`), EU868 ·
geprüft am Gerät (zwei Testgeräte) am 02.12., 17.12.2026 und 01.01.2027 · geprüft gegen Code: Bau-Repo `lokal/dragino-firmware/gcc-bau`
(nicht öffentlich), Commit 81f6cd3. Zeilen mit „ungetestet“ sind nicht am Gerät nachvollzogen.

**Das ist ein Experiment an einem Testgerät, kein Produkt zum Nachbauen.** Die Firmware und ihre Binärdateien werden hier
nicht veröffentlicht: Das Weitergaberecht am Dragino-Quellcode und der Flash-Weg ohne Verlust der Werksschlüssel
sind nicht geklärt. Diese Seite beschreibt Aufbau, Datenformat und Verhalten, damit Messwerte und Formatter
nachvollziehbar sind. Mit der Original-Firmware (eine Waage) siehe [dragino_lsn50.md](dragino_lsn50.md).

## Was die Firmware anders macht

Die Original-Firmware liest nur eine Waage (HX711, Kanal A). Die eigene Betriebsart `MOD=10` liest:

- bis zu **4 Waagen** über 2 HX711 (je Kanal A und B), gemeinsamer Takt PA11, Daten PB12 und PB13,
- einen **DS18B20** (PB3),
- die **Akkuspannung** an PA0 und die **Solarspannung** an PA1 (Teiler vor den Eingängen),
- einen **Arbeitsschalter** an PB14 (Durchsicht am Volk),
- die **aktive Zeit** des vorigen Zyklus (Feld `Service`, wie `time_on` beim STM32-beelogger).

Sie ist für einen Aufbau wie beim beelogger gedacht: 18650-Akku, Solarlader, Spannungsregler statt der
nicht aufladbaren Li-SOCl2-Zelle. Die Messung selbst: gemeinsamer Takt, je Kanal 5 Wandlungen verworfen und 10 gelesen,
sortiert, Mittel aus den mittleren 8; ein fehlender HX711 fällt heraus. Seit Bau 81f6cd3 gilt eine Zeitgrenze von
2,5 s je Wandlung (vorher 1 s), und eine abgebrochene Messreihe wird bis zu 2 × wiederholt (`beelogger.c:9,31`).

## Verdrahtung

![Verdrahtung Dragino LSN50 v2 mit 2 HX711, 4 Waagen, DS18B20 und Arbeitsschalter](dragino/verdrahtung_4waagen.png)

| Signal | Anschluss | Klemme |
|---|---|---|
| HX711 Nr. 1 Daten (Waage 1 = A, Waage 2 = B) | PB12 | 20 |
| HX711 Nr. 2 Daten (Waage 3 = A, Waage 4 = B) | PB13 | 21 |
| beide HX711 Takt | PA11 | 23 |
| DS18B20 Daten | PB3 | 8 |
| Akku (Teiler 1:2) | PA0 | 2 |
| Solar (Teiler 1:3) | PA1 | 3 |
| Arbeitsschalter nach GND (kein Widerstand nötig) | PB14 | 18 |
| HX711 Versorgung 5 V, Masse | +5V / GND | 14 / 15 |

Die Klemmennummern sind die des Pinbilds „LSN50 v2“ im Handbuch (siehe Hinweis zum Abzählen in
[dragino_lsn50.md](dragino_lsn50.md#9-verdrahtung)). Ob der Teiler für PA0/PA1 am Gerät stimmt, ist ungetestet:
am Testgerät zeigte `Akku(PA0)` 0,000 V, weil der Teiler noch nicht angeschlossen war.

**Betrieb mit der Original-Batterie (Li-SOCl2, 3,6 V), ohne Teiler:** Der Formatter nimmt dann die vom Chip gemessene
Versorgungsspannung (Byte 0–1) als `VBatt`. An der Firmware ist dafür nichts zu ändern. Am 30.12.2026 standen in den
Paketen 3,598 V (Gerät 2) und 3,612 V (Gerät 1). Am Server gehören dazu die Schwellen 3,4 / 3,55 V, siehe
[dragino_lsn50.md](dragino_lsn50.md#akku-anzeige-auf-dem-beelogger-server-anpassen). Mit Akku und Spannungsregler
zeigt VDD nur die Reglerspannung, dann ist der Teiler an PA0 nötig.

## Datenpaket `MOD=10` (FPort 2, 18 Byte)

| Byte | Inhalt |
|---|---|
| 0–1 | Versorgung VDD in mV (der Formatter nimmt sie als `VBatt`, solange PA0 unter 2,0 V liegt) |
| 2–3 | DS18B20 in 1/10 °C, mit Vorzeichen (0x7FFF = kein Fühler) |
| 4–5 | Akku (PA0) in mV |
| 6 | Status: Betriebsart − 1 in Bit 2–6, **Bit 7 = Arbeitsschalter** |
| 7–8 | Solar (PA1) in mV |
| 9–16 | Gewicht 1–4 als int16 in 1/100 kg (0x8000 = kein Wert) |
| 17 | aktive Zeit des **vorigen** Zyklus in s (höchstens 255, nach Neustart 0) |

Bis zum Bau am 17.12.2026 abends war das Paket 17 Byte lang (ohne Byte 17); der Formatter versteht beide Längen.

Formatter für TTN (Anwendung → Payload formatters → Uplink, Custom JavaScript). Er versteht `MOD=5` und `MOD=10`
und liefert die beelogger-Feldnamen (`TempOut`, `VBatt`, `VSolar`, `Gewicht` bis `Gewicht4`, `Service`):

```javascript
function decodeUplink(input) {
  var b = input.bytes;
  if (input.fPort !== 2 || b.length < 7) {
    return { data: {}, warnings: ["kein Messwert-Uplink (FPort " + input.fPort + ", " + b.length + " Byte)"] };
  }
  var mode = ((b[6] & 0x7C) >> 2) + 1;
  var data = {};
  var t = ((b[2] << 24) >> 16) | b[3];           // vorzeichenbehaftet
  if (t !== 0x7FFF && t >= -550 && t <= 1250) data.TempOut = t / 10;

  if (mode === 5 && b.length >= 11) {            // Original-Firmware, 1 Waage
    data.VBatt = ((b[0] << 8) | b[1]) / 1000;
    data.Gewicht = ((b[9] << 24) | (b[10] << 16) | (b[7] << 8) | b[8]) / 1000;
    return { data: data };
  }
  if (mode === 10 && b.length >= 17) {           // eigene Firmware, 4 Waagen
    var akku = (b[4] << 8) | b[5];               // PA0 mal Teiler
    if (akku < 2000) akku = (b[0] << 8) | b[1];  // kein Teiler an PA0: Versorgung VDD = Batterie
    data.VBatt = akku / 1000;
    data.VSolar = ((b[7] << 8) | b[8]) / 1000;
    if (b[6] & 0x80) data.Service = 99;          // Arbeitsschalter
    else if (b.length >= 18) data.Service = b[17];  // aktive Zeit des vorigen Zyklus in s
    var namen = ["Gewicht", "Gewicht2", "Gewicht3", "Gewicht4"];
    for (var i = 0; i < 4; i++) {
      var g = ((b[9 + 2 * i] << 24) >> 16) | b[10 + 2 * i];
      if (g !== -32768) data[namen[i]] = g / 100;
    }
    return { data: data };
  }
  return { data: {}, warnings: ["Betriebsart " + mode + " / " + b.length + " Byte nicht vorgesehen"] };
}
```

Der Formatter gehört in die **Anwendung** (Application-Link), nicht ins einzelne Gerät. Beim Tausch zuerst den alten
sichern. Am 17.12.2026 hatte die Anwendung noch die Fassung ohne Bit 7: Der Arbeitsschalter hätte dann keinen
`Service` 99 am Server ausgelöst; nach dem Tausch kam er an (Server `Quad10`, Zeile 22:07).

### Feld `Service` bei der Dragino

Beim STM32-beelogger ist `Service` die Einschaltzeit in Sekunden ([payload.md](payload.md#service-feld)). Die Dragino
liefert dafür die **aktive Zeit des vorigen Zyklus**: von `Send()` bis die LoRaMAC-Schicht frei ist (kein Senden, kein
Empfangsfenster), ganze Sekunden, höchstens 255. Der Wert steht im **nächsten** Uplink (Byte 17); nach einem Neustart ist
er 0. `Service = 99` bleibt dem Arbeitsschalter vorbehalten.

Gemessen am 17.12.2026 (Server, Zeile = Zeitstempel des Uplinks): Gerät 2 `Quad10` 23:23 → 11 s, 23:33 → 8 s, 23:43 → 9 s;
Gerät 1 `Quad11` 23:44 → 13 s (erster Uplink nach dem Join 23:34: 0 s). Ob die Sekunden mit dem Seriell-Log
übereinstimmen, ist nicht Zeile für Zeile verglichen.

## AT-Befehle der Betriebsart

Terminal wie in [dragino_lsn50.md](dragino_lsn50.md) (9600 Baud, CR+LF). Nach `AT+MOD=10` mit `ATZ` neu starten.

| Befehl | Wirkung |
|---|---|
| `AT+MOD=10` | Betriebsart beelogger (1–10 erlaubt) |
| `AT+BWANZ=1..4` | Zahl der Waagen |
| `AT+BWTARA=n` | Tara der Waage n (0 = alle), bei **leerer** Waage |
| `AT+BWKAL=n,gramm` | Kalibrieren mit aufgelegtem Prüfgewicht (Gramm) |
| `AT+BWSKAL=n,wert` | Skalierung (Rohwert je kg) direkt setzen |
| `AT+BWTEIL=akku,solar` | Teilerfaktoren für PA0/PA1 (Vorgabe 2,0 / 3,0) |
| `AT+BWMESS` | alle Waagen, Akku und Solar einmal messen und anzeigen; seit Bau 81f6cd3 auch „Wiederholungen“ (`beelogger.c:236`, Anzeige am Gerät ungetestet) |
| `AT+BWSCHALT=min` | Höchstdauer der Pause beim Arbeitsschalter, 5–240 min; `=?` liest zurück |

Beispiel Kalibrierung (Gerät 2, 17.12.2026): `AT+BWTARA=0` (alle leer), dann je Waage 11,000 kg auflegen und
`AT+BWKAL=n,11000`. Ergebnis Skalierung W1 22640,4 · W2 5527,8 · W3 22649,3 · W4 5706,9; Kontrolle 10,99 bis 11,00 kg,
unbelastete Waagen 0,00 kg. Die vier Werte blieben nach dem Flash erhalten (`AT+BWTARA=?`, 17.12. 22:00).
Skalierung und Tara gelten nur für diese Zelle und diesen Aufbau.

Die Tara-Werte sind Rohwerte des HX711 (Gerät 2: W1 27984, W2 12943, W3 21137, W4 8598). Wenn die Waage schon belastet ist,
gibt es die Direktform `AT+BWTARA=n,rohwert` (so bei Gerät 1, siehe unten).

## Arbeitsschalter (Durchsicht am Volk)

Wie beim STM32-beelogger: Schalter zwischen PB14 (Klemme 18) und GND.

1. Schalter an (2 s entprellt): LED PA8 blinkt 4 × kurz, sofort ein Uplink mit Status-Bit 7, der Formatter macht
   daraus `Service = 99`. Der Server speichert dann sofort und unterdrückt den Schwarmalarm
   ([payload.md](payload.md#service-feld)).
2. Solange der Schalter an ist, lässt die Firmware die regelmäßigen Uplinks aus (Seriell: „Uplink ausgelassen“).
3. Schalter aus **oder** `AT+BWSCHALT` Minuten abgelaufen: normaler Takt, auch wenn der Schalter an bleibt.

**Die Höchstdauer ist einstellbar** (`AT+BWSCHALT`, 5–240 min, im EEPROM). Für die Durchsicht mehrerer Völker mit
Honigräumen reichen 30 min nicht: Vorgabe der Firmware ist **120 min** (Bau b795e12, auf Gerät 2 geflasht 17.12.2026 22:25,
danach `AT+BWSCHALT=?` „120 min, PB14 aus“). `AT+INTMOD1`
wirkt in `MOD=10` nicht auf PB14. Dauerstrom bei geschlossenem Schalter ca. 80 µA (Pull-up, Richtwert, nicht gemessen).

Abnahme am Testgerät, 17.12.2026 (Seriell-Log und Server `Quad10`, Uhrzeit MEZ):

| Prüfpunkt | Messung |
|---|---|
| Schalter offen: Pegel | `AT+BWSCHALT=?` „PB14 aus“ (keine Pull-down-Widerstände auf der Platine) |
| Schalter an | 22:07:13 „Arbeitsschalter an“, LED blinkte |
| Sofort-Uplink | Sendung 22:07:16, Server-Zeile 22:07:00 mit Service 99 |
| Takt ausgelassen | 22:10:11 „Uplink ausgelassen“, kein Server-Eintrag |
| Schalter aus | 22:11:50 „Arbeitsschalter aus“ |
| Pausenende nach Höchstdauer | **ungetestet** (Vorgabe 120 min, Gerät 2 läuft damit) |

## Wie die Firmware aus dem Original entstand

- **Ausgangspunkt:** Dragino-Quellcode v1.8.0 (Keil-Projekt). Wir bauen ihn mit `arm-none-eabi-gcc` (Bau-Repo lokal, nicht
  öffentlich). Zwei Fallen beim Wechsel Keil → GCC: leere Warteschleifen im DS18B20-Treiber wurden wegoptimiert (Temperatur
  blieb leer, behoben mit Inline-Assembler), und `tiny_sscanf` schrieb 4 Byte in `uint8_t` (siehe unten).
- **Neue Quelldatei** `beelogger.c/.h`: Messung 4 Waagen, Akku/Solar, Tara/Kalibrierung im EEPROM, Arbeitsschalter,
  Zyklus-Zeit, Payload `MOD=10`. Kleine Eingriffe in `main.c` (Hauptschleife, Sendeablauf, Payload), `at.c`/`command.c`
  (AT-Befehle `BW*`), `bsp.c` und `stm32l0xx_it.c` (Schalter-Interrupt).
- **Sperren beim Bauen** (`bau.py` bricht ab): Formatprüfung `-Werror=format`, Größe der Abbilder und Vorhandensein der
  neuen AT-Befehle und Symbole im Abbild. Jeder gefundene Fehler hat eine Sperre bekommen.
- **Flashen** (nur mit eigenem Skript, nicht mit dem Dragino-Werkzeug): Das Skript liest die UID, sichert zuerst den ganzen
  Flash in eine Datei, schreibt dann nur die zwei Abbilder (`fw_a` ca. 96 KB, `fw_b` ca. 12 KB), liest zurück und vergleicht.
  Die **Werksseiten** (Schlüssel, DevEUI) bleiben unverändert. Eine gesperrte UID verhindert, dass versehentlich das falsche
  Gerät beschrieben wird. Der ROM-Bootloader wird über den Schalter ISP auf der Platine und RESET gestartet (USB-Seriell-Adapter), Dauer ca. 9 Minuten.
- **Flashen über WLAN:** Am 01.01.2027 wurden beide Geräte über einen ESP32 mit serieller Netzbrücke (RFC 2217) beschrieben, je ca. 6 Minuten
  (15:08–15:14 und 15:22–15:28), ohne Lese- oder Schreibwiederholung. ISP-Schalter und RESET bleiben Handgriffe. Der Bootloader des
  STM32L072 nimmt höchstens 128 Byte je Schreibbefehl.
- **Nach dem Flash:** `AT+MOD=10`, `AT+BWANZ`, Tara und Kalibrierung, `ATZ` (Neu-Join). Kalibrierung und Tara bleiben bei
  jedem weiteren Flash erhalten (EEPROM).

## Fehler, die wir in der Original-Firmware fanden

Beim Bau mit `arm-none-eabi-gcc` stürzte `AT+MOD=10` ab (Neustart nach ca. 13–25 s). Ursache: `tiny_sscanf` mit `%d` schrieb
4 Byte in `uint8_t`-Variablen auf ungerader Stack-Adresse, auf dem Cortex-M0+ ein HardFault. Der gleiche Fehler steckt
in 20 weiteren AT-Befehlen. Behoben durch `unsigned int`/`uint32_t` als Ziel; der Bau bricht jetzt ab, wenn solche
Formatfehler wieder auftauchen. Außerdem verlor `AT+WEIGAP` nach jedem Neustart die Nachkommastelle (Ganzzahl-Division,
`lora.c:1313`): in der eigenen Firmware behoben.

## Die zwei Testgeräte (Stand 01.01.2027)

| | Gerät 2 | Gerät 1 |
|---|---|---|
| Waagen | 4 (2 HX711: DT PB12 / PB13, Takt PA11) | 2 (1 HX711: DT PB12 = Klemme 20, Takt PA11 = Klemme 23) |
| `AT+BWANZ` | 4 | 2 |
| Firmware | Bau 81f6cd3, geflasht 01.01.2027 15:22–15:28 (davor ba6bf30 vom 17.12.) | Bau 81f6cd3, geflasht 01.01.2027 15:08–15:14 (davor ba6bf30 vom 17.12.) |
| Gewichte vor → nach dem Flash (Server) | 46,87 / 43,58 / 39,67 / 35,93 kg → 46,86 / 43,67 / 39,71 / 35,91 kg | 56,64 / 52,71 kg → 56,69 / 52,74 kg |
| Tara (roh) | W1 27984 · W2 12943 · W3 21137 · W4 8598 | W1 69254 · W2 53905 |
| Skalierung (11,000 kg) | W1 22640,4 · W2 5527,8 · W3 22649,3 · W4 5706,9 | W1 29851,0 · W2 7460,1 |
| Kontrolle | 10,99 bis 11,00 kg, Rest 0,00 kg | 11,00 kg, unbelastete Waage 0,00 kg |
| Server | `Quad10` (+ `beeloggerQ10_1..4`) | `Quad11` (+ `beeloggerQ11_1..4`) |
| Akku/Solar | Akku (PA0) 0,000 V (kein Teiler), Solar 1,47 V | Akku 0,11 V, Solar 1,45 V (kein Teiler) |
| Besonderes | Arbeitsschalter PB14 abgenommen; neue Li-SOCl2-Batterie 3,6 V, nicht ladbar (eingesetzt 17.12.2026) | Arbeitsschalter: nicht abgenommen |

Gerät 1 hatte vorher die Original-Firmware (`MOD=5`). Seine Zwei-Waagen-Verdrahtung entspricht der von Gerät 2 für
W1/W2, nicht der Angabe aus einer alten Notiz (PA12/PB13).

Beobachtung mit Bau ba6bf30, ohne belegte Ursache: `AT+BWMESS` meldete an Gerät 1 bei etwa 1 von 6 Messungen „kein HX711“ für eine Waage (die nächste
Messung ist wieder in Ordnung). `AT+BWSCHALT=?` zeigte an Gerät 1 einmal „PB14 an“ ohne angeschlossenen Schalter, danach
„aus“ (offener Eingang, schwebt vermutlich).

## Server

Je Testgerät ein eigener Ordner (`Quad10`, `Quad11`) mit vier Logger-Ordnern (je eine Waage; Gesamtwerte im
Quad-Ordner). Die TTN-Anwendung des Geräts schickt per Webhook dorthin; der Sendeabstand ist 10 min, daher
`ReferenzZeitArray` 11. Der Formatter hängt an der TTN-**Anwendung**, nicht am Gerät: jede der beiden Anwendungen hat
dieselbe Fassung. Mit der Original-Firmware gilt der Aufbau aus
[dragino_lsn50.md](dragino_lsn50.md#7-webhook-zum-beelogger-server). Einen Betrieb mit vier Waagen im Feld gibt es nicht.

## Offen

- Pausenende des Arbeitsschalters nach 120 min ungetestet; an Gerät 1 nicht abgenommen.
- Teiler für Akku (PA0) und Solar (PA1) nicht angeschlossen, Anzeige 0,000 V bzw. 0,11 V.
- Aktive Zeit (`Service`) nur mit wenigen Uplinks gemessen, nicht gegen das Seriell-Log ausgezählt.
- Fehlende Waagenwerte mit Bau ba6bf30 (17.–30.12.2026): Gerät 1 in 98 von 1784 Zeilen, Gerät 2 in 19 von 1791 Zeilen (nur Waage 2).
  Verdacht: die Uhr springt beim Lesen um 1 s zurück und die Messung bricht zu früh ab; am Gerät nicht belegt. Bau 81f6cd3 soll das
  abfangen. Ob die Aussetzer weg sind, ist noch nicht ausgezählt.
- Gerät 2: Waage 2 fehlte im Uplink 17.12.2026 23:53 (Server `Quad10`, Feld leer), ab 00:03 wieder da; Ursache offen
  (kein Seriell-Log, TTN-Speicher erst ab 18.12.2026 00:13 aktiv).
- Ruhestrom, Betrieb mit Solar, Flash-Weg für Dritte, Weitergaberecht: nicht geklärt.
