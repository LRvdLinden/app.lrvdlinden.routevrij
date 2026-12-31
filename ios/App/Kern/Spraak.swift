import AVFoundation
import Speech

/// Hoort één keer waar je heen wilt. De microfoon staat alleen aan zolang het scherm "Waar wil je heen?" open is.
/// Kan het toestel er zelf tekst van maken, dan blijft het geluid daar. Anders doet Apple het. Wij krijgen geen geluid.
final class Luisteraar: @unchecked Sendable {
    private let motor = AVAudioEngine(), slot = NSLock()
    private var verzoek: SFSpeechAudioBufferRecognitionRequest?, taak: SFSpeechRecognitionTask?
    private var tekst = "", sinds = Date.now, af = false

    static var gevraagd: Bool { SFSpeechRecognizer.authorizationStatus() != .notDetermined && AVAudioApplication.shared.recordPermission != .undetermined }
    static var mag: Bool { SFSpeechRecognizer.authorizationStatus() == .authorized && AVAudioApplication.shared.recordPermission == .granted }
    static func toestemming() async -> Bool {
        #if DEBUG
        if UserDefaults.standard.string(forKey: "cpspraak") != nil { return true }
        #endif
        let spraak = await withCheckedContinuation { (c: CheckedContinuation<Bool, Never>) in SFSpeechRecognizer.requestAuthorization { c.resume(returning: $0 == .authorized) } }
        guard spraak else { return false }
        return await AVAudioApplication.requestRecordPermission()
    }

    /// Klaar na anderhalve seconde stilte. Zonder een woord houdt het na 8 seconden op.
    func hoor() async -> String? {
        #if DEBUG
        if let t = UserDefaults.standard.string(forKey: "cpspraak") { try? await Task.sleep(for: .seconds(9)); return stand().af ? nil : t }
        #endif
        guard begin() else { stop(); return nil }
        let start = Date.now
        while !Task.isCancelled {
            try? await Task.sleep(for: .milliseconds(150))
            let s = stand(), nu = Date.now
            if s.af || (!s.tekst.isEmpty && nu.timeIntervalSince(s.sinds) > 1.5) || nu.timeIntervalSince(start) > (s.tekst.isEmpty ? 8 : 20) { break }
        }
        let t = stand().tekst.trimmingCharacters(in: .whitespacesAndNewlines); stop()
        return t.isEmpty ? nil : t
    }
    /// Ook als de bestuurder het scherm sluit.
    func stop() {
        slot.withLock { af = true }
        if motor.isRunning { motor.inputNode.removeTap(onBus: 0); motor.stop() }
        verzoek?.endAudio(); taak?.cancel(); verzoek = nil; taak = nil
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }
    private func stand() -> (tekst: String, sinds: Date, af: Bool) { slot.withLock { (tekst, sinds, af) } }

    private func begin() -> Bool {
        guard let h = SFSpeechRecognizer(locale: Locale(identifier: Taal.stem)), h.isAvailable else { return false }
        let a = AVAudioSession.sharedInstance()
        do { try a.setCategory(.playAndRecord, mode: .default, options: [.duckOthers, .allowBluetoothHFP, .defaultToSpeaker]); try a.setActive(true) } catch { return false }
        let v = SFSpeechAudioBufferRecognitionRequest(); v.shouldReportPartialResults = true; v.taskHint = .search; v.addsPunctuation = false; v.requiresOnDeviceRecognition = h.supportsOnDeviceRecognition      // kan het op het toestel, dan gaat er geen geluid naar Apple
        verzoek = v
        let vorm = motor.inputNode.outputFormat(forBus: 0); guard vorm.sampleRate > 0, vorm.channelCount > 0 else { return false }
        motor.inputNode.installTap(onBus: 0, bufferSize: 1024, format: vorm) { b, _ in v.append(b) }
        motor.prepare(); do { try motor.start() } catch { motor.inputNode.removeTap(onBus: 0); return false }
        taak = h.recognitionTask(with: v) { [weak self] r, f in
            guard let self else { return }
            self.slot.withLock {
                if let t = r?.bestTranscription.formattedString, t != self.tekst { self.tekst = t; self.sinds = .now }
                if f != nil || r?.isFinal == true { self.af = true }
            }
        }
        return true
    }
}
