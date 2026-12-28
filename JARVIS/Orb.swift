import SwiftUI

struct Orb: View {
    let core: Color
    let glow: Color
    let deep: Color
    let asleep: Bool
    @State private var level = 0.0
    @State private var calledAt = Date.distantPast

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30)) { time in
            let t = time.date.timeIntervalSinceReferenceDate
            let breath = 1 + (asleep ? 0.015 : 0.03) * sin(t * 1.8)

            ZStack {
                ZStack {
                    Circle()
                        .fill(RadialGradient(colors: [.white, glow, core, deep],
                                             center: .center, startRadius: 0, endRadius: 65))
                    Circle()   // slow rotating shine
                        .fill(AngularGradient(colors: [.clear, .white.opacity(0.45), .clear,
                                                       glow.opacity(0.5), .clear], center: .center))
                        .rotationEffect(.degrees(t * 40))
                        .blur(radius: 10)
                    Circle()   // heart, grows with your voice
                        .fill(Color.white)
                        .frame(width: 28 + 30 * level, height: 28 + 30 * level)
                        .blur(radius: 10)
                }
                .clipShape(Circle())

                ForEach(0..<3, id: \.self) { i in
                    let p = (time.date.timeIntervalSince(calledAt) - Double(i) * 0.25) / 1.2
                    if p > 0 && p < 1 {
                        Circle().stroke(glow, lineWidth: 3)
                            .scaleEffect(1.1 + p * 0.7)
                            .opacity(1 - p)
                    }
                }
            }
            .frame(width: 130, height: 130)
            .scaleEffect(breath + 0.08 * level)
        }
        .onReceive(NotificationCenter.default.publisher(for: Notification.Name("jarvisLevel"))) {
            level = level * 0.6 + ($0.object as? Double ?? 0) * 0.4
        }
        .onReceive(NotificationCenter.default.publisher(for: Notification.Name("jarvisAwake"))) {
            if $0.object as? Bool == true { calledAt = Date() }
        }
    }
}
