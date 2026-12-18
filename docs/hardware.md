# Hardware: Platine, Baugruppen, Pinbelegung

[← Übersicht](README.md)

Stand: 10.11.2026 · gilt für: STM32 261107 (Pinbelegung gleich wie 260705) · geprüft gegen Code: Commit a3ac566 (danach bis 9a536c5 in `src/` nur Kommentare und Solar-Vorgabe in `Config_LORA.h.example`, geprüft 19.11.2026) · Code-Änderungen danach (Sendeplan d3b1d87/03b4724/f2d7d3a, Include-Fix bb70cf4, BME280-Filter e5c87d0, `l_ID` 261122 a3eb246): Durchsicht 18.12.2026 nach Stichwörtern, Widersprüche berichtigt, nicht Zeile für Zeile neu geprüft

Die **Pinbelegung** stammt aus dem Code (`src/STM32_beelogger.h`, `src/STM32_LORA.ino`) und gilt für alle
Platinen. Die **Bauteilwerte** unter „Baugruppen“ sind aus Schaltplänen gelesen (siehe
[Schaltpläne](#schaltpläne)). Sie stehen nicht im Code und sind nicht nachgemessen. Vor einem Nachbau gegen
die Fertigungsdaten von beelogger.de prüfen.

## Schaltpläne

Die Schaltpläne stehen auf beelogger.de und sind dort urheberrechtlich geschützt. Deshalb sind sie hier nur
verlinkt, nicht kopiert. Seite: [beelogger-STM32 – Schaltung](https://beelogger.de/?p=211876).

| Plan | Platine | Inhalt |
|---|---|---|
| [BLK20_scm_NT.png](https://beelogger.de/wp-content/uploads/2026/03/BLK20_scm_NT.png) | BlackPill 2.0 (ab V1.4) | Stromversorgung: Lademodul, Spannungsregler, Lastschalter, Spannungsteiler |
| [STM32_BLK_12_nt_scm.png](https://beelogger.de/wp-content/uploads/2024/02/STM32_BLK_12_nt_scm.png) | BlackPill V1.2 | Stromversorgung mit SPV1040-Option |

Ein älteres Schaltplanbild `beelogger_STM32F4` von 2022, älter als V1.2, war die Grundlage für die Angaben zu
Funkmodul, Waagen, Temperatur und EEPROM. Die Stromversorgung ist gegen den Plan BlackPill 2.0 geprüft
(10.11.2026).

## Mikrocontroller

| Board | Chip | Flash | PlatformIO-Umgebung |
|---|---|---|---|
| BlackPill (WeAct) | STM32F411CE | 512 KB | `blackpill_f411ce` |
| BlackPill, ältere | STM32F401CC | 256 KB | `blackpill_f401cc` |
| BluePill | STM32F103CB | 128 KB | `bluepill_f103c8` (gebaut als F103CB) |

Der F103C8 (64 KB) reicht für LoRa nicht, der Code bricht mit `#error` ab. Andere Chips ebenfalls
(`#error " Board Part Number / Processor not supported"` in `STM32_beelogger.h`).

Der 32,768-kHz-Uhrenquarz (LSE) ist Pflicht: Die RTC läuft darauf (`rtc_stm.setClockSource(LSE_CLOCK)`)
und weckt den Logger aus dem Standby.

## Pinbelegung (aus dem Code)

| Funktion | Pin | Name im Code |
|---|---|---|
| LoRa NSS (Chip Select) | PA4 | `LMIC_NSS` |
| LoRa SCK / MISO / MOSI | PA5 / PA6 / PA7 | `LMIC_SCK`, `LMIC_MISO`, `LMIC_MOSI` |
| LoRa DIO0 / DIO1 | PA2 / PA3 | `LMIC_DIO0`, `LMIC_DIO1` |
| LoRa DIO2, RXTX, RST | nicht angeschlossen | `LMIC_UNUSED_PIN` |
| Wecken / Arbeitsschalter | PA0 (`INPUT_PULLDOWN`) | `WakeUp_Pin` |
| One-Wire (DS18B20) | PA8 | `ONE_WIRE_BUS` |
| Serielle Konsole, Flashen (FTDI) | PA9 (TX) / PA10 (RX) | `SER_TX`, `SER_RX` |
| Akkuspannung (ADC) | PB0 | `Batterie_messen` |
| Solarspannung (ADC) | PB1 | `Solarzelle_messen` |
| Peripherie ein (HIGH = ein) | PB5 | `Power_Pin` |
| I2C SCL / SDA | PB6 / PB7 | Standard-I2C |
| HX711 Nr. 1 DT / SCK (Waage 1 und 2) | PB8 / PB9 | `HX711_DT[0]`, `HX711_SCK[0]` |
| HX711 Nr. 2 DT / SCK (Waage 3 und 4) | BlackPill PB2 / PB10, BluePill PB10 / PB11 | `HX711_DT[1]`, `HX711_SCK[1]` |
| DHT 1 / DHT 2 | PB12 / PB13 | `DHT_Sensor_Pin[]` |
| LED | PC13 (LOW = an) | `blink_LED()` |
| ESP-Reset / SIM-Power (nicht für LoRa) | PB4 | `ESP_RESET`, `SIM_Power_Pin` |

Achtung bei HX711 Nr. 2: BlackPill und BluePill sind verschieden verdrahtet. Eine Platine für die BluePill
braucht für Waage 3 und 4 andere Leitungen als eine für die BlackPill.

## Baugruppen (laut Schaltplan, nicht im Code prüfbar)

- **Funkmodul:** RFM95 (SX1276, 868 MHz). Hängt an der geschalteten 3,3-V-Schiene, ist also im Schlaf aus,
  wenn der zweite MCP1702-33 und die Drahtbrücke *w*–*w* bestückt sind (siehe
  [LoRa-Modul je Platinenversion](#lora-modul-je-platinenversion)). Auf der gemessenen Platine BlackPill 1.5.1
  (Mike, 20.11.2026) hing er per Draht an der dauernden 3,3 V: 3,28 V am RFM95 bei gesperrtem Lastschalter
  (Multimeter), Folge siehe [haeufige_fehler.md](haeufige_fehler.md#akku-wird-leer-gesaugt).
  Nie ohne Antenne senden.
- **Waagen:** bis zu zwei HX711 mit je zwei Kanälen. Kanal A = Gain 128, Kanal B = Gain 32
  (`beelogger_HX711_STM.ino`). HX711 Nr. 1: Waage 1 (A) und 2 (B), Nr. 2: Waage 3 (A) und 4 (B).
- **Temperatur:** DS18B20 an One-Wire mit Pull-up 4,7 kΩ. Optional zwei DHT22 und I2C-Sensoren
  (BME280, SHT31, Si7021, BH1750).
- **EEPROM:** AT24C-Baustein am I2C, Adresse 0x57 (`AT24Cxx_CTRL_ID` in `STM32_beelogger.h`). Die Original-Firmware bis 230711 legte darin den Frame-Counter ab.
  Ab 260705 liegt er im RTC-Backup-Register (siehe [speicher.md](speicher.md)), der EEPROM-Code dafür
  steht hinter `#if 0`.
- **Stromversorgung:** eine Li-Ion-Zelle (18650), Solarzelle mit Lademodul „Solar-Charger 1.0“ (CN3065),
  zwei Spannungsregler MCP1702-33. Einer versorgt den Mikrocontroller dauernd, der zweite die Peripherie.
  Am Solareingang sitzt eine Diode (Plan BlackPill 2.0: 1N4004; Tabelle „Bauteile und Bezug“ auf beelogger.de:
  Schottky 1N5818, alternativ 1N5817/1N5819, dazu Zenerdiode 5,6 V 1–5 W; Seite gelesen 22.11.2026). Optional (Plan BlackPill 2.0): Step-up-Wandler MT3608 auf 5 V
  (`VCCSW`) mit Spannungsregler MCP1702-50; Bestückungsplatz für LF33CV (U1) parallel zum geschalteten MCP1702-33.
  Bis BlackPill V1.2 (und BluePill 1.02/1.04) gab es statt des Moduls eine SMD-Ladeschaltung mit SPV1040
  als Option, ab V1.3 ist sie entfernt (beelogger.de, „beelogger-STM32 – Platinenversionen“ und
  „Bauteile und Bezug“). Der Laderegler bestimmt die passende Schwelle `SolarSpannung_Sommertag`, siehe
  [intervalle.md](intervalle.md).
- **Lastschalter:** PB5 schaltet über Transistor und P-MOSFET die Peripherie-Schiene (Sensoren, HX711,
  RFM95). Der Plan beschriftet den MOSFET mit IRF5305; die Tabelle „Bauteile und Bezug“ nennt DMP4015SK3 oder
  STD26P3LLH6 (Logic-Level, U<sub>GS</sub> < 3 V; Seite gelesen 22.11.2026). Auf der gemessenen Platine 1.5.1 ist
  ein STD26P3LLH6 bestückt (Mike, 21.11.2026). Vor dem Schlafen setzt die Firmware PB5 auf LOW (`System_ShutDown()`).
- **Spannungsteiler:** 1 MΩ / 470 kΩ mit 100 nF für Akku (PB0) und Solar (PB1). Die Kondensatoren halten
  die Spannung am hochohmigen Teiler während der Wandlung stabil.
- **Optional:** serielle Leiste für FTDI, ESP8266-Fassung, SIM800 (für LoRa nicht nötig).

Strom gemessen an beelogger08 (BlackPill F411): Schlaf 18,1 µA, wach 24–34 mA (siehe
[abp_otaa.md](abp_otaa.md)).

## LoRa-Modul je Platinenversion

Nach der Seite „beelogger – LoRaWAN“ auf beelogger.de:

- **beelogger STM32 Version 2.0:** Das RFM95 wird direkt auf die Platine gelötet. Die 3,3-V-Versorgung, die
  auch für das ESP8266 vorgesehen ist, muss bestückt sein, dazu eine Drahtbrücke zwischen den mit *w*
  beschrifteten Lötpunkten.
- **Platinen bis Version 1.2:** Das RFM95 sitzt auf einem LoRa-Shield (Version 1.4; 1.3 hatte einen
  Layoutfehler bei der 5-V-Versorgung des HX711). Das Shield nimmt auch den zweiten HX711 für Waage 3 und 4 auf.
- **Antenne:** Draht mit 86 mm freier Länge (λ/4 bei 868 MHz), 0,6–0,8 mm stark. Alternativ eine
  868-MHz-Antenne über IPEX- oder SMA-Buchse.

Shield-Platine, Fertigungsdaten und Bauanleitung sind urheberrechtlich geschützt (T. Gurzan,
S. Ritzhaupt) und nur zur privaten Nutzung freigegeben. Sie stehen deshalb nicht hier. Download auf
beelogger.de.

## Spannungsmessung

ADC mit 12 Bit (`analogReadResolution(12)`). `Messe_Spannung()` in `STM32_LORA_utility.ino` mittelt
16 Messungen und rechnet mit dem Kalibrierpaar aus `Config_MULTI.h`:

```
Spannung [V] = map(ADC-Mittelwert, 0, Kalib_Bitwert, 0, Kalib_Spannung) / 1000
```

Die Vorlage hat `Kalib_Spannung = 1000`, `Kalib_Bitwert = 100`. Diese Werte sind Platzhalter und müssen je
Gerät ersetzt werden: [bauen_flashen.md](bauen_flashen.md#akkuspannung-kalibrieren).

Plausibilität: Der Teiler 470 / (1000 + 470) = 0,32 bringt 4,2 V Akku auf etwa 1,34 V am Pin, also rund
1670 Bit bei 3,3 V Referenz. An beelogger08 gemessen: 4,20 V bei 1648 Bit. Das passt zum Teiler.

## Offene Punkte

- Eine Stückliste mit geprüften Bauteilwerten fehlt.
- Funkmodul, Waagen, Temperatur und EEPROM sind nur gegen das Schaltplanbild von 2022 gelesen, nicht gegen
  einen Plan der Platine 2.0. Die Pinbelegung oben gilt unabhängig davon.
