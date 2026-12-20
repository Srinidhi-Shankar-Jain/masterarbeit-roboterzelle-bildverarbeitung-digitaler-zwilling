# Kamera-Roboter-Kalibrierung

Die dokumentierte finale XY-Kalibrierung zwischen Kamera und Roboter basiert auf zehn Messungen des registrierten werkstückbezogenen TCP-/Referenzpunkts.

## Modell

Es wurde eine zweidimensionale affine Koordinatentransformation angepasst:

```text
X = 0.0602032109*u + 1.75835554*v - 121.398556
Y = 1.83433394*u + 0.0190422562*v - 1095.88901
```

Dabei sind:

- `u, v` die registrierten RGB-Bildkoordinaten in Pixeln;
- `X, Y` die kartesischen Roboterkoordinaten in Millimetern.

Die Z-Koordinate wird nicht durch diese affine Transformation bestimmt. Im späteren Laufzeitprogramm wurde ein konfigurierter Wert von `Z = 142.0 mm` für die Position oberhalb des Greifpunkts verwendet.

## Dokumentiertes Ergebnis der Anpassung

- Mittleres XY-Anpassungsresiduum: ca. 3,66 mm
- Maximales XY-Anpassungsresiduum: ca. 5,23 mm

Die Werte beziehen sich auf dieselben zehn Messpunkte, die für die Kalibrierung verwendet wurden. Sie sind **keine** unabhängige Messung der Gesamtgenauigkeit oder des Generalisierungsfehlers.

Die zehn Messpunkte sind in [`calibration_points.csv`](calibration_points.csv) enthalten. Die dokumentierte Abbildungsfunktion steht in [`affine_calibration.py`](affine_calibration.py).
