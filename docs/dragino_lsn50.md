# Dragino LSN50 v2 als beelogger (LoRaWAN, TTN)

[← Übersicht](README.md)

Stand: 01.12.2026 · gilt für: Dragino LSN50 v2, Image v1.8.0, EU868 · geprüft am Gerät am 30.11. und 01.12.2026
(Anmeldung, Uplink, Formatter, Webhook, Kalibrierung, `AT+TDC`). Abschnitte oder Zeilen mit „ungetestet“
sind nicht am Gerät nachvollzogen. Keine beelogger-STM32-Firmware: hier läuft die Original-Firmware von Dragino.

**Hinweis (18.12.2026):** Beide Testgeräte laufen seit dem 17.12.2026 nicht mehr mit der Original-Firmware, sondern mit
unserer eigenen Firmware (`MOD=10`, bis 4 Waagen, Akku, Solar, Arbeitsschalter): siehe
[Dragino mit eigener Firmware](dragino_beelogger_firmware.md). Diese Seite beschreibt weiter die Original-Firmware v1.8.0.

Der Dragino LSN50 v2 ist ein käuflicher, batteriebetriebener LoRaWAN-Sensorknoten. Im Modus `MOD=5` liest er
eine Waage (HX711), einen Temperaturfühler (DS18B20) und seine Batteriespannung und sendet die Werte über
The Things Network (TTN). Mit dem passenden Payload-Formatter versteht ein beelogger-Server die Daten.

Andere Firmwarestände können andere Datenpakete senden.

## 1. Was du brauchst

- Dragino LSN50 v2 (868 MHz) mit Wägezelle(n) und HX711
- optional DS18B20 für die Temperatur an der Wägezelle
- USB-Seriell-Wandler mit 3,3 V und ein Terminalprogramm (9600 Baud, Zeilenende CR+LF)
- Konto bei TTN und ein TTN-Gateway in Reichweite
- ein beelogger-Server (Ordner `beelogger1` für eine Waage)

## 2. Vor dem Ändern: Werte sichern

Im Terminal:

```
AT+CFG
```

Die Ausgabe speichern, **bevor** etwas geändert wird. Sie enthält die Schlüssel (`APPKEY`, `NWKSKEY`,
`APPSKEY`): nicht in Foren, Mails oder Bildschirmfotos zeigen. An unserem Gerät kam keine Passwortabfrage.

## 3. TTN: Anwendung und Gerät anlegen

Konsole: <https://eu1.cloud.thethings.network/console>

1. **Applications → Create application**, ID frei wählbar (weltweit eindeutig).
2. **End devices → Register end device → manuell**:

| Feld | Wert |
|---|---|
| Frequency plan | Europe 863-870 MHz (SF9 for RX2 – recommended) |
| LoRaWAN version | 1.0.3 |
| Regional Parameters | RP001 1.0.3 revision A |
| Activation mode | OTAA |
| JoinEUI (AppEUI) | `0000000000000000` oder der Wert vom Gerät |
| DevEUI | mit **Generate** erzeugen oder vom Etikett (`A8 40 41 xx xx xx xx xx`) |
| AppKey | mit **Generate** erzeugen (`xx xx … xx`, 16 Byte, geheim) |

Wir haben DevEUI und AppKey neu erzeugt und ins Gerät geschrieben. Wer die Werte vom Etikett nutzt,
überspringt Abschnitt 4 (ungetestet).

## 4. Werte ins Gerät schreiben

```
AT+DEUI=70 B3 D5 7E D0 xx xx xx
AT+APPEUI=00 00 00 00 00 00 00 00
AT+APPKEY=xx xx xx xx xx xx xx xx xx xx xx xx xx xx xx xx
AT+CFG
ATZ
```

Jeder Befehl antwortet mit `OK`. Mit `AT+CFG` die drei Werte vergleichen, `ATZ` startet neu. Danach meldet
das Gerät:

```
DevEui= 70 B3 D5 7E D0 xx xx xx
TX on freq 868.300 MHz at DR 5
RX on freq 868.300 MHz at DR 5
Rssi= -68
JOINED
```

## 5. Betriebsart prüfen

| Befehl | Bedeutung |
|---|---|
| `AT+MOD=5` | Waagenbetrieb (HX711); nach Änderung `ATZ` |
| `AT+TDC=600000` | Sendeabstand in Millisekunden (hier 10 min; an unserem Gerät stand vorher 300000 = 5 min). Am 30.11.2026 getestet mit 60000 und 300000; greift erst nach dem laufenden Intervall |

TTN Fair Use beachten: kürzere Abstände als 5 min vermeiden.

