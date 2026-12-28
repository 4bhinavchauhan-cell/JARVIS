import SwiftUI

// 💡 bulb flickers on, rings arrive, then the real eye melts in
struct BootSequence: ViewModifier {
    let color: Color
    @State private var start = Date()
    @State private var done = false

    // two short flickers, then it stays on
    private func brightness(_ e: Double) -> Double {
        if (0.2..<0.32).contains(e) { return 0.85 }
        if (0.6..<0.75).contains(e) { return 1 }
        //     if (0.2..<0.32).contains(e) { return 0.6 }
        //if (0.6..<0.75).contains(e) { return 0.85 }
        return min(1, max(0, (e - 1.1) / 0.3))
    }

    func body(content: Content) -> some View {
        TimelineView(.animation(paused: done)) { time in
            let e = done ? 10 : time.date.timeIntervalSince(start)
            let reveal = min(1, max(0, (e - 3.1) / 0.6))
            let light = brightness(e)

            content
                .opacity(reveal)
                .overlay {
                    if e < 3.8 {
                        ZStack {
                            Circle()
                                .fill(RadialGradient(colors: [color, .white, color, color],
                                                     center: .center, startRadius: 0, endRadius: 65))
                                .frame(width: 130, height: 130)
                                .shadow(color: color, radius: 35 * light)
                                .shadow(color: color, radius: 15 * light)   // 👈 extra glow

                                .opacity(light)
                            ForEach(0..<8, id: \.self) { i in
                                let p = min(1, max(0, (e - 1.5 - Double(i) * 0.16) / 0.4))
                                Circle()
                                    .trim(from: Double(i) / 8, to: Double(i) / 8 + 0.11)
                                    .stroke(color, lineWidth: 11)
                                    .frame(width: 140, height: 140)
                                    .scaleEffect(1.8 - 0.8 * p)
                                    .rotationEffect(.degrees((1 - p) * 120))
                                    .opacity(p)
                            }
                        }
                        .opacity(1 - reveal)
                    }
                }
        }
        .task {
            try? await Task.sleep(for: .seconds(4))
            done = true
        }
    }
}
// ✨ blue and jumpy when audio plays
struct ParticleGalaxy: View {
    let color: Color
    @State private var mic = 0.0
    @State private var music = 0.0

    private func random(_ i: Int, _ k: Double) -> Double {
        let v = sin(Double(i + 1) * k) * 43758.5453
        return v - floor(v)
    }

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30)) { time in
            let t = time.date.timeIntervalSinceReferenceDate
            let playing = MusicEars.playing
            let dotColor = playing ? Color(red: 0, green: 0.9, blue: 0.8) : color
            Canvas { context, size in
                for i in 0..<120 {
                    let base = 82 + 22 * random(i, 12.9898)
                    let radius = playing
                        ? min(106, base + 30 * music * random(i, 7.77))
                        : base - (base - 78) * mic * 0.85
                    let angle = random(i, 78.233) * 2 * .pi + t * (0.15 + 0.35 * random(i, 39.425))
                    let dot = (1 + 2 * random(i, 4.1414)) * (playing ? 1 + music : 1)
                    let x = size.width / 2 + cos(angle) * radius
                    let y = size.height / 2 + sin(angle) * radius
                    let rect = CGRect(x: x - dot / 2, y: y - dot / 2, width: dot, height: dot)
                    let shine = playing ? 1 : 0.35 + 0.5 * random(i, 93.989)
                    let glow = dot * 6   // glow size
                    context.fill(
                        Path(ellipseIn: CGRect(x: x - glow, y: y - glow, width: glow * 2, height: glow * 2)),
                        with: .radialGradient(
                            Gradient(colors: [dotColor.opacity(0.5 * shine), dotColor.opacity(0.15 * shine), .clear]),
                            center: CGPoint(x: x, y: y), startRadius: 0, endRadius: glow))
                    context.fill(Path(ellipseIn: rect), with: .color(Color.white.opacity(shine)))
                }
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: Notification.Name("jarvisLevel"))) {
            mic = mic * 0.7 + ($0.object as? Double ?? 0) * 0.3
        }
        .onReceive(NotificationCenter.default.publisher(for: Notification.Name("jarvisMusic"))) {
            music = music * 0.5 + ($0.object as? Double ?? 0) * 0.5
        }
    }
}
