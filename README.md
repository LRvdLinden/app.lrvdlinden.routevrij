# Routevrij

Navigatie-app zonder account, reclame of tracking, voor Nederland, België en Duitsland. In het Nederlands, Duits, Frans en Engels.

| Map | Wat |
|---|---|
| `ios/` | iPhone, iPad, Apple Watch, widgets, Live Activity, Siri en CarPlay. Open `Routevrij.xcodeproj` in Xcode |
| `android/` | Android en Android Auto |
| `website/` | routevrij.lrvdlinden.app, gemaakt met `tools/bouw_site.py` |
| `talen/` | alle teksten van de apps. Wijzig `talen.txt`, `siri.txt` of `zinnen-siri.json` en draai `python3 talen/verdeel.py` |
| `design/` | het icoon |

De server is die van Laadvrij (`LRvdLinden/app.lrvdlinden.laadvrij`, map `website/beheer/api`). Routevrij stuurt `v: 3` mee.

## Workflows

- **Apple** compileert de iPhone- en Watch-app, zonder ondertekening.
- **Android** test en bouwt. Met de sleutel uit `app.lrvdlinden.secrets` ("Android signing") komt er een website-ZIP uit met de app erin.
- **Schermen** start de app in de simulator en maakt schermafbeeldingen, op branch `schermen-<taal>`.

© 2026 PixelForges. Alle rechten voorbehouden.
