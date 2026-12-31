import CarPlay

/// Routevrij in de auto. iOS geeft een eigen kaartvenster; CarPlayNavi doet de rest. Zie ios/CARPLAY.md.
@MainActor
final class CarPlayScene: UIResponder, CPTemplateApplicationSceneDelegate {
    private var navi: CarPlayNavi?
    // Een route die iOS of Siri aan je standaard navigatie-app geeft terwijl CarPlay aan staat.
    func scene(_ s: UIScene, willConnectTo sessie: UISceneSession, options o: UIScene.ConnectionOptions) { o.urlContexts.forEach { Staat.shared.open(url: $0.url) } }
    func scene(_ s: UIScene, openURLContexts c: Set<UIOpenURLContext>) { c.forEach { Staat.shared.open(url: $0.url) } }
    func templateApplicationScene(_ s: CPTemplateApplicationScene, didConnect c: CPInterfaceController, to w: CPWindow) {
        Staat.shared.locatie.inAuto = true; Staat.shared.locatie.start(); navi = CarPlayNavi(c, w)
    }
    func templateApplicationScene(_ s: CPTemplateApplicationScene, didDisconnect c: CPInterfaceController, from w: CPWindow) {
        navi?.weg(); navi = nil; Staat.shared.locatie.inAuto = false
        if UIApplication.shared.applicationState != .active { Staat.shared.locatie.stop() }
    }
}
