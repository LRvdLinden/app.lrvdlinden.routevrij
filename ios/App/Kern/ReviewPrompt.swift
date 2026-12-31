import StoreKit
import SwiftUI

enum ReviewPrompter {
    private static let eerste = "review.firstUseDate", laatste = "review.lastRequestDate"
    static func registerUse(now: Date = .now) { if UserDefaults.standard.object(forKey: eerste) == nil { UserDefaults.standard.set(now, forKey: eerste) } }
    static func isEligible(now: Date = .now) -> Bool {
        let d = UserDefaults.standard
        guard let e = d.object(forKey: eerste) as? Date, now.timeIntervalSince(e) >= 4 * 3600 else { return false }
        if let l = d.object(forKey: laatste) as? Date, now.timeIntervalSince(l) < 7 * 86_400 { return false }
        return true
    }
    static func markRequested(now: Date = .now) { UserDefaults.standard.set(now, forKey: laatste) }
}

/// Eerste keer na 4 uur gebruik, daarna hooguit één keer per week, en alleen op een rustig moment.
struct ReviewPromptModifier: ViewModifier {
    let isCalm: Bool
    @Environment(\.requestReview) private var requestReview
    @Environment(\.scenePhase) private var scenePhase
    @State private var taak: Task<Void, Never>?

    func body(content: Content) -> some View {
        content
            .onAppear { ReviewPrompter.registerUse() }
            .onChange(of: scenePhase) { _, f in if f == .active { plan() } else { taak?.cancel() } }
            .onChange(of: isCalm) { _, rustig in if rustig { plan() } else { taak?.cancel() } }
            .task { plan() }
    }
    private func plan() {
        taak?.cancel()
        guard isCalm, ReviewPrompter.isEligible() else { return }
        taak = Task { @MainActor in
            try? await Task.sleep(for: .seconds(4))
            guard !Task.isCancelled, isCalm, scenePhase == .active, ReviewPrompter.isEligible() else { return }
            ReviewPrompter.markRequested()
            requestReview()
        }
    }
}
extension View { func reviewPrompt(isCalm: Bool) -> some View { modifier(ReviewPromptModifier(isCalm: isCalm)) } }
