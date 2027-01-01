# routevrij.lrvdlinden.app/beheer

Zelfde beheer als laadvrij.lrvdlinden.app/beheer, zonder laadpalen. Alleen statische bestanden in `website/beheer/`; ze gaan vanzelf mee in de website-ZIP.

| Scherm | Komt van |
|---|---|
| Dashboard, Navigatie, Bronnen | `https://laadvrij.lrvdlinden.app/beheer/api` (Routevrij gebruikt die server en database) |
| Cijfers, App Store, feedback, reviews, TestFlight, Weekoverzicht | `https://stats.lrvdlinden.app/api`, altijd met `app=routevrij` |
| Android | `/download/android.json` van de eigen site |

- Inloggen gebeurt in één keer bij allebei met de gedeelde beheer-inlog. De sleutels blijven 30 dagen in de browser van de beheerder (localStorage), er is geen cookie.
- Meldingen zijn gedeeld met Laadvrij: wissen, blokkeren en schakelaars gelden voor allebei. Routes van Routevrij telt de server apart (`routevrij` in `GET /beheer/navigatie`); kent de server dat nog niet, dan staat er "Routevrij en Laadvrij samen".
- Nooit tonen: losse toestellen, codes van melders (alleen een volgnummer), routes, plekken van gebruikers of internetadressen.
- Kaart: eigen SVG, Nederland van CBS en Kadaster, België en Duitsland van Natural Earth (publiek domein). Geen kaartdienst.
- Websitecijfers: `assets/site.js` stuurt alleen pagina, taal, verwijzende site en klik op de APK. De soort toestel (iPhone, iPad, Android, Mac, Windows, Overig) leidt de server af uit de User-Agent en bewaart hij als los dagtotaal in `soort_daily`. Regels op de server: `tel` in `web/api/_lib/apps.php` van app.lrvdlinden.stats.

Lokaal bekijken: start een Laadvrij-server met voorbeelddata (zie `beheer/README.md` daar) op poort 8101 en deze site op 8102, en open
`http://localhost:8102/beheer/?laad=http://localhost:8101/beheer/api&stats=http://localhost:8101/beheer/api` (demo / demo1234).
