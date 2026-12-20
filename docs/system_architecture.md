# Systemarchitektur

## Steuerungs- und Datenfluss

```mermaid
sequenceDiagram
    participant V as Python/OpenCV
    participant P as CODESYS-SPS
    participant S as SoftMotion-Roboter
    participant C as Förderband
    participant G as Magnetgreifer

    P->>C: Förderband starten
    V->>V: Werkstück vollständig im ROI erkennen
    V->>P: OBJECT_DETECTED=1#
    P->>C: Förderband stoppen
    P->>P: 500 ms Wartezeit
    P->>V: CAPTURE_POSE=1#
    V->>V: Referenzregistrierung und 30 akzeptierte Bilder
    V->>V: U/V nach X/Y und Orientierung nach C
    V->>P: POSE,X,Y,Z,A,B,C#
    P->>S: MLA zur dynamischen Position oberhalb des Greifpunkts
    P->>S: MLR abwärts
    P->>G: Magnet einschalten
    P->>S: MLR aufwärts, Transfer, Ablage
    P->>V: CHECK_ROI=1#
    V->>P: ROI_CLEAR=1#
    P->>G: Magnet an der Ablageposition ausschalten
    S-->>P: Aktuelle TCP-Koordinaten X, Y, Z
```

Die aktuellen Gelenkstellungen A1 bis A6 werden zusätzlich aus SoftMotion an Depictor übertragen.

## Aufgaben der SPS

Der Zustandsautomat der SPS übernimmt die deterministische Ablaufsteuerung: Förderbandbefehle, Wartezeiten, Kamera-Anforderungen und Antwortsignale, Ausführung der SoftMotion-Befehle, zeitliche Greifersteuerung, Berechnung der Ablageposition, kontrollierter Stopp und Fehlerzustände.

## Aufgaben der Bildverarbeitung

Python und OpenCV übernehmen die Bildaufnahme, Vordergrundsegmentierung, Kontur- und Orientierungsanalyse, Bestimmung des registrierten Werkstück-TCPs, Stabilitätsprüfung über mehrere Bilder, Koordinatenumrechnung und die Übertragung der Greifpose.

## Aufgaben des digitalen Zwillings

Die Depictor-Ebene spiegelt aktuelle Gelenkstellungen zur Visualisierung und Überwachung. Sie wird hier nicht als bidirektionale übergeordnete Steuerung betrachtet.
