# Server: Schwarmalarm, Triggeralarme, Tageswächter

[← Übersicht](README.md)

Stand: 02.12.2026 · gilt für: Server-Skripte M.41 (Paket M41_261122) und M.40 (Paket M40_261109) ·
geprüft gegen Code: `beelogger1/beelogger_log.php` und `beelogger_mobileWatch.php` (Tageswächter-Aufruf) aus
M41_261122 am 26.11.2026; vorher M41_261110a am 19.11.2026 (Repo-Stand Commit 8c5fb97) und M40_261109, Commit
a688002; ReferenzZeit: Mail beelogger-Team 26.11.2026. Die Beschreibung von `beelogger_cron21.php` gilt für
M41_261201 (Code gelesen am 01.12.2026, nicht ausgeführt). Die Anzeigegrenze der ReferenzZeit ist gegen das
Paket M41_261202 geprüft (Vergleich mit M41_261201 am 02.12.2026, nicht ausgeführt).

Die Alarme laufen auf dem Server, nicht im Logger. Für LoRa-Logger gilt alles genauso, die Firmware weiß davon
nichts. Eingestellt wird in der Web-Konfiguration des Loggers (`beelogger_ini.php`). Zeilennummern beziehen sich
auf `beelogger1/beelogger_log.php`. Ablauf einer Meldung bis zum Speichern: [server.md](server.md).

