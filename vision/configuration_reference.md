# Konfigurationsreferenz der Bildverarbeitung

Der bereitgestellte finale Python-Implementierungsteil verweist auf einen Konfigurations- und Importabschnitt, der in der vorliegenden Datei fehlt. Die folgenden Einstellungen sind durch weitere Projektnachweise belegt. Sie dienen als Referenz und wurden nicht ungekennzeichnet in den originalen Quelltext eingefügt.

## Aus der Implementierung ableitbare Importe

```python
import math
import socket
import cv2
import numpy as np
import pyrealsense2 as rs
```

## Belegte Konfigurationswerte

```python
PLC_IP = "192.168.0.11"       # Private Laboradresse des Versuchsaufbaus
PLC_PORT = 5001

ROI = (322, 205, 116, 108)     # x, y, Breite, Höhe

MIN_OBJECT_AREA = 500
MAX_OBJECT_AREA = 15000
DIFFERENCE_THRESHOLD = 30

HEAD_END_FRACTION = 0.30
MIN_END_POINTS = 4

FORWARD_OFFSET_PX = 12.0
SIDE_OFFSET_PX = -2.0
RED_DOT_SIZE = 3

POSE_SAMPLE_COUNT = 30
MIN_HEAD_CONFIDENCE = 0.80
MAX_U_RANGE = 4
MAX_V_RANGE = 4

PICK_ABOVE_Z = 142.0
ROBOT_A = 148.7
ROBOT_B = 178.0
A6_LIMIT = 177.0
```

Der hochgeladene Implementierungsteil enthält selbst:

```python
CLEAR_MIN_AREA = 300
CLEAR_FRAMES_REQUIRED = 5
DISPLAY_SCALE = 6
```

## Affine XY-Transformation

```python
def camera_to_robot_xy(u, v):
    robot_x = 0.0602032109 * u + 1.75835554 * v - 121.398556
    robot_y = 1.83433394 * u + 0.0190422562 * v - 1095.88901
    return robot_x, robot_y
```

## Dokumentierte Umrechnung der Orientierung

```python
def wrap180(angle):
    # Prinzip: Winkel auf den Bereich [-180, +180] normieren.
    ...


def camera_angle_to_a6(camera_angle):
    return wrap180(-camera_angle)


def camera_angle_to_robot_c(camera_angle):
    a6 = camera_angle_to_a6(camera_angle)
    return wrap180(a6 + 16.0)
```

Der genaue ursprüngliche Implementierungstext von `wrap180` ist in der bereitgestellten finalen Datei nicht enthalten. Daher ist hier nur das dokumentierte Funktionsprinzip dargestellt.

## Nicht rekonstruierter finaler Wert

Der finale Python-Implementierungsteil verwendet den Bezeichner `MIN_REGISTRATION_RESPONSE`. Sein genauer Zahlenwert konnte nicht aus dem vorhandenen Quelltext bzw. den Nachweisen rekonstruiert werden. Vor einer vollständigen lauffähigen Reproduktion muss dieser aus dem ursprünglichen VS-Code-Konfigurationsabschnitt übernommen werden.