## 6. Payload-Formatter

In TTN: **Anwendung → Payload formatters → Uplink → Custom Javascript formatter**, den Code unten einfügen, speichern. Er liefert die beelogger-Feldnamen:

```javascript
// TTN Uplink-Formatter: Dragino LSN50 / LSN50 v2 mit Waage (AT+MOD=5) -> Feldnamen für beelogger
// Aufbau nach dem Hersteller-Decoder LSN50V2_v1.8.0_Decoder_TTN.txt (github.com/dragino/dragino-end-node-decoder)
// Byte 0-1 Akku mV, 2-3 DS18B20 (1/10 °C), 4-5 ADC mV, 6 Status/Modus,
// 7-10 Gewicht in g (32 bit, niederwertiges Wort zuerst: 9,10,7,8)
function decodeUplink(input) {
  var b = input.bytes;
  if (input.fPort !== 2 || b.length < 11) {
    return { data: {}, warnings: ["kein Messwert-Uplink (FPort " + input.fPort + ", " + b.length + " Byte)"] };
  }
  var mode = (b[6] & 0x7C) >> 2;                 // 4 = AT+MOD=5
  if (mode !== 4) {
    return { data: {}, warnings: ["Gerät ist nicht in AT+MOD=5"] };
  }
  var data = {};
  data.VBatt = ((b[0] << 8) | b[1]) / 1000;

  var t = ((b[2] << 24) >> 16) | b[3];           // vorzeichenbehaftet
  // 0x7FFF = kein DS18B20; außerhalb des Messbereichs (-55..125 °C) nicht weitergeben
  if (t !== 0x7FFF && t >= -550 && t <= 1250) data.TempOut = t / 10;

  var gramm = (b[9] << 24) | (b[10] << 16) | (b[7] << 8) | b[8];
  data.Gewicht = gramm / 1000;                   // beelogger erwartet kg
  return { data: data };
}
```

| Feld | Inhalt |
|---|---|
| `VBatt` | Batteriespannung in V |
| `TempOut` | DS18B20 in °C (fehlt, wenn kein Fühler erkannt wird) |
| `Gewicht` | Gewicht in kg |

Datenpaket bei `MOD=5` (FPort 2), nach dem Hersteller-Decoder v1.8.0:

| Byte | Inhalt |
|---|---|
| 0–1 | Batterie in mV |
| 2–3 | DS18B20 in 1/10 °C, mit Vorzeichen |
| 4–5 | ADC in mV |
| 6 | Status und Betriebsart |
| 7–10 | Gewicht in Gramm, 32 Bit; Reihenfolge Byte 9, 10, 7, 8 |

Unser Gerät (v1.8.0) sendet **11 Byte** (Byte 0–10); das Handbuch nennt zusätzlich 2 reservierte Bytes.

Beispiel aus TTN (30.11.2026): `0e31 00dc 0035 10 fffe ffff` → `VBatt` 3.633, `TempOut` 22, `Gewicht` -0.002.

Geprüft: gleiche Werte wie der Hersteller-Decoder für 135 konstruierte Pakete, zwei echte Pakete
dekodiert. Prüfung mit 11 kg siehe Abschnitt 8.

### Welche Werte kommen bei TTN an, welche beim beelogger-Server?

Ein Uplink im Modus `MOD=5` (Bytes: Hersteller-Decoder v1.8.0; Server: `beelogger_log.php:88-145`, Stand M41_261122):

| Wert | im Datenpaket | vom Formatter oben geliefert | auf dem beelogger-Server |
|---|---|---|---|
| Gewicht | Byte 7–10 | `Gewicht` | ja |
| Temperatur DS18B20 | Byte 2–3 | `TempOut` | ja |
| Batteriespannung | Byte 0–1 | `VBatt` | ja |
| Spannung am ADC-Eingang PA0 | Byte 4–5 | nein | nein |
| Zustandsbits der Digitaleingänge, Betriebsart | Byte 6 | nein (Betriebsart nur geprüft) | nein |

Dazu liefert TTN selbst Angaben zum Funk, die nicht im Datenpaket stehen: Empfangszeit, Paketzähler, FPort,
Gateways mit RSSI und SNR, Spreading Factor und Frequenz. Der beelogger-Server übernimmt davon nur den
RSSI des ersten Gateways (als `Aux2`).

## 7. Webhook zum beelogger-Server

**Anwendung → Webhooks → Custom webhook**

- Format: JSON
- Adresse: `https://<dein-server>/<ordner>/beelogger_log.php?Passwort=xxxxxx&LORA=1`
- nur **Uplink message** aktivieren

