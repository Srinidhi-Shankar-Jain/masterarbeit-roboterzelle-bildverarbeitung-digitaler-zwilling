# Bekannte Einschränkungen und Grenzen der Nachweise

Dieses Repository unterscheidet bewusst zwischen implementierten Funktionen und Aussagen, die durch die vorhandenen Projektnachweise nicht abschließend bestätigt werden.

- Der hochgeladenen finalen Python-Datei fehlt der ursprüngliche Import- und Konfigurationsabschnitt. Der Implementierungsteil bleibt erhalten; belegte Einstellungen sind separat dokumentiert.
- Der genaue finale Zahlenwert von `MIN_REGISTRATION_RESPONSE` konnte aus dem vorhandenen Quelltext und den Nachweisen nicht rekonstruiert werden.
- Die Residuen der affinen Kalibrierung mit zehn Punkten (mittlere Abweichung ca. 3,66 mm, maximale Abweichung ca. 5,23 mm) beschreiben die Modellanpassung und beruhen nicht auf einem unabhängigen Validierungsdatensatz.
- Die beobachtete U/V-Schwankung von 0–1 Pixel bezieht sich auf die Wiederholbarkeit im Stillstand unter den untersuchten Bedingungen und nicht auf die absolute Positioniergenauigkeit des Roboters.
- Die Referenzregistrierung war in begrenzten manuellen Versuchen nach visueller Prüfung gut ausgerichtet. Die vorhandenen Nachweise bestätigen jedoch keinen abschließenden vollständigen Produktionszyklus mit allen neuen Korrekturen gleichzeitig.
- Bestimmte Roboterorientierungen können sich den Gelenk- oder Konfigurationsgrenzen nähern. Der Quellcode enthält eine dokumentierte A6-Grenzprüfung von ca. ±177°.
- Die Spiegelung der Gelenkstellungen vom realen System in Depictor ist belegt; eine Steuerung vom Zwilling zum realen System oder eine bidirektionale Synchronisierung wird nicht beansprucht.
- Passive Kollisionswarnungen beruhen hauptsächlich auf der TCP-Position und einfachen räumlichen Bereichen. Sie stellen keine vollständige Kollisionsprüfung der Roboter- und Greifergeometrie dar.
- Ein virtueller Test einer linearen Bewegung von der Nullposition zur Station führte zu einer nicht passenden kinematischen Konfiguration. Eine direkte, gelenkorientierte Startbewegung wurde als Korrektur vorgeschlagen; ein erfolgreicher korrigierter Testlauf ist nicht belegt.
- Die extrahierten Structured-Text-Dateien bilden kein vollständig ladbares CODESYS-Projekt. Sie benötigen die ursprüngliche Bibliotheks-, Geräte- und Achsgruppenkonfiguration.
