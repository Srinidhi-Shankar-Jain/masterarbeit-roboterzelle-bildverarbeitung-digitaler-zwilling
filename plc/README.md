# CODESYS – SPS-Programmierung in Structured Text

Dieser Ordner enthält die lesbaren aktiven CODESYS-Quelltexte aus dem bereitgestellten Projektarchiv der Masterarbeit.

## Dateien

- `PLC_PRG.st` – zentraler Roboter- und Prozesszustandsautomat, SoftMotion-Aufrufe, Förderband- und Magnetgreifersteuerung, Kamera-Handshake, Auslesen aktueller Gelenk- und TCP-Koordinaten sowie passive Kollisionswarnungen.
- `TCP_Test.st` – TCP-Server, Nachrichtenpufferung und -auswertung, Posenübertragung, Befehlsübermittlung sowie Logik für kontrollierten Socket-Abbau und Neustart.
- `GVL_Vision.gvl` – gemeinsame Variablen der Bildverarbeitung, Roboterpose, Handshake- und Kollisionsüberwachung.
- `GVL_Depictor.gvl` – Schnittstelle für die Gelenkwinkel des eigens erstellten Depictor-Modells.

## Wichtiger Hinweis

Die Textdateien sind **kein eigenständig lauffähiges CODESYS-Projekt**. Sie hängen von Objekten, Bibliotheken und Konfigurationen des ursprünglichen Projekts ab, einschließlich der Achsgruppen- und SoftMotion-Konfiguration, der Roboter-Template-Objekte, `GVL` und der Geräte- bzw. Herstellerkonfiguration.

Das ursprüngliche Projektarchiv ist in diesem öffentlichen Repository nicht enthalten, um generierte, gerätespezifische und hersteller- bzw. projektinterne Daten nicht weiterzugeben.

## Dokumentierte aktive SPS-Parameter

```text
PickDownDistance   = 31.0 mm
PlaceDownDistance  = 90.0 mm
BasePlaceX         = 259.51 mm
BasePlaceY         = 90.57 mm
PlacePitchY        = 50.0 mm
CurrentPlaceY init = 90.57 mm
TotalIterations    = 3
Conveyor_DO4       = %QX48.4
Magnet_DO6         = %QX48.6
```

Die Bewegungsaufrufe der aktiven Quelltexte verwenden folgende projektbezogene Parameter:

```text
MLA / MC_MoveLinearAbsolute:
  MCS, Velocity 300, Acceleration 800, Deceleration 800, Jerk 1500, Buffered

MLR / MC_MoveLinearRelative:
  MCS, Velocity 50, Acceleration 300, Deceleration 300, Jerk 1000, Buffered
```

Diese Werte beschreiben den konkreten Versuchsaufbau der Masterarbeit. Sie dürfen nicht ohne geeignete technische und sicherheitsbezogene Prüfung auf einen anderen Roboter übertragen werden.