Die Adresse enthält das Upload-Passwort: nicht veröffentlichen. Der Server übernimmt `Gewicht`,
`TempOut`, `VBatt` und den Empfangspegel (als `Aux2`).

Getestet am 30.11.2026 mit einer Kopie des Ordners `beelogger1`: erster Datensatz 22:05 mit 21,1 °C,
-0,048 kg, 3,64 V, -71 dBm; `beelogger_show.php` antwortet mit HTTP 200.

## Wie viele Waagen und Sensoren?

Laut Handbuch und Hersteller-Decoder liefert `MOD=5` **eine** Waage (ein HX711), **einen** DS18B20 (PB3),
einen ADC-Wert und die Batteriespannung. Mehrere Waagen sieht die Original-Firmware nicht vor; mit eigener Firmware gehen bis zu 4
([Dragino mit eigener Firmware](dragino_beelogger_firmware.md)).
Drei DS18B20 gibt es nur in `MOD=4`/`MOD=9`, dann ohne Waage.

## 8. Waage nullen und kalibrieren

Zum Kalibrieren den Sendeabstand kurz auf 1 min stellen (`AT+TDC=60000`), sonst wartet man 5 min je Wert.

1. Waage ohne Last: `AT+WEIGRE` (Nullpunkt). Den nächsten Wert abwarten, er soll bei 0 kg liegen.
2. Bekanntes Gewicht auflegen und den Messwert ablesen.
3. Neuer Faktor = alter Faktor × angezeigtes Gewicht ÷ wahres Gewicht.
4. `AT+WEIGAP=<neuer Faktor>` senden, mit `AT+WEIGAP=?` zurücklesen, nächsten Wert prüfen.
5. `AT+TDC=300000` (oder den gewünschten Abstand) wieder einstellen.

Unser Beispiel (30.11.2026): Faktor 31.0, 11 kg aufgelegt, Anzeige 9,015 kg → 31,0 × 9,015 / 11 = 25,4.
Danach 11,035 kg. Der Faktor gilt nur für diese Zelle und diesen Aufbau (Handbuch-Vorgabe: 400).

Die Temperaturkompensation macht der beelogger-Server.

**Der vorgefundene Faktor ist von Gerät zu Gerät verschieden** (an unseren zwei Geräten 31.0 und 27.0,
`AT+CFG` am 30.11.2026): jedes Gerät mit eigener Waage kalibrieren.

Ein zweites Gerät haben wir am 30.11.2026 nach den Abschnitten 2 bis 7 eingerichtet (eigene TTN-Anwendung,
eigener Server-Ordner, eigener Webhook): erster Datensatz 23:32. Kalibriert am 30.11.2026: Faktor 27.0,
11 kg aufgelegt, Anzeige 10,303 kg (23:49) → 27,0 × 10,303 / 11 = 25,3. Danach 11,010 kg (23:53).

### Achtung: Neustart und Batteriewechsel

**Der Nullpunkt wird nicht gespeichert.** Laut Hersteller-Quellcode v1.8.0 nimmt das Gerät bei jedem Start
im Modus `MOD=5` neu Tara (`bsp.c:593-603`, `weight.c`: Nullpunkt nur im Arbeitsspeicher). Verlass dich nach
einem Neustart auf keinen Nullpunkt, unsere zwei Geräte verhielten sich verschieden:

- **Gerät 1** (30.11.2026, mit aufliegenden 11 kg): 11,072 kg vor dem Neustart (22:34), 0,002 kg danach (22:38),
  nach dem Abnehmen −11,088 kg (22:43). Was beim Start auf der Waage steht, gilt als 0 kg.
- **Gerät 2** (01.12.2026, Waage leer): nach RESET um 18:49 zeigte es 8,417 kg statt 0 kg. Erst `AT+WEIGRE`
  brachte 0 g. Die Ursache kennen wir nicht: `AT+WEIGRE` führt im Quellcode dieselben Schritte aus wie die
  Nullung beim Start (`at.c`, `weightreset`).

Nach jedem Neustart oder Batteriewechsel also den Wert prüfen und bei **leerer** Waage `AT+WEIGRE` (ohne Kabel
Downlink `08 01`) und `AT+WEIGAP=` neu senden. Bei einem Bienenstock auf der Waage geht damit der Bezug verloren.

