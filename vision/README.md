# Industrielle Bildverarbeitung mit Python und OpenCV

`vision_system.py` enthält den finalen bereitgestellten Implementierungsteil aus dem VS-Code-Projekt der Masterarbeit.

Der Quelltext umfasst folgenden Produktionsablauf:

1. Nicht blockierender TCP-Empfang von CODESYS
2. RealSense-RGB-Bildaufnahme mit 640 × 480 Pixeln bei 30 Bildern/s
3. Hintergrundsubtraktion und morphologische Operationen im festen ROI
4. Konturfilterung und Erkennung des vollständigen Werkstücks
5. Bestimmung der Längsachse und Richtung des Werkstückendes
6. Drehung der Referenzmaske und Translationsbestimmung durch Phasenkorrelation
7. Verfolgung des registrierten TCP-/Referenzpunkts
8. Erfassung von 30 akzeptierten Bildern im Stillstand
9. Median der U/V-Koordinaten und Abstimmung der Winkelrichtung
10. Gültigkeitsprüfung der Pose und A6-Grenzprüfung
11. Koordinatenumrechnung von Pixeln in Roboterkoordinaten und Übertragung von `POSE,X,Y,Z,A,B,C`
12. Handshake zur Prüfung des freien ROI und erneuten Aktivierung der Erkennung
13. Beenden der RealSense- und OpenCV-Verarbeitung sowie Schließen der TCP-Verbindung

## Vollständigkeit des Quellcodes

Der bereitgestellte finale Text beginnt mit dem Kalibrierungsabschnitt und enthält **nicht den ursprünglichen Import- und Konfigurationsabschnitt**. Der Implementierungsteil verweist daher auf Bezeichner wie `PLC_IP`, `ROI`, `POSE_SAMPLE_COUNT`, `camera_to_robot_xy`, `wrap180` und `MIN_REGISTRATION_RESPONSE`, die in der hochgeladenen Datei nicht definiert sind.

Um den ursprünglichen Quellstand zu bewahren, wird der fehlende Abschnitt nicht durch Annahmen ergänzt. In der [Konfigurationsreferenz](configuration_reference.md) sind die durch weitere Projektnachweise belegten Werte und Funktionen dokumentiert. Nicht rekonstruierbare Werte sind ausdrücklich gekennzeichnet.
