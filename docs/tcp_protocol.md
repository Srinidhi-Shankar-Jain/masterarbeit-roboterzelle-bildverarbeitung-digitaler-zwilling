# TCP/IP-Kommunikationsprotokoll

## Architektur

- **CODESYS:** TCP-Server
- **Python:** TCP-Client
- **Transport:** IPv4-TCP-Stream-Socket
- **Port:** `5001`
- **Nachrichtenkodierung:** ASCII
- **Nachrichtenabschlusszeichen:** `#`
- **SPS-Adresse im Labor:** `192.168.0.11` (private Adresse gemäß RFC 1918, bei anderem Aufbau anzupassen)

## Nachrichten

### Python → CODESYS

`OBJECT_DETECTED=1#`

Wird gesendet, wenn die Bildverarbeitung für den Produktionsablauf aktiviert, die Referenz gespeichert und die vollständige Werkstückkontur innerhalb der tatsächlichen ROI-Grenzen liegt. Die SPS verarbeitet das Ereignis, stoppt das Förderband und startet die Wartezeit bis zur Messung.

`POSE,X,Y,Z,A,B,C#`

Wird nach einer gültigen Stillstandsmessung gesendet. `TCP_Test` liest die sechs Gleitkommawerte aus, schreibt diese in `GVL_Vision.rPickX ... rPickC` und setzt anschließend `GVL_Vision.xPoseValid`.

Beispielformat:

```text
POSE,371.160,-388.792,142.000,148.700,178.000,-74.000#
```

`ROI_CLEAR=1#`

Wird als Antwort auf `CHECK_ROI=1#` gesendet, wenn der ROI für die konfigurierte Anzahl aufeinanderfolgender Bilder frei bleibt.

### CODESYS → Python

`CAPTURE_POSE=1#`

Wird nach dem Förderbandstopp und der Wartezeit der SPS gesendet. Python löscht die bisherigen Messwerte und beginnt mit der Erfassung des registrierten TCP-Punkts im Stillstand.

`CHECK_ROI=1#`

Fordert Python auf, vor der erneuten Aktivierung des Zuführzyklus zu prüfen, ob der Aufnahmebereich frei ist.

## Nachrichtenbegrenzung und Pufferung

Beide Implementierungen verwenden `#` als Abschlusszeichen auf Anwendungsebene. Python puffert die nicht blockierend empfangenen Socket-Daten bis zum Erhalt des Abschlusszeichens. Der CODESYS-Server sammelt entsprechend die Empfangsdaten und verarbeitet vollständige Nachrichten.

## Neustart und Verbindungsabbau

Das aktive CODESYS-Programm `TCP_Test` enthält eine explizite Verbindungsabbau-Logik. Aktive Client- und Server-Sockets werden geschlossen, Verbindungszustände und Puffer zurückgesetzt und einmalig verwendete Kommunikationssignale gelöscht. Anschließend kann die Serverinitialisierung erneut gestartet werden. Am Server-Socket ist `SO_REUSEADDR` konfiguriert.

Im `finally`-Block der Python-Implementierung wird der TCP-Client geschlossen, die RealSense-Pipeline beendet und die OpenCV-Fenster werden geschlossen.
