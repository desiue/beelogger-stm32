# One-Channel-Gateway mit ESP8266 und RFM95: zwei Firmwares

[← Übersicht](README.md)

Stand: 30.12.2026 · gilt für: ESP8266 (4 MB Flash) mit RFM95, EU868 · Quellen: [`one_channel_gateway/`](../one_channel_gateway/) ·
Bauen geprüft am 18.12.2026 mit PlatformIO Core 6.2.1. things4u aus diesem Repo läuft auf einem Gerät (geflasht 18.12.2026, mit Downlink-Fix 21.12.2026);
das neu gebaute pulsartronic-Programm ist ungetestet (das Testgerät hat sein altes Programm behalten).

!!! warning "Nur ein Kanal"
    Diese Gateways hören auf **einer** Frequenz und **einem** Spreading Factor. Sie sind keine vollwertigen
    LoRaWAN-Gateways. Uplinks auf anderen Kanälen gehen verloren, Downlinks (OTAA-Join, Quittungen) sind unsicher:
    Downlinks über beide Firmwares kamen am Logger an (Messung 23.12.2026, beelogger08 mit Sendeplan-Firmware,
    Gateway-Wahl per TTN-Sperre `downlink_path_constraint`): things4u (mit Downlink-Fix, siehe unten) 3 von 3,
    pulsartronic 1 von 1 (dazu ein Downlink am 19.12.2026). Ein Join-Accept über ein Ein-Kanal-Gateway ist ungeprüft. Die beelogger-Firmware dazu passend einstellen (ein Kanal, SF7).

## Welche Firmware ist das?

