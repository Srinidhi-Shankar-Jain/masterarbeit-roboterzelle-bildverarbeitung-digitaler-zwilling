# Masterarbeit – Bildgeführte Roboterzelle mit digitalem Zwilling

Dieses Portfolio-Projekt dokumentiert die Entwicklung und Implementierung einer automatisierten Roboterzelle für bildgeführte Greif- und Ablagevorgänge (Pick-and-Place). Das System verbindet **CODESYS mit IEC 61131-3 Structured Text (ST)**, **CODESYS SoftMotion**, **Python**, **OpenCV**, eine **Intel RealSense**-Kamera, eine TCP/IP-Socket-Kommunikation, die Kamera-Roboter-Kalibrierung, die Steuerung von Förderband und Greifer sowie eine Visualisierung als digitaler Zwilling in **CODESYS Depictor**.

Dieses Repository enthält bewusst die relevanten, lesbaren Quellcodemodule und die technische Dokumentation statt des vollständigen binären CODESYS-Projektarchivs. Gerätebeschreibungen, Herstellerbibliotheken, Visualisierungsdaten, generierte Dateien und andere projekt- oder herstellerinterne Inhalte werden nicht veröffentlicht.

## Systemübersicht

```mermaid
flowchart TD
    CAM["Intel RealSense RGB"] --> VIS["Bildverarbeitung mit Python und OpenCV"]
    VIS --> REG["Referenzregistrierung und Posenmessung über 30 Bilder im Stillstand"]
    REG --> CAL["Kamera-Roboter-Kalibrierung: U/V nach X/Y"]
    CAL --> POSE["Roboterpose: X, Y, Z, A, B, C"]
    POSE --> TCP["TCP/IP-Socket"]
    TCP --> PLC["CODESYS-SPS"]
    PLC --> SM["CODESYS SoftMotion"]
    SM --> ROBOT["6-Achs-Roboter"]
    PLC --> CONV["Förderband"]
    PLC --> GRIP["Magnetgreifer"]
    SM --> TWIN["CODESYS Depictor: Überwachung des realen Systems"]
```

## Technischer Funktionsumfang

- RGB-Werkstückerkennung in einem festen Bildausschnitt (ROI) mittels Hintergrundsubtraktion und Konturfilterung.
- Erkennung eines vollständig im ROI befindlichen Werkstücks als Auslöser für den Förderbandstopp.
- Bestimmung der gerichteten Werkstückorientierung anhand der Längsachse und der Unterscheidung der beiden Enden über deren Breite.
- Registrierung einer gespeicherten Referenzform mit `cv2.phaseCorrelate`, um einen werkstückbezogenen TCP-/Referenzpunkt bei Translation und Rotation zu verfolgen.
- Posenmessung im Stillstand über 30 akzeptierte Einzelbilder mit Median der U/V-Koordinaten, Abstimmung der Winkelrichtung, Stabilitätsgrenzen und Qualitätsprüfung der Registrierung.
- Affine Kalibrierung anhand von zehn Messpunkten zur Umrechnung registrierter Bildkoordinaten (u, v) in Roboterkoordinaten (X, Y).
- Berechnung einer vollständigen kartesischen Roboterpose mit konfigurierten Z-, A- und B-Werten sowie winkelabhängiger C-Orientierung.
- Einfaches ASCII-basiertes TCP-Protokoll zwischen Python und CODESYS mit dem Nachrichtenabschlusszeichen `#`.
- Zustandsautomat in Structured Text für Materialzuführung, Kamera-Handshake, Greifen, Magnetgreifer, Transfer, Ablage, Freigabe, erneute Aktivierung, kontrollierten Stopp und Fehlerbehandlung.
- Auslesen der aktuellen Gelenkstellungen und TCP-Koordinaten zur Darstellung in Depictor sowie für Versuche mit passiven Kollisionswarnungen.

## Repository-Struktur

```text
.
├── README.md
├── .gitignore
├── requirements.txt
├── plc/
│   ├── PLC_PRG.st
│   ├── TCP_Test.st
│   ├── GVL_Vision.gvl
│   ├── GVL_Depictor.gvl
│   └── README.md
├── vision/
│   ├── vision_system.py
│   ├── README.md
│   └── configuration_reference.md
├── calibration/
│   ├── calibration_points.csv
│   ├── affine_calibration.py
│   └── README.md
├── digital_twin/
│   └── README.md
└── docs/
    ├── system_architecture.md
    ├── tcp_protocol.md
    ├── vision_pipeline.md
    └── known_limitations.md
```

## CODESYS-Quellcode

Die SPS-Dateien unter [`plc/`](plc/) stammen aus den **aktiven Projektobjekten** des bereitgestellten Archivs `Manage.project` (CODESYS V3.5 SP19 Patch 5). Historische, CODESYS-intern gespeicherte Programmrevisionen wurden bewusst nicht übernommen.

Das aktive Hauptprogramm `PLC_PRG` enthält unter anderem folgende Werte:

