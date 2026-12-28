import SwiftUI
import Combine
import IOKit.ps

struct VoiceWaves: View {
    let color: Color
    @State private var level = 0.0
    private let shape = [0.3, 0.5, 0.8, 0.6, 1.0, 0.6, 0.8, 0.5, 0.3]

    var body: some View {
        HStack(spacing: 6) {
            ForEach(0..<9, id: \.self) { i in
                Capsule().fill(color)
                    .frame(width: 6, height: 6 + 42 * level * shape[i])
            }
        }
        .animation(.easeOut(duration: 0.12), value: level)
        .onReceive(NotificationCenter.default.publisher(for: Notification.Name("jarvisLevel"))) {
            level = $0.object as? Double ?? 0
        }
    }
}

struct ChargingSurge: View {
    let color: Color
    @State private var wasPlugged = true
    @State private var surgeAt = Date.distantPast
    private let check = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30)) { time in
            let e = time.date.timeIntervalSince(surgeAt)
            ZStack {
                if e < 2.5 {
                    ForEach([0.0, 180.0], id: \.self) { offset in
                        Circle()
                            .trim(from: 0, to: 0.18)
                            .stroke(Color.white, style: StrokeStyle(lineWidth: 11, lineCap: .round))
                            .rotationEffect(.degrees(e * 540 + offset - 90))
                            .shadow(color: color, radius: 10)
                            .opacity(min(1, (2.5 - e) * 2))
                    }
                }
            }
            .frame(width: 140, height: 140)
        }
        .onAppear { wasPlugged = plugged() }
        .onReceive(check) { _ in
            let isPlugged = plugged()
            if isPlugged && !wasPlugged { surgeAt = Date() }
            wasPlugged = isPlugged
        }
    }

    private func plugged() -> Bool {
        let info = IOPSCopyPowerSourcesInfo().takeRetainedValue()
        let type = IOPSGetProvidingPowerSourceType(info).takeUnretainedValue() as String
        return type == kIOPSACPowerValue
    }
}
