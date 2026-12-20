# Ablauf der industriellen Bildverarbeitung

## Produktionsablauf

```text
RealSense RGB (640 × 480 bei 30 Bildern/s)
    -> fester Bildausschnitt (ROI)
    -> Graustufenbild
    -> Gauß-Filter (5 × 5)
    -> absolute Differenz zum aufgenommenen leeren Hintergrund
    -> binäre Schwellwertbildung
    -> morphologisches Öffnen (OPEN)
    -> morphologisches Schließen (CLOSE)
    -> Dilatation
    -> äußere Konturen
    -> Flächenfilterung
    -> größte gültige Werkstückkontur
    -> Prüfung: Werkstück vollständig im ROI
    -> Ereignis zum Förderbandstopp
    -> Wartezeit der SPS + CAPTURE_POSE
    -> Bestimmung von Längsachse und Richtung des Werkstückendes
    -> Rotation der Referenzmaske
    -> Bestimmung der Translation mittels Phasenkorrelation
    -> registrierter Werkstück-TCP-/Referenzpunkt
    -> 30 akzeptierte Einzelbilder im Stillstand
    -> Median U/V + Abstimmung der Winkelrichtung
    -> Stabilitäts-, Konfidenz- und Registrierungsprüfung
    -> affine Umrechnung U/V nach X/Y
    -> konfigurierte Z/A/B-Werte + winkelabhängiger C-Wert
    -> POSE-Nachricht an die SPS
```

## Bedingung für die vollständige Werkstückerfassung

Der Auslöser zum Stoppen des Förderbands hängt bewusst **nicht** von der Registrierungsqualität ab. Die größte gültige Kontur muss lediglich vollständig innerhalb der tatsächlichen ROI-Grenzen liegen:

```python
full_object = (
    bx > 0
    and by > 0
    and (bx + bw) < roi_w
    and (by + bh) < roi_h
)
```

Dadurch wird die Erkennung des bewegten Werkstücks von der rechenintensiveren und genaueren Registrierung im Stillstand getrennt.

## Referenzregistrierung

Bei der Referenzeinrichtung speichert das System eine gefüllte binäre Referenzmaske, den gerichteten Winkel des Werkstückendes und einen werkstückbezogenen TCP-/Referenzpunkt. Während der Produktionsmessung im Stillstand:

1. wird der aktuelle gerichtete Winkel des Werkstückendes berechnet;
2. wird die Referenzmaske um den relativen Winkel rotiert;
3. wird der gespeicherte TCP-Punkt um denselben Winkel gedreht;
4. wird die Translation mit `cv2.phaseCorrelate` bestimmt;
5. wird der gedrehte TCP-Punkt um die ermittelte Verschiebung versetzt.

## Messung über mehrere Bilder

Es werden 30 akzeptierte Einzelbilder im Stillstand erfasst. Vor der Übertragung einer Roboterpose werden der Median des registrierten U/V-Punkts, die Winkelrichtungsabstimmung zur Auflösung der 180°-Mehrdeutigkeit, Grenzwerte für die U/V-Spannweiten, Mindestkonfidenz für die Bestimmung des Werkstückendes, ein Grenzwert für die Registrierungsantwort und die A6-Grenzprüfung verwendet.