**Der Faktor verliert beim Neustart die Nachkommastelle.** Gesetzt war 25.4, nach `ATZ` las
`AT+WEIGAP=?` 25.0 (30.11.2026; ebenso an Gerät 2 am 01.12.2026 nach RESET: 25.0 statt 25.3; Quellcode `lora.c:1313`, Ganzzahl-Division). Hier sind das rund 1,6 % zu
viel Gewicht. Nach jedem Neustart `AT+WEIGAP=` erneut senden oder von vornherein einen ganzzahligen Faktor
wählen und den Rest anders ausgleichen (ungetestet). Ohne Kabel geht das erneute Senden per Downlink
(nächster Abschnitt, `08 02 …`). Ein Batteriewechsel selbst ist an unseren Geräten ungetestet.

## Einstellen ohne Kabel (Downlink)

Befehle laut Hersteller-Quellcode (`main.c`, Empfang der Downlinks), am 30.11.2026 am Gerät getestet
(über die TTN-API auf FPort 2 gesendet, seriell zurückgelesen). In TTN beim Gerät unter
*Messaging → Downlink* als Hex senden. Das Gerät ist Class A: Es empfängt erst nach seinem
nächsten Uplink.

| Hex | Wirkung |
|---|---|
| `01 00 02 58` | Sendeabstand 600 s (3 Byte Sekunden nach `01`) |
| `04 FF` | Neustart wie `ATZ` (siehe Warnung oben) |
| `08 01` | Tara wie `AT+WEIGRE` (empfangen; Wirkung nicht messbar, die Waage stand schon bei 0) |
| `08 02 00 FA` | Faktor 25.0 wie `AT+WEIGAP` (Wert × 10 in 2 Byte) |

Gemessen: `01 00 00 3C` → `AT+TDC=?` liest 60000, blieb auch nach `04 FF` erhalten; `01 00 01 2C` → 300000;
`08 02 00 FA` → 25.0; `08 02 00 FE` → 25.4; `04 FF` → Neustart und neuer Join.

Sendeabstände zum Abschreiben (die Zahl nach `01` sind Sekunden):

| Abstand | Hex | geprüft |
|---|---|---|
| 5 min | `01 00 01 2C` | 30.11.2026, seriell zurückgelesen |
| 10 min | `01 00 02 58` | 01.12.2026 an zwei Geräten, Datensätze danach im 10-min-Abstand |
| 30 min | `01 00 07 08` | ungetestet (umgerechnet) |
| 60 min | `01 00 0E 10` | ungetestet (umgerechnet) |

Der neue Abstand gilt erst nach dem noch laufenden alten Intervall.

Das serielle Kabel braucht man für den laufenden Betrieb nicht. Nötig ist es für die Ersteinrichtung und um
Einstellungen zurückzulesen (`AT+CFG`).

## 9. Verdrahtung

Unser Aufbau mit der Original-Firmware (bis 17.12.2026): Wägezelle Bosche H40A-C3-0150 (150 kg, 2,0 mV/V), HX711-Modul „XFW-HX711“, DS18B20.

Wägezelle an HX711 (Eingang A, B bleibt frei):

| HX711 | Ader |
|---|---|
| E+ | rot |
| E− | schwarz |
| A− | weiß |
| A+ | grün |
| B−, B+ | frei |

HX711 an Dragino (Aderfarben unseres Kabels):

| HX711 | Ader | Dragino |
|---|---|---|
| GND | blau | GND, Klemme 15 |
| DT | grün | PB12, Klemme 20 |
| SCK | gelb | PA11, Klemme 23 |
| VCC | rot | +5V, Klemme 14 |

DS18B20 an Dragino:

| DS18B20 (unser Kabel) | Dragino |
|---|---|
| weiß = Daten | PB3, Klemme 8 |
| rot = Versorgung | VDD, Klemme 13 |
| schwarz und Schirm = Masse | GND, Klemme 12 |

**Beim Abzählen aufpassen:** Die Nummern sind die aus dem Pinbild „LSN50 v2“ im Handbuch. Jede Lötreihe hat
13 Anschlüsse, die Schraubklemme nur 12 Pole: an JP3 liegen auf der Klemme die Nummern 2–13, an JP4 die
Nummern 14–25. Geprüft am 01.12.2026 an Fotos beider Geräte gegen das Pinbild; die Firmware liest den HX711 an
PB12/PA11 (`stm32l0xx_hw_conf.h:216-219`).

Die Aderfarben sind nicht genormt: vor dem Anschließen die Belegung des eigenen Fühlers prüfen.

Mit diesem Aufbau liefert das Gerät eine Temperatur (22,0 und 21,6 °C am 30.11.2026).

## 10. Was das Gerät senden kann (Original-Firmware v1.8.0)

Eine Betriebsart (`AT+MOD`) zur Zeit, nach dem Hersteller-Decoder; nur `MOD=5` am 30.11.2026 selbst getestet.