- `PickDownDistance = 31.0 mm`
- `PlaceDownDistance = 90.0 mm`
- `BasePlaceX = 259.51 mm`
- `BasePlaceY = 90.57 mm`
- `PlacePitchY = 50.0 mm`
- `TotalIterations = 3`
- Förderbandausgang `%QX48.4`
- Magnetgreiferausgang `%QX48.6`

Die Werte gelten für den konkreten Versuchsaufbau der Masterarbeit und sind keine allgemeinen Roboterparameter.

## Python-Quellcode der Bildverarbeitung

Die Datei [`vision/vision_system.py`](vision/vision_system.py) enthält den bereitgestellten finalen Implementierungsteil. Der ursprüngliche Import- und Konfigurationsabschnitt fehlt in diesem Quelltext. Deshalb werden darin mehrere Konstanten und Hilfsfunktionen verwendet, die nicht innerhalb der Datei definiert sind. Diese wurden **nicht nachträglich erfunden**. Die durch die Projektdokumentation belegten Werte sind in der [Konfigurationsreferenz](vision/configuration_reference.md) festgehalten. Der genaue Grenzwert `MIN_REGISTRATION_RESPONSE` konnte nicht aus den vorhandenen Unterlagen rekonstruiert werden.

## Kommunikationsprotokoll

CODESYS arbeitet als TCP-Server, Python als TCP-Client. Der Laboraufbau verwendete TCP-Port `5001` und eine private IPv4-Adresse gemäß RFC 1918. Die Nachrichten werden als ASCII übertragen und mit `#` abgeschlossen.

| Richtung | Nachricht | Zweck |
| --- | --- | --- |
| Python → SPS | `OBJECT_DETECTED=1#` | Werkstück vollständig im ROI; Zuführung stoppen und Wartezeit starten |
| SPS → Python | `CAPTURE_POSE=1#` | Förderband steht; Posenmessung im Stillstand starten |
| Python → SPS | `POSE,X,Y,Z,A,B,C#` | Geprüfte kartesische Greifpose übertragen |
| SPS → Python | `CHECK_ROI=1#` | Prüfung anfordern, ob der Aufnahmebereich frei ist |
| Python → SPS | `ROI_CLEAR=1#` | Aufnahmebereich frei; Bildverarbeitung für nächsten Zyklus aktivieren |

Weitere Informationen: [TCP/IP-Protokoll](docs/tcp_protocol.md).

## Kalibrierung

Die dokumentierte finale affine Koordinatentransformation lautet:

```text
X = 0.0602032109*u + 1.75835554*v - 121.398556
Y = 1.83433394*u + 0.0190422562*v - 1095.88901
```

Für die zehn Kalibrierpunkte ergab sich eine mittlere XY-Abweichung von ca. **3,66 mm** und eine maximale Abweichung von ca. **5,23 mm**. Diese Werte beschreiben die Anpassungsresiduen der Kalibrierung, nicht eine unabhängige Messung der Gesamtgenauigkeit des Roboters. Siehe [Kalibrierung](calibration/README.md).

## Digitaler Zwilling und nachgewiesener Projektstand

Die vorhandenen Projektnachweise belegen den TCP-Nachrichtenaustausch, den Betrieb der Kamera und Bildverarbeitung, die Stillstandsmessung über 30 Bilder, begrenzte Versuche zur Registrierung des roten Referenzpunkts, die Spiegelung realer Roboter-/SoftMotion-Zustände in Depictor und die Erprobung einer Kollisionswarnung für den Tisch.

Ein vollständig kombinierter physischer Zyklus mit sämtlichen finalen Korrekturen der Bildverarbeitung ist anhand der vorhandenen Nachweise jedoch nicht abschließend bestätigt.

Depictor dient als Visualisierungs- und Überwachungsebene vom realen System zum digitalen Modell. Eine bidirektionale Steuerung des realen Roboters durch den Zwilling oder eine vollständige Kollisionsprüfung der Robotergeometrie wird nicht beansprucht.

Weitere Informationen:

- [Systemarchitektur](docs/system_architecture.md)
- [Ablauf der Bildverarbeitung](docs/vision_pipeline.md)
- [Digitaler Zwilling](digital_twin/README.md)
- [Bekannte Einschränkungen](docs/known_limitations.md)

## Softwareabhängigkeiten und Projektumfang

Die Python-Abhängigkeiten stehen in [`requirements.txt`](requirements.txt). Der SPS-Quellcode benötigt zusätzlich die ursprüngliche CODESYS-Konfiguration, SoftMotion-Bibliotheken, die Roboter- und Achsgruppenkonfiguration sowie weitere projektinterne Objekte. Diese sind nicht als eigenständig lauffähige Textmodule enthalten.

Das ursprüngliche Archiv `Manage.project` wird bewusst nicht veröffentlicht, da es generierte und projektinterne Daten, Geräte- und Bibliothekskonfigurationen, Visualisierungsdaten sowie historische Revisionen enthalten kann. Dieses Repository stellt ausschließlich die ausgewählten Quelltexte und die zugehörige technische Dokumentation bereit.

## Lizenz

Für dieses Repository wurde keine Open-Source-Lizenz festgelegt.
