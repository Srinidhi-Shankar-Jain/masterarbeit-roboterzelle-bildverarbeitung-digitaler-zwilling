# Digitaler Zwilling und Überwachung mit CODESYS Depictor

Im Rahmen der Masterarbeit wurde ein eigenes CODESYS-Depictor-Modell erstellt und mit den aktuellen SoftMotion-Zuständen verbunden.

## Implementierter Datenpfad

```text
Roboter-Anwendungsprogramm
        -> Achsgruppe / SoftMotion
        -> aktuelle Gelenkstellungen A1..A6
        -> GVL_Depictor.lrA1..lrA6
        -> Gelenktransformationen in Depictor
```

Das SPS-Hauptprogramm liest außerdem die aktuellen kartesischen TCP-Koordinaten im Maschinenkoordinatensystem (MCS) zur Überwachung und für Kollisionswarnungen aus.

## Nachgewiesener Funktionsstand

- Aktuelle Gelenkstellungen des realen Roboters bzw. von SoftMotion → Depictor: **implementiert und demonstriert**.
- Kartesische Überwachung des aktuellen TCPs: **implementiert**.
- Passive Kollisionswarnung für den Tisch: **in den vorhandenen Nachweisen erfolgreich getestet**.
- Allgemeine Warnbereiche für Förderband und Stange: Einschränkungen wurden festgestellt; eine einfache TCP-Bereichsprüfung reicht nicht für eine allgemeine geometrische Kollisionserkennung aus.
- Steuerung des realen Roboters durch den digitalen Zwilling: **nicht nachgewiesen**.
- Vollständige Kollisionsprüfung der Roboter- und Greifergeometrie: **nicht implementiert**.

## Modellierung und Ausrichtung

Für die spätere Abstimmung des physischen Aufbaus mit dem Modell wurden unter anderem folgende ungefähre Abmessungen gemessen:

| Größe | Wert |
| --- | ---: |
| Förderbandlänge | 145 cm |
| Förderbandbreite | 25,5 cm |
| Abstand zwischen Förderband und Roboterbasis | 17,5 cm |
| Abmessung der Roboterbasis | 18,5 cm |
| Roboterhöhe einschließlich Greifer | 117,5 cm |

Laut den Projektnachweisen war noch eine genaue Anpassung der virtuellen Roboter- und Förderbandposition erforderlich. Die vollständige Depictor-Szene und ihre Daten sind hier nicht enthalten, da sie zur ursprünglichen CODESYS-Projekt- und Visualisierungsumgebung gehören und keine portablen Quelltextmodule darstellen.
