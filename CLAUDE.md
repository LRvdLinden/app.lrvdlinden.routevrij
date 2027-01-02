# Routevrij: werkafspraken

- Privacy is de belofte van deze app. Bij een route, verkeer of zoeken gaat nooit een toestelcode mee; alleen bij een melding of stem die de gebruiker zelf doet.
  Geen statistieken over gebruikers, geen reclame, geen Google-diensten. Verandert er iets aan wat het toestel verlaat, pas dan ook het scherm "Jouw privacy", de privacyverklaring en de App Privacy-labels aan.
- Bundle-id en Android-pakket: `app.lrvdlinden.routevrij`; nooit wijzigen. Nu: 1.0.0, Apple build 5 (Léon, 2-1-2027, zelfde code als build 4; volgende is 6) en Android versionCode 4 (nieuw meldscherm en kaart normaal, 3D of satelliet, ook in CarPlay en Android Auto).
- Talen: Nederlands, Duits, Frans en Engels, overal. De sleutel is de Nederlandse zin.
- Flitspalen alleen in Nederland en standaard uit. In Duitsland zijn flitswaarschuwingen verboden.
- België: alleen verkeer in Vlaanderen. De app zegt dat eerlijk.
- iPhone en Android rekenen gelijk (`Navi`, `Rit`, `Mee`). De code komt uit Laadvrij: een fout daar zit vaak ook hier.
- Controle: in `android/` `./gradlew testDebugUnitTest`. Schermafbeeldingen: `RV_BEELD=/map RV_TAAL=de ./gradlew testDebugUnitTest --tests '*BeeldTest*'`.
- Geen geheimen in de repo of in een ZIP. Online zetten doet Léon zelf; geen GitHub Pages. Commits in het Nederlands.
- Teksten: nooit rechtstreeks in een vertaald bestand. Zin toevoegen in `talen/talen.txt` (nl|de|fr|en), `python3 talen/verdeel.py`, en in de code `tr("…")`. App Intents: `talen/siri.txt`.
- Project voor Xcode: `python3 ios/maak_project.py` (versie, build en CarPlay-recht staan bovenin). Site: `python3 tools/bouw_site.py`, teksten in `tools/teksten.py` en `tools/teksten_home.py` (tegels, animaties, Android-pagina). HTML niet met de hand wijzigen.
- Melden kan in NL, BE en DE; flitsers, flitspalen en verkeerscamera's alleen in NL. Een vaste paal, camera of maximumsnelheid bewaart de server langer, zonder code. De meldcode wisselt elke dag.
- De site heeft geen cookies en geen bestanden van anderen, dus ook geen cookiebanner. Ze telt alleen anonieme dagtotalen via `stats.lrvdlinden.app` (app `routevrij`): pagina, taal, verwijzende site, klikken op de APK en los daarvan de grove soort toestel (door de server uit de User-Agent, die niet wordt bewaard). Nooit internetadressen, unieke bezoekers of iets in de browser, en niets bij Do Not Track of Global Privacy Control. Komt er een telling bij, zet hem dan eerst in de privacyverklaring.
- Navigatie-animatie van de site: `website/assets/navi.js` (teksten uit `rit` in `teksten_home.py`). Schermen in `website/assets/app/`. Verander je css, js of beelden, verhoog dan `V` in `bouw_site.py`.
- Beheer: `website/beheer/` is alleen een pagina. Navigatie, meldingen en bronnen komen van de Laadvrij-server, App Store en websitecijfers van `stats.lrvdlinden.app`; zelfde inlog. Geen geheimen of database hier. Toon er geen toestellen, codes, routes of internetadressen. Uitleg: `docs/beheer.md`.
- Satellietbeeld: iPhone Apple, Android `Luchtfoto.kt` (PDOK voor Nederland, Digitaal Vlaanderen voor Vlaanderen en Brussel; geen open landelijke luchtfoto voor Duitsland). Kies je via de kaartknop (normaal, 3D, satelliet), ook onderweg; op Android eerst de uitleg, want Digitaal Vlaanderen vraagt dat vooraf te melden. Bronvermelding moet in beeld blijven.
- Hectometerpalen zitten in de app (`ios/App/palen.bin`, `res/raw/palen.gz`, gemaakt door `tools/palen_nl.py` in de Laadvrij-repo). "Waar ben ik?" en zoeken op een paal vragen niets aan een server; houd dat zo.
- Tekstborden (NDW) komen van de Laadvrij-server, met een vertaling van de bekende woorden. Kent de server een woord niet, dan is er alleen het beeld en zegt de stem niets. `Palen`, `Borden` en `BordKaart` zijn gelijk aan die van Laadvrij.