| Alarm | wo | löst aus |
|---|---|---|
| [Schwarmalarm](#schwarmalarm) | `beelogger_log.php` bei jeder Meldung | anhaltender Gewichtsverlust einer Waage |
| [Triggeralarme](#triggeralarme) | `Triggeralarme()` nach dem Speichern | eine Datenreihe über oder unter einem Wert |
| [Tageswächter](#tageswächter) | `beelogger_cron21.php` oder `beelogger_mobileWatch.php?autowatch=…`, einmal am Tag | Logger hat seit 24 h nichts gesendet |

## Schwarmalarm

Zeile 871 ff., je Waage. Einstellungen: `$DifferenzGewichtArray` (Mindestverlust), `$DifferenzGewichtMaxArray`
(größere Verluste gelten als Messfehler), `$ReferenzZeitArray` (Minuten), Versand per Mail
(`$EmailSchwarmAlarmArray`) und/oder Push (`$PushSchwarmAlarmArray`). Zustand je Waage in `Schwarminfo.php`
(bei Multi-Loggern im Unterordner der Waage).

Geprüft wird nur, wenn der Service-Wert der aktuellen **und** der zuletzt gespeicherten Meldung unter 99 liegt.
Eine Durchsicht mit Arbeitsschalter löst also keinen Alarm aus ([server.md](server.md#service-wert)).

```
verlust = Gewicht(letzte gespeicherte Meldung) − Gewicht(jetzt, kompensiert)
wenn DifferenzGewicht < verlust < DifferenzGewichtMax:
    Referenz merken: Zeit und Gewicht der letzten Meldung
    wenn jetzt ≥ Zeit der letzten Meldung + ReferenzZeit:        ALARM
wenn eine Referenz gemerkt ist und jetzt ≥ Referenzzeit + ReferenzZeit:
    verlust = Referenzgewicht − Gewicht(jetzt)
    wenn DifferenzGewicht ≤ verlust < DifferenzGewichtMax:          ALARM (Verlust hält an)
    sonst: Referenz löschen (Gewicht wieder erreicht)
```

Bei einem Alarm löscht der Server die Referenz, zählt die laufende Nummer hoch (`No.1`, `No.2` … für
Nachschwärme) und schickt Mail und/oder Push mit Verlust und der Zeit seit dem möglichen Abgang. Ein Honigraum,
der zur Durchsicht abgehoben und vor Ablauf der ReferenzZeit wieder aufgesetzt wird, löst keinen Alarm aus.

**Mit LoRa beachten:** Der Vergleich läuft gegen die zuletzt **gespeicherte** Meldung. Meldungen, die die
[Speicherregel](server.md#speicherregel-mindestabstand) verwirft, zählen nicht. Laut beelogger-Team ist die
Schwarmlogik auf den 10-min-Takt ausgelegt; kürzere Intervalle bringen hier nichts
([ttn_einrichten.md, Abschnitt 8](ttn_einrichten.md#8-ttn-fair-use-policy)).

**ReferenzZeit länger als den Sendeabstand einstellen.** Beim ersten Verlust prüft der Server sofort, ob
seit der zuletzt gespeicherten Meldung schon die ReferenzZeit vergangen ist (`beelogger_log.php:927`). Ist
die ReferenzZeit nicht länger als der Abstand zwischen zwei gespeicherten Meldungen, trifft das immer zu:
Schon ein einzelner Ausreißer löst Alarm aus, die Prüfung „Verlust hält an“ (`beelogger_log.php:941`)
kommt nicht mehr zum Zug. Laut beelogger-Team muss die ReferenzZeit deshalb immer etwas über dem
Messzyklus liegen. Die Vorbelegung in der Quad-Konfiguration (5 bis 8 Minuten) ist nicht auf den Takt
abgestimmt (Mail beelogger-Team 26.11.2026). Die WLAN-, LTE- und GSM-Sketche senden bei einer
Gewichtsänderung über einem festen Limit sofort und bekommen nach einem Alarm vom Server 10 Minuten als
Messzyklus; bei LoRa geht das beelogger-Team von 5 bis 10 Minuten Messzyklus aus (gleiche Mail).
Beispiel aus eigenem Betrieb (21.11.2026): ein einzelner Fehlwert, 5 Minuten später wieder normal, gab
auf dem eigenen Server (ReferenzZeit 5 Minuten, 5-Minuten-Takt) und auf dem Community-Server Alarm. Fällt ein Paket aus, wird der
Abstand doppelt so lang; wer das überbrücken will, rechnet einen weiteren Sendeabstand dazu (eigene
Überlegung aus dem Code, nicht vom beelogger-Team). Ein echter Schwarm wird entsprechend später gemeldet.

**Automatik ab M41_261201** (`beelogger1/beelogger_config.php:1355-1367`): Bei **jedem** Speichern der
Konfiguration mit einem Sommer-Sendeabstand am Tag von höchstens 15 Minuten hebt der Server eine kleinere
ReferenzZeit auf Sendeabstand + 1 Minute an, auch wenn du den Abstand nicht geändert hast. Der Code fragt zwar
nach den bisher gespeicherten Werten, diese sind beim Speichern aber nicht geladen (belegt am 02.12.2026:
Speichern über `beelogger_show.php` lokal mit PHP 8.5 ausgeführt, Einzelgerät und Quad; am selben Tag auf einem
Webserver am Quad bestätigt, Speichern ohne Änderung machte aus 11 eine 16). Bei mehr als 15 Minuten ändert sich nichts.
Der Winter-Abstand fließt nicht ein: Auch im Winter wird angehoben, wenn der Sommer-Abstand höchstens 15 ist.
Beim Quad gibt es die abgefragten alten Variablen `$ReferenzZeit1` bis `$ReferenzZeit6` im Paket gar nicht. Ab M41_261202 zeigt das Eingabefeld bis
16 (`:2502`, `:2566`). In M41_261201 endete es bei 15: Bei 15 Minuten Abstand rechnete die Automatik 16,
angezeigt wurden 15. Prüfe den Wert nach dem Speichern.

**Die Sperre gilt auch bei Schwarmalarm.** Der Server prüft den Mindestabstand (220 s, auf community.beelogger.de von Oktober bis Februar 520 s) vor jeder Auswertung, der Bezug ist die Messzeit, nicht die Ankunftszeit (`beelogger_log.php:570-578`, geprüft gegen die Serverkopie `M41_261122_ServerSkripte`, nicht online gemessen). Ausnahmen gibt es nur für Service 99 (Arbeitsschalter, Meldung nur jünger als die letzte), Service unter 0 (Pegelmessung, 110 s) und die Testfunktion (Kalibriertemperatur 99.9, 55 s). Der Wert 99 taugt nicht als Trick für Sofort-Meldungen: Bei Service 99 entfallen für diese und die nächste Meldung die Gewichtsanmerkungen und das Durchsicht-Symbol wird gesetzt (`beelogger_log.php:736-749`). Ein Sofort-Uplink früher als 220/520 s nach dem letzten gespeicherten wird verworfen; das ist der Hintergrund von Aufgabe S5 in der [Planungsidee](planung/idee_sendeplan_schwarmalarm.md).

## Triggeralarme

`Triggeralarme()`, Zeile 1394. Bis zu vier frei einstellbare Alarme (`$TriggerAlarmArray[1..4]`). Zustand in
`Triggeralarm.php` (`$LastTriggerArray`, `$TriggerGesendetArray`).

| Feld | Bedeutung |
|---|---|
| `[1]`, `[2]` | Mail, Push (`aktiviert`) |
| `[3]` | Triggersensor: Nummer der Datenreihe (CSV-Spalte = Nummer + 1, siehe [server.md](server.md#was-gespeichert-wird-csv-dateien)) |
| `[4]`, `[5]` | Vergleich `<` (sonst gilt `>`) und Triggerwert |
| `[6]` | `9999` = nach dem ersten Alarm abschalten; sonst frühestens nach 24 h wieder |
| `[7]` | Anmerkung im Diagramm (`notes.csv`) |
| `[9]` | Push-Priorität |

Ablauf: Für jede neu gespeicherte Zeile in `week.csv` wird der Wert der Reihe verglichen. Ein Alarm geht nur raus,
wenn der Wert die Schwelle neu überschreitet (vorher nicht ausgelöst) **und** der letzte Alarm über 24 h
(86 400 s) zurückliegt. Fällt der Wert zurück, ist der Alarm wieder scharf.

## Tageswächter

Meldet Logger, die nichts mehr senden. Akkuwerte spielen keine Rolle.

**`beelogger_cron21.php`** (Stand M41_261201, als Cronjob stündlich oder zur Prüfstunde): läuft nur, wenn
`$GeneralAutowatch` in `general_ini.php` `p`, `m` oder `pm` ist und `$GeneralAutowatchTime` gleich der Stunde
`$Check_Hour` im Skript (`"21"`) oder `Alle` ist. Dann prüft es alle Logger-Ordner mit `$Watchdog = "aktiviert"`:

| Zustand von `week.csv` | Meldung |
|---|---|
| letzte Zeile jünger als 24 h | keine |
| älter als 24 h, jünger als 7 Tage | Logger inaktiv |
| älter als 7 Tage | keine (gilt als abgemeldet) |
| Datei fehlt | „Nie“ |

Versand: `m` = Mail, `p` = Pushover, `pm` = beides.

**Ab Werk wird nichts verschickt:** Das Skript kommt mit `$test = 1` (Zeile 12). Mail und Push gehen erst raus,
wenn du `$test = 0` setzt. `$report = 1` (Zeile 13) zeigt beim Aufruf im Browser, was geprüft wird. Die
Tageswert-Mail geht nur raus, wenn die aktuelle Stunde gleich `$Check_Hour` ist (mit `"Alle"` also nie).

**`beelogger_mobileWatch.php?autowatch=m|p|pm`**: dieselbe Prüfung über die Smartphone-Ansicht, für einen
täglichen Aufruf von außen (Cronjob, geplanter Abruf). Mail an `$Empfaenger_Email`, Push mit `$PushToken`/`$PushUser`.

## Versand: Mail, Pushover, Telegram

- **Mail** über PHP `mail()`. Der Webserver muss Mails senden können; der Absender (`$Absender_Email`) gehört
  meist zu einer Domain auf dem Server, sonst landet die Mail im Spam. Solange die Beispieladressen
  (`…@meineDomain.de`) eingetragen sind, schicken Schwarm- und Triggeralarm keine Mail.
- **Pushover:** `$PushToken`, `$PushUser` aus der Pushover-App.
- **Telegram:** `$T_Token`, `$T_Chat_Id`. Bot beim *BotFather* anlegen (`/newbot`), der Token steht in der
  Antwort. Chat-ID: dem Bot eine Nachricht schicken und `https://api.telegram.org/bot<TOKEN>/getUpdates` aufrufen.

Token, Chat-ID und Mailadressen gehören nur in `beelogger_ini.php` auf dem Server, nicht in Repos oder Foren.

## Weitergabe an andere Dienste

Nach dem Speichern schickt der Server die Werte je Waage an BEEP, iBeekeeper und ThingSpeak, wenn in der
Konfiguration aktiviert (Zeile 760 ff., `ExternDataOut()` Zeile 1216). BEEP und iBeekeeper bekommen
`time, t, t_i, h, h_i, l, bv, weight_kg`, dazu `p` (Luftdruck über 500), `rssi` und Bienenzähler-Werte,
wenn vorhanden.
