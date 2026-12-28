import AppKit
import Speech
import AVFoundation

nonisolated final class Ears: @unchecked Sendable {
    private let recognizer = SFSpeechRecognizer(locale: Locale(identifier: "en-IN"))
    private let engine = AVAudioEngine()
    private var request: SFSpeechAudioBufferRecognitionRequest?
    private var task: SFSpeechRecognitionTask?
    private var session = 0
    private var heard = ""
    private var armed = 0
    private var awake = false
    private var pending: DispatchWorkItem?

    func start() {
        NotificationCenter.default.addObserver(
            forName: .AVAudioEngineConfigurationChange, object: engine, queue: .main) { _ in self.finish() }
        SFSpeechRecognizer.requestAuthorization { status in
            guard status == .authorized else { print("Speech not allowed"); return }
            AVCaptureDevice.requestAccess(for: .audio) { ok in
                guard ok else { print("Mic not allowed"); return }
                DispatchQueue.main.async { self.listen() }
            }
        }
    }

    private func listen() {
        session += 1
        let id = session
        let req = SFSpeechAudioBufferRecognitionRequest()
        request = req
        let input = engine.inputNode
        input.removeTap(onBus: 0)
        input.installTap(onBus: 0, bufferSize: 1024, format: input.outputFormat(forBus: 0)) { buffer, _ in
            req.append(buffer)
            if let samples = buffer.floatChannelData?[0] {
                var sum: Float = 0
                for i in 0..<Int(buffer.frameLength) { sum += samples[i] * samples[i] }
                let level = min(1, Double(sqrt(sum / Float(max(buffer.frameLength, 1)))) * 12)
                DispatchQueue.main.async {
                    NotificationCenter.default.post(name: Notification.Name("jarvisLevel"), object: level)
                }
            }
        }
        engine.prepare()
        do { try engine.start() } catch {
            print(error)
            DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
                if id == self.session { self.listen() }
            }
            return
        }
        task = recognizer?.recognitionTask(with: req) { result, error in
            let text = result?.bestTranscription.formattedString ?? ""
            let ended = error != nil || result?.isFinal == true
            DispatchQueue.main.async {
                guard id == self.session else { return }
                if !text.isEmpty {
                    self.heard = text
                    let low = text.lowercased()
                    if MusicEars.playing && self.armed != id && (low.contains("jarvis") || low.contains("open ")) {
                        self.armed = id
                        DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) {
                            if id == self.session { self.finish() }
                        }
                    }
                    NotificationCenter.default.post(name: Notification.Name("jarvisText"), object: text)
                    self.pending?.cancel()
                    let work = DispatchWorkItem { self.finish() }
                    self.pending = work
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.2, execute: work)
                }
                if ended { self.finish() }
            }
        }
    }

    // Runs after you stop talking
    private func finish() {
        pending?.cancel()
        if !heard.isEmpty { run(heard) }
        heard = ""
        session += 1
        engine.stop()
        engine.inputNode.removeTap(onBus: 0)
        request?.endAudio()
        task?.cancel()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { self.listen() }
    }

    private func run(_ spoken: String) {
        var spoken = spoken
        if MusicEars.playing,
           let r = spoken.range(of: "jarvis", options: [.caseInsensitive, .backwards])
                ?? spoken.range(of: "open ", options: [.caseInsensitive, .backwards]) {
            spoken = String(spoken[r.lowerBound...])
        }
        let marks = CharacterSet(charactersIn: " .?!,")
        var text = spoken.trimmingCharacters(in: marks)
        let said = text.lowercased().replacingOccurrences(of: ",", with: "")
        if said.hasSuffix("sleep jarvis") || said.hasSuffix("jarvis sleep") {
            awake = false
            NotificationCenter.default.post(name: Notification.Name("jarvisAwake"), object: false)
            return
        }
        for name in ["hey jarvis", "jarvis"] where text.lowercased().hasPrefix(name) {
            text = String(text.dropFirst(name.count)).trimmingCharacters(in: marks)
            awake = true
            NotificationCenter.default.post(name: Notification.Name("jarvisAwake"), object: true)
        }
        if !awake { return }
        let low = text.lowercased()
        print("Heard:", low)
        CommandRouter.run(text, low)
    }
}
