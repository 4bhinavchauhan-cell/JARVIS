import AppKit
import ScreenCaptureKit
import CoreMedia

nonisolated final class MusicEars: NSObject, SCStreamOutput, SCStreamDelegate, @unchecked Sendable {
    nonisolated(unsafe) static var lastLoud = Date.distantPast
    static var playing: Bool { Date().timeIntervalSince(lastLoud) < 1 }
    private var stream: SCStream?
    private let queue = DispatchQueue(label: "jarvis.music")

    func start() {
        Task {
            do {
                let content = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: false)
                guard let display = content.displays.first else { return }
                let config = SCStreamConfiguration()
                config.capturesAudio = true
                config.excludesCurrentProcessAudio = true
                config.width = 2
                config.height = 2
                config.minimumFrameInterval = CMTime(value: 1, timescale: 1)
                let filter = SCContentFilter(display: display, excludingWindows: [])
                let new = SCStream(filter: filter, configuration: config, delegate: self)
                try new.addStreamOutput(self, type: .audio, sampleHandlerQueue: queue)
                try new.addStreamOutput(self, type: .screen, sampleHandlerQueue: queue)
                try await new.startCapture()
                stream = new
            } catch { print("Music:", error) }
        }
    }

    func stream(_ stream: SCStream, didStopWithError error: Error) {
        DispatchQueue.main.asyncAfter(deadline: .now() + 5) { self.start() }
    }

    func stream(_ stream: SCStream, didOutputSampleBuffer buffer: CMSampleBuffer, of type: SCStreamOutputType) {
        guard type == .audio else { return }
        var sum: Float = 0
        var count = 0
        try? buffer.withAudioBufferList { list, _ in
            for part in list {
                guard let data = part.mData?.assumingMemoryBound(to: Float.self) else { continue }
                let n = Int(part.mDataByteSize) / 4
                for i in 0..<n { sum += data[i] * data[i] }
                count += n
            }
        }
        let level = min(1, Double(sqrt(sum / Float(max(count, 1)))) * 4)
        DispatchQueue.main.async {
            if level > 0.02 { MusicEars.lastLoud = Date() }
            NotificationCenter.default.post(name: Notification.Name("jarvisMusic"), object: level)
        }
    }
}