| | pulsartronic „LoRaWAN Gateway SC“ | things4u „ESP-1ch-Gateway“ 6.2.8 |
|---|---|---|
| Upstream | [pulsartronic/LoRaWANGatewaySC](https://github.com/pulsartronic/LoRaWANGatewaySC), Commit 8de0356 | [things4u/ESP-1ch-Gateway](https://github.com/things4u/ESP-1ch-Gateway), Commit 3b02352 |
| Lizenz | GPL v3 (`pulsartronic/LICENSE`) | MIT (`things4u/LICENSE`) |
| Einstellen | Web-Oberfläche mit Login | `configGway.h` / `configNode.h` vor dem Bau, einiges über die Web-Seite |
| WLAN | über die Web-Oberfläche, bleibt im Dateisystem | fest eingebaut (`wpa[]` in `configNode.h`) |
| Dateisystem | LittleFS | SPIFFS |
| Arduino-Core (PlatformIO) | 2.7.4 (`espressif8266@2.6.3`) | 2.6.3 (`espressif8266@2.4.0`), ohne OTA |
| Serielle Ausgabe | 9600 Baud, im Code fast alles auskommentiert | 115200 Baud, ausführlich beim Start |
| Änderungen gegenüber Upstream | ein Kommentar | `configGway.h`, `configNode.h`, Frequenz-Fix `_txRx.ino`, Downlink-Fix `_loraModem.ino` und `_stateMachine.ino` |

## Verdrahtung

Beide Testgeräte sind **Wemos D1 mini** (ESP8266) mit RFM95. Die beiden Firmwares erwarten **verschiedene Pins**. Sie lassen sich nicht ohne Anpassung tauschen.

| RFM95 | pulsartronic | things4u (`_PIN_OUT 2`, „ComResult“) |
|---|---|---|
| MISO | GPIO12 (D6) | GPIO12 (D6) |
| MOSI | GPIO13 (D7) | GPIO13 (D7) |
| SCK | GPIO14 (D5) | GPIO14 (D5) |
| NSS / SS | **GPIO16 (D0)** | **GPIO15 (D8)** |
| RESET | GPIO15 (D8) | nicht benutzt |
| DIO0 | GPIO4 (D2) | GPIO5 (D1) |
| DIO1 | nicht benutzt | GPIO4 (D2) |
| 3,3 V / GND | 3,3 V / GND | 3,3 V / GND |

Belege: `pulsartronic/libraries/RFM/RFM.h:21`, `things4u/src/loraModem.h:216`. Die Werte von pulsartronic lassen sich in der
Web-Oberfläche ändern, die von things4u nur im Quelltext.

Anleitungen der Autoren mit Aufbau (verlinkt, nicht mit dem Code abgeglichen):
[pulsartronic auf Hackster](https://www.hackster.io/pulsartronic/lorawan-gateway-esp8266-rfm95-arduino-4914a8),
[things4u Hardware Guide](https://things4u.github.io). Maßgeblich ist die Tabelle aus dem Code.

An beiden Testgeräten wurde am 18.12.2026 ein Elko 220 µF zwischen 3,3 V und GND gelötet. Ob das Aussetzer verhindert,
ist ungeprüft.

## Dauertest

Beide Testgeräte liefen vom 23. bis 30.12.2026 im selben WLAN an eigenen Netzteilen und wurden stündlich abgefragt
(169 Messungen je Gerät: Ping, Web-Seite, Status im TTN Gateway Server; Auswertung 30.12.2026):

| | pulsartronic (altes Programm des Testgeräts) | things4u (aus diesem Repo, mit allen Fixes) |
|---|---|---|
| nicht erreichbar | 1 Messung am 23.12., für einen Test absichtlich ohne Strom | nie |
| Neustarts | nicht erfasst | keiner (Boots-Zähler unverändert) |
| TTN-Verbindung ab 23.12. abends | ohne Abbruch | ohne Abbruch |
| Uplinks je Stunde (160 Stunden) | 7,8 | 6,4 |
| Stunden ohne Uplink | 0 | 0 |

Die Uplinks hängen von den Sendern in der Umgebung und vom Aufstellort ab; die beiden Zahlen sind kein Vergleich der
Firmwares. Wie viele Pakete wegen des einen Kanals verloren gingen, wurde nicht gemessen.

## Werkzeug

[`one_channel_gateway/gw.sh`](../one_channel_gateway/gw.sh) (Linux; `gw.sh` ohne Argumente zeigt die Hilfe):

```sh
cd one_channel_gateway
./gw.sh bauen      pulsartronic
./gw.sh sichern    /dev/ttyUSB0 sicherung.bin       # immer zuerst
./gw.sh flashen    /dev/ttyUSB0 pulsartronic        # Programm; Einstellungen bleiben
./gw.sh zurueck    /dev/ttyUSB0 sicherung.bin       # alter Stand komplett zurück
./gw.sh fs-lesen   /dev/ttyUSB0 pulsartronic dateien/
./gw.sh fs-schreiben /dev/ttyUSB0 pulsartronic dateien/
```

Geprüft am 18.12.2026: `bauen`, `fs-lesen` aus einer Sicherungsdatei und `fs-packen` (Hin und zurück gleiche Dateien,
beide Dateisysteme). `fs-lesen` direkt vom Gerät geprüft am 21.12.2026 (things4u). `sichern`, `zurueck`, `flashen` und `fs-schreiben` sind
als Skriptaufruf ungetestet (die Befehle selbst wurden am 18./19.12.2026 von Hand mit demselben esptool ausgeführt).

!!! warning "Vor `fs-schreiben` den aktuellen Stand vom Gerät lesen"
    `fs-schreiben` ersetzt **alle** Einstellungen, auch WLAN und Web-Login. Den Ordner deshalb unmittelbar vorher mit
    `fs-lesen` vom Gerät holen, nicht aus einer älteren Sicherung. Sonst sind spätere Änderungen weg, und das
    Gateway findet womöglich sein WLAN nicht mehr (so passiert am 18.12.2026).

!!! danger "Sicherungen enthalten Passwörter"
    Ein Flash-Abbild enthält WLAN-Kennwörter im Klartext, bei things4u auch eingetragene Sitzungsschlüssel.
    Nicht weitergeben und nicht ins Repo legen (`*.bin` steht in `.gitignore`).

## pulsartronic

### Bauen und flashen

```sh
./gw.sh bauen pulsartronic
./gw.sh flashen /dev/ttyUSB0 pulsartronic
```

Es gibt nichts vorher einzutragen. Der Autor warnt, dass mit Core 3.0.2 die Web-Seite nicht richtig ausgeliefert wird
(`pulsartronic/README_upstream.md`), deshalb steht in `platformio.ini` Core 2.7.4.

### Erste Einrichtung

Vorgaben aus `pulsartronic/LoRaWANGateway/LoRaWANGateway.cpp:47` (greifen, wenn im Dateisystem nichts gespeichert ist):

| Einstellung | Vorgabe |
|---|---|
| Eigener Zugangspunkt | `LoRa TTN Gateway <Chip-ID>`, Kennwort `12345678` |
| Web-Login | Benutzer `admin`, Kennwort `admin` |
| Server | `eu1.cloud.thethings.network`, Port 1700 |
| Frequenz / SF / Bandbreite | 868,3 MHz / SF7 / 125 kHz |
| Sync-Wort | `0x39` |

1. Mit dem Zugangspunkt verbinden, die IP ist beim ESP8266 üblicherweise `192.168.4.1` (ungeprüft).
2. Anmelden, unter WLAN das eigene Netz eintragen.
3. Frequenz auf 868,1 MHz stellen, falls die Sender nur diesen Kanal nutzen.
4. Login und Zugangspunkt-Kennwort ändern.
5. Die angezeigte Gateway-ID in TTN anlegen (Frequenzplan Europe 863–870 MHz, „Require authenticated connection“ aus).

Die Gateway-ID wird aus der MAC gebildet (`MAC[0..2] FF FF MAC[3..5]`, `libraries/WAN/WAN.cpp:17`); eine in
`wan.json` gespeicherte ID hat Vorrang.

### Dateien im Dateisystem

| Datei | Inhalt |
|---|---|
| `root.json` | Schlüssel des Web-Logins |
| `wifi/wifi.json`, `wifi/client/client.json`, `wifi/ap/ap.json` | WLAN-Modus, eigenes Netz, Zugangspunkt |
| `wan/wan.json` | Server, Port, Gateway-ID, Position, Melde-Intervalle |
| `rfm/rfm.json` | Frequenz, SF, Sync-Wort, Pins |
| `system/ntp/ntp.json` | Zeitserver und Zeitzone |

### Login vergessen

Der Login liegt nur in `root.json`. Fehlt die Datei, gilt wieder `admin`/`admin` (Code gelesen, am Gerät ungetestet):

```sh
./gw.sh sichern /dev/ttyUSB0 vorher.bin
./gw.sh fs-lesen vorher.bin pulsartronic dateien/
rm dateien/root.json
./gw.sh fs-schreiben /dev/ttyUSB0 pulsartronic dateien/
```

Alle anderen Einstellungen bleiben dabei erhalten.

### Frequenzgrenzen für Downlinks

In `rfm.json` begrenzen `freq.min` und `freq.max` (in Hz) die Sendefrequenz. Liegt ein Downlink außerhalb, lehnt die
Firmware ihn mit `TX_FREQ` ab und sendet nicht (`libraries/WAN/WAN.cpp`, `WAN::resp()`). Der Bereich muss die
Uplink-Kanäle (RX1, z. B. 868,1 MHz) und die RX2-Frequenz 869,525 MHz einschließen. Vorgabe im Code ist 858 bis 878 MHz.

Auf dem Testgerät stand `min` 868000000 und `max` 867000000, also ein leerer Bereich: Zwei Downlinks von TTN kamen an,
gesendet wurde keiner (TTN-Status `txin 2, txok 0`, 18.12.2026). Mit `max` 870000000 wurde der nächste Downlink
gesendet (`txin 1, txok 1`, 19.12.2026), und der Logger führte den Befehl aus.

### Sync-Wort 0x39 statt 0x34

LoRaWAN-Netze benutzen das Sync-Wort `0x34`, die Vorgabe dieser Firmware ist `0x39` (`libraries/RFM/RFM.h:46`, wird
unverändert ins Funkmodul geschrieben, `RFM.cpp:37`). Trotzdem empfängt das Testgerät normale LoRaWAN-Uplinks:
Der TTN Gateway Server zählte am 18.12.2026 7 gültige Pakete in 19 Minuten, das letzte zeitgleich mit dem zweiten
Gateway. Ob mit `0x34` (in `rfm.json` als `"sw": 52`) mehr ankommt, ist ungeprüft. Downlinks sendet die Firmware mit
demselben Sync-Wort; ein beelogger hat einen Downlink mit `0x39` empfangen (19.12.2026, ein Versuch).

## things4u

### Bauen und flashen

```sh
cd one_channel_gateway
cp things4u/src/configNode.h.example things4u/src/configNode.h   # WLAN eintragen
./gw.sh bauen things4u
./gw.sh flashen /dev/ttyUSB0 things4u
```

`configNode.h` steht in `.gitignore`, weil sie Kennwörter enthält.

**Core und OTA:** `platformio.ini` setzt Core 2.6.3 und `-D _OTA=0`. Damit entspricht der Bau dem Testgerät:
Codesegment 355 704 statt 355 488 Byte, gleich großer Bootloader (Vergleich mit der Flash-Sicherung, 18.12.2026).
Mit Core 3.1.2 bricht der Bau ab (`_utils.ino:474`), mit 2.5.x ebenfalls. Soll über WLAN aktualisiert werden
(OTA), die Zeile `build_flags` entfernen (baut, am Gerät ungetestet).

**Frequenz-Fix:** Upstream rechnet die Empfangsfrequenz über `float` in MHz um und meldet 868.099975 statt 868.1.
TTN findet dazu keinen Kanal und verwirft jedes Paket dieses Gateways (`ns.up.join.drop`, „uplink channel not found“;
TTN-Ereignisse 18.12.2026 23:20 MEZ). Das Gateway steht dann in der Console als verbunden mit Uplinks, erscheint aber
in keinem `rx_metadata`. Fix: `_txRx.ino:657` formatiert die Frequenz ganzzahlig.

**Downlink-Fix:** Upstream hat fünf Fehler rund ums Senden, hier behoben:

| Fehler im Upstream | Wirkung | Fix |
|---|---|---|
| Nach dem Senden bleiben alle Funk-Interrupts gesperrt (`REG_IRQ_FLAGS_MASK` 0xFF) | kein Empfang bis zum nächsten Neuaufsetzen | `_stateMachine.ino:852` |
| Die Kanalerkennung (CAD) stellt die I/Q-Invertierung nach dem Senden nicht zurück | wie oben, bis zu rund 2 Minuten | `_loraModem.ino:1061` |
| `ipol` aus dem Downlink wird ignoriert, Register 0x33 bekommt 0x67 (Sendeseite nicht invertiert) | Logger erwarten Downlinks invertiert | `_loraModem.ino:853` |
| Bei 14 dBm wird der RFO-Ausgang gewählt, beim RFM95 hängt die Antenne an PA_BOOST | fast keine Abstrahlung | `_loraModem.ino:296` |
| Wartet die Firmware auf den Sendezeitpunkt, ist ihre Sekundenzählung danach veraltet und die Differenz läuft über | das Gateway setzt den Empfänger mitten in der Sendung neu auf, der Downlink bricht ab; betrifft jeden von TTN geplanten Downlink | `ESP-sc-gway.ino:752` und `:876` |

Gemessen am 21.12.2026 mit zwei Gateways nebeneinander, Testpakete auf 868,1 MHz mit SF7:

| | ohne Fix | mit Fix |
|---|---|---|
| erstes empfangenes Paket nach einem Downlink | nach 108 s und 127 s | sofort (2 Versuche) |
| Pakete von things4u, die das Nachbar-Gateway hörte | 0 von 6 | 5 von 7 |
| gesendete Downlinks mit 0,9 bis 5 s Wartezeit (`tmst` statt `imme`, wie von TTN) | 0 von 5 | 6 von 6 |

TTN plant Downlinks über things4u, wenn es das einzige Gateway ist, das den Uplink hörte (oder die anderen per
`downlink_path_constraint` gesperrt sind). Am 23.12.2026 kamen 3 von 3 solcher Downlinks beim Logger an
(beelogger08, Kennung: nächster Uplink trägt `Service 90`, `src/STM32_sendeplan.ino:313`). Hören mehrere Gateways
den Uplink, wählt TTN meist ein anderes (21.12.2026: 0 von 13 über things4u).
Die Sendeleistung begrenzt die Firmware auf 14 dBm (`_txRx.ino:292`).

### Einstellungen vor dem Bau

`things4u/src/configNode.h`:

| Eintrag | Bedeutung |
|---|---|
| `wpa[]` | WLAN-Netze mit Kennwort, werden der Reihe nach probiert (`_WiFi.ino:241`) |
| `_DESCRIPTION`, `_EMAIL`, `_LAT`, `_LON` | Angaben, die ans Netz gemeldet werden |
| `nodes[]`, `decodes[]` | optional: Namen und Sitzungsschlüssel eigener Sender, damit die Web-Seite sie entschlüsselt anzeigt |

`things4u/src/configGway.h` (Auswahl):

| Schalter | Wert | Bedeutung |
|---|---|---|
| `_PIN_OUT` | 2 | Pinbelegung, siehe oben (Upstream: 1) |
| `_CHANNEL` | 0 | Kanal 0 = 868,1 MHz |
| `_SPREADING` | SF9 | Startwert; die gespeicherte Einstellung aus der Web-Seite hat Vorrang |
| `_CAD` | 1 | Kanalerkennung (mehrere SF) |
| `_OLED` | 0 | kein Display (Upstream: 1) |
| `_TTNSERVER`, `_TTNPORT` | eu1, 1700 | Ziel |
| `_GATEWAYNODE` | 0 | Gateway sendet selbst keine Sensordaten |
| `NTP_TIMESERVER`, `NTP_TIMEZONES` | de.pool.ntp.org, 1 | Uhr (Upstream: nl, 2) |

### Web-Seite

Auf Port 80 ohne Login (`_wwwServer.ino:1483` ff.). Dort lassen sich unter anderem SF (`/SF=1`, `/SF=-1`), Frequenz
(`/FREQ=1`, `/FREQ=-1`), CAD und Debug-Ausgaben umschalten; `/FORMAT` löscht das Dateisystem, `/RESET` die
Paketstatistik und die Liste gesehener Sender, `/BOOT` die Systemzähler, `/REBOOT` startet neu. Die Einstellungen liegen in `/gwayConfig.txt`, gesehene Sender in `/gwaySeen.txt`.
Die Seite gehört deshalb nicht ins offene Internet.

## Etwas ändern

1. Sicherung ziehen (`gw.sh sichern`).
2. Quelle oder Konfiguration ändern, `gw.sh bauen`.
3. `gw.sh flashen`: ersetzt nur das Programm, das Dateisystem ab `0x200000` bleibt.
4. Kontrolle: in der TTN-Konsole muss das Gateway „connected“ sein und Uplinks zählen.
5. Geht es nicht: `gw.sh zurueck` mit der Sicherung.

## Fehlersuche

| Beobachtung | Prüfen |
|---|---|
| things4u: kein WLAN | seriell mit 115200 Baud: welche SSID wird probiert? Eintrag in `wpa[]` |
| pulsartronic: seriell fast stumm | 9600 Baud einstellen; es kommen nur wenige Startmeldungen (`Starting WAN system`, `Connected to`), mehr zeigen Web-Oberfläche und TTN |
| pulsartronic: TTN-Status zeigt `txin` größer als `txok` | Downlinks kommen an, werden aber nicht gesendet: `freq.min`/`freq.max` in `rfm.json` prüfen |
| TTN „connected“, aber keine Uplinks | Frequenz und SF passen zum Sender? Pinbelegung? |
| TTN zählt Uplinks, Gateway fehlt aber in `rx_metadata` | Frequenz im Paket nicht exakt (things4u ohne Frequenz-Fix: 868.099975) |
| things4u: nach einem Downlink minutenlang keine Uplinks | Stand ohne Downlink-Fix; aus diesem Repo neu bauen und flashen |
| things4u: Seriell zeigt `txLoraModem`, danach aber kein `TXDONE` | Sendung abgebrochen, Stand vor dem 21.12.2026 20 Uhr; aus diesem Repo neu bauen und flashen |
| Uhr um Stunden daneben | Zeitzone (`NTP_TIMEZONES` bzw. `ntp.json`) |
