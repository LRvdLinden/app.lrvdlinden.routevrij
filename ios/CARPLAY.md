# CarPlay

Routevrij gebruikt het recht **CarPlay Navigation App** (`com.apple.developer.carplay-maps`). Apple gaf dat op 31-12-2026 aan team EU3UY476T6 voor Laadvrij.
Het recht staat per app-ID. Voor `app.lrvdlinden.routevrij` moet je het dus apart aanzetten, en misschien apart aanvragen.

1. developer.apple.com > Certificates, Identifiers & Profiles > Identifiers > `app.lrvdlinden.routevrij`.
2. Zet CarPlay Navigation App en Default Navigation App aan. Staat CarPlay er niet bij, vraag het aan op developer.apple.com/carplay.
3. Nog geen recht? Zet `CARPLAY = False` in `maak_project.py` en draai `python3 maak_project.py`. De rest van de app werkt dan gewoon.

Testen: simulator, I/O > External Displays > CarPlay. Zonder microfoon: start een Debug-build met `-cpspraak "Dam 1 Amsterdam"`.

Afspraken van Apple: het venster toont alleen de kaart; alles anders gaat via de sjablonen. Verwijs nooit naar de iPhone.
Geef `pushTemplate`, `presentTemplate` en `dismissTemplate` altijd een completion mee, anders crasht de app bij een fout.

Op de kaart van CarPlay staan alleen je snelheid en het limietbord. Dat mag volgens een Apple-engineer (developer.apple.com/forums/thread/852888), zolang je er niet op kunt tikken en ze binnen de safe area staan. Verder geen panelen of knoppen op de kaart.