| `AT+MOD` | Werte (zusätzlich: Batterie, Zustand des Digitaleingangs) |
|---|---|
| 1 | DS18B20, ADC, I²C: Temperatur/Feuchte oder Helligkeit |
| 2 | DS18B20, ADC, Abstandssensor (mit Signalstärke) |
| 3 | 3 × ADC, I²C: Temperatur/Feuchte oder Helligkeit |
| 4 | 3 × DS18B20, ADC |
| **5** | **DS18B20, ADC, Gewicht (HX711)** |
| 6 | DS18B20, ADC, Impulszähler |
| 7 | DS18B20, ADC, 3 Schalteingänge |
| 8 | DS18B20, 3 × ADC |
| 9 | 3 × DS18B20, 2 Impulszähler |

Außerdem auf Anforderung (FPort 5): Firmwarestand, Frequenzband, Sendeabstand.
Auf den Server übernommen werden hier nur `Gewicht`, `TempOut`, `VBatt` und der Empfangspegel.

## 11. Anmeldung: OTAA oder ABP

Das Gerät kann beides: `AT+NJM=1` = OTAA (ausgeliefert und von uns benutzt), `AT+NJM=0` = ABP mit
`AT+DADDR`, `AT+NWKSKEY`, `AT+APPSKEY` (ungetestet). Empfehlung: OTAA.

## 12. Batterie

EVE ES-261520 (Li-SOCl2-Zelle ER26500 mit Kondensator SPC1520), 3,6 V, 8500 mAh laut Händlerangabe.
**Nicht wiederaufladbar, nie an ein Ladegerät anschließen.** Die Spannung dieser Zellenart bleibt lange fast
gleich und zeigt die Restkapazität schlecht an.

### Akku-Anzeige auf dem beelogger-Server anpassen

Mit der Vorgabe für einen Li-Ion-Akku (`3.8` / `4.0`) zeigt der Server den Akku bei dieser Batterie rot, obwohl
3,6 V normal sind. Die Schwellen stehen je Logger in `beelogger_ini.php`:

```php
$AkkuLeerSchwelle = "3.4";
$AkkuVollSchwelle = "3.55";
```

Unter der Leer-Schwelle zeigt die Seite das Symbol „leer“, ab der Voll-Schwelle „voll“, dazwischen „halb“
(`beelogger_show.php:1729-1734`, Stand M41_261122). Am 01.12.2026 an zwei Loggern geprüft: bei 3,64 / 3,65 V „voll“.
Die beiden Werte sind unsere Wahl, keine Herstellerangabe. Wegen der flachen Entladekurve warnt die Anzeige erst
spät.

Die Konfigurationsseite bietet nur feste Vorgaben (`beelogger_config.php`, Auswahl „neuakkuschwellen“). Ab dem
Server-Paket M41_261201 gibt es dort den Eintrag „Dragino LSN50 (1 x Li-SOCl2-Batterie 3,6V) 3,4V - 3,55V“
(`install_or_update/beelogger1/beelogger_config.php:3789-3791`, im Code geprüft am 01.12.2026). In M41_261122
passt keine Vorgabe zu 3,6 V: Wer dort speichert, überschreibt die eigenen Werte vermutlich wieder (ungetestet),
danach prüfen.

## 13. Zwei Waagen an einem HX711?

Der HX711 hat zwei Eingänge: A (Verstärkung 128 oder 64) und B (Verstärkung 32). Er misst immer nur einen davon,
die Auswahl erfolgt durch die Zahl der Taktimpulse. Der Hersteller-Quellcode (`weight.c`) taktet 25 Impulse,
liest also **nur Kanal A**. Mit der Original-Firmware ist eine zweite Waage an B+/B− nicht nutzbar. Mit eigener
Firmware geht es: B liefert wegen der kleineren Verstärkung ein Viertel des Signals,
braucht eigene Tara und eigenen Faktor, und das HX711-Modul muss B+/B− herausführen. Gebaut und am 17.12.2026
am Gerät gemessen: Gerät 1 liest zwei Waagen an einem HX711 (A und B), Gerät 2 vier Waagen an zwei HX711
([Dragino mit eigener Firmware](dragino_beelogger_firmware.md), Abschnitt „Die zwei Testgeräte“).

## Quellen

- beelogger: <https://beelogger.de/netzwerk/lora/lora/>
- Dragino-Handbuch LSN50/LSN50-V2: <https://wiki-old.dragino.com/>
- Hersteller-Decoder: <https://github.com/dragino/dragino-end-node-decoder>
- Hersteller-Quellcode (HX711): <https://github.com/dragino/LoRa_STM32>, `Drivers/BSP/Components/weight/weight.c`
