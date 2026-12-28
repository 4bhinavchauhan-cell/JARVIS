import SwiftUI
import AppKit
import Combine
import IOKit.ps
import ServiceManagement

@main
struct MyApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var delegate
    var body: some Scene { Settings { EmptyView() } }
}

class AppDelegate: NSObject, NSApplicationDelegate {
    var window: NSPanel!
    var backdrops: [NSWindow] = []
    let ears = Ears()
    let music = MusicEars()// ✨ blue and jumpy when audio plays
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
                let dotColor = playing ? Color(red: 0.45, green: 0.85, blue: 1) : color
                Canvas { context, size in
                    for i in 0..<220 {
                        let base = 82 + 34 * random(i, 12.9898)
                        let radius = playing
                            ? min(128, base + 30 * music * random(i, 7.77))
                            : base - (base - 78) * mic * 0.85
                        let angle = random(i, 78.233) * 2 * .pi + t * (0.15 + 0.35 * random(i, 39.425))
                        let dot = (1 + 2 * random(i, 4.1414)) * (playing ? 1 + music : 1)
                        let x = size.width / 2 + cos(angle) * radius
                        let y = size.height / 2 + sin(angle) * radius
                        let rect = CGRect(x: x - dot / 2, y: y - dot / 2, width: dot, height: dot)
                        if playing {   // soft halo = glow
                            context.fill(Path(ellipseIn: rect.insetBy(dx: -dot, dy: -dot)),
                                         with: .color(dotColor.opacity(0.2)))
                        }
                        context.fill(Path(ellipseIn: rect),
                                     with: .color(dotColor.opacity(playing ? 1 : 0.3 + 0.6 * random(i, 93.989))))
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
    var activity: NSObjectProtocol?
    var booting = true

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        window = NSPanel(contentRect: NSRect(x: 0, y: 0, width: 260, height: 260),
                         styleMask: [.borderless, .nonactivatingPanel],
                         backing: .buffered, defer: false)
        window.isOpaque = false
        window.backgroundColor = .clear
        window.hasShadow = false
        window.level = .floating
        window.hidesOnDeactivate = false
        window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        let view = DragView(rootView: SphereView())
        view.sizingOptions = []
        window.contentView = view
        move(toCorner: false)
        window.orderFrontRegardless()
        showBackdrop()

        NSWorkspace.shared.notificationCenter.addObserver(
            self, selector: #selector(appChanged(_:)),
            name: NSWorkspace.didActivateApplicationNotification, object: nil)

        _ = AXIsProcessTrustedWithOptions(["AXTrustedCheckOptionPrompt": true] as CFDictionary)
        if Bundle.main.bundlePath.hasPrefix("/Applications") {
            try? SMAppService.mainApp.register()
        }
        ears.start()
        music.start()
        activity = ProcessInfo.processInfo.beginActivity(
            options: .userInitiatedAllowingIdleSystemSleep, reason: "Listening for Jarvis")
        DispatchQueue.main.asyncAfter(deadline: .now() + 6) {
            self.booting = false
            let front = NSWorkspace.shared.frontmostApplication?.bundleIdentifier
            self.move(toCorner: front != "com.apple.finder" && front != Bundle.main.bundleIdentifier)
        }
    }

    func showBackdrop() {
        for screen in NSScreen.screens {
            let back = NSWindow(contentRect: screen.frame, styleMask: .borderless,
                                backing: .buffered, defer: false)
            back.backgroundColor = .black
            back.level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopWindow)) + 1)
            back.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
            back.ignoresMouseEvents = true
            back.isReleasedWhenClosed = false
            back.orderFront(nil)
            backdrops.append(back)
        }
    }
    
    // Finder (desktop) = big in the centre, any other app = small in the corner
    @objc func appChanged(_ note: Notification) {
        if booting { return }
        guard let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication,
              app.bundleIdentifier != Bundle.main.bundleIdentifier
                else { return }
        move(toCorner: app.bundleIdentifier != "com.apple.finder")
    }

    func move(toCorner: Bool) {
        guard let screen = NSScreen.main else { return }
        let area = screen.visibleFrame
        let s: CGFloat = toCorner ? screen.frame.height / 10 / 151 : 1
        let w = 300 * s, h = 350 * s
        let origin = toCorner
            ? NSPoint(x: area.maxX - w, y: area.maxY - h)
            : NSPoint(x: area.midX - w / 2, y: area.midY - h / 2)
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.45
            window.animator().setFrame(NSRect(x: origin.x, y: origin.y, width: w, height: h), display: true)
        }
    }
}

class DragView: NSHostingView<SphereView> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func mouseDown(with event: NSEvent) { window?.performDrag(with: event) }
}
struct SphereView: View {
    @State private var awake: Bool? = nil
    @State private var words = ""
    @State private var battery = 1.0
    @State private var now = Date()
    private let timer = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    private var theme: (dark: Color, mid: Color, bright: Color, eye: Color) {
        let palettes: [[Color]] = [
            [Color(red: 0.35, green: 0, blue: 0), Color(red: 0.86, green: 0.08, blue: 0.24),
             Color(red: 1, green: 0.14, blue: 0), Color(red: 0.88, green: 0.07, blue: 0.37)],
            [Color(red: 0.55, green: 0.42, blue: 0.05), Color(red: 1, green: 0.75, blue: 0),
             Color(red: 1, green: 0.84, blue: 0), Color(red: 0.88, green: 0.68, blue: 0)],
            [Color(red: 0, green: 0.22, blue: 0.1), Color(red: 0, green: 0.65, blue: 0.35),
             Color(red: 0, green: 1.5, blue: 0.7), Color(red: 0.08, green: 0.86, blue: 0.24)]
        ]
        let parts = Calendar.current.dateComponents([.hour, .minute, .second], from: now)
        let hour = parts.hour ?? 0
        let band = hour < 12 ? 0 : hour < 17 ? 1 : 2
        let start = [0, 12, 17][band]
        let seconds = (hour - start) * 3600 + (parts.minute ?? 0) * 60 + (parts.second ?? 0)
        let p = min(1, Double(seconds) / 60)   // melts over one minute
        let c = (0..<4).map { palettes[(band + 2) % 3][$0].mix(with: palettes[band][$0], by: p) }
        return (c[0], c[1], c[2], c[3])
    }

    var body: some View {
        let listening = awake == true
        let asleep = awake == false
        let colors = theme
        let green = colors.bright   // the current theme colour, not always green
        let hour = Calendar.current.component(.hour, from: now)
        let warning = hour < 12 ? Color.white : Color(red: 0.86, green: 0.08, blue: 0.24)
        let ring = battery <= 0.2 ? [warning, warning]
            : [colors.dark, colors.mid, colors.bright, colors.dark]

        GeometryReader { geo in
            TimelineView(.animation(paused: !listening)) { time in
                let t = time.date.timeIntervalSinceReferenceDate
                VStack(spacing: 0) {
                    ZStack {
                        Orb(core: colors.eye, glow: colors.bright, deep: colors.dark, asleep: asleep)
                        Circle()
                            .stroke(Color.white.opacity(0.15), lineWidth: 11)
                            .frame(width: 140, height: 140)
                        Circle()
                            .trim(from: 0, to: battery)
                            .stroke(AngularGradient(colors: ring, center: .center),
                                    lineWidth: 11)
                            .rotationEffect(.degrees(-90))
                            .frame(width: 140, height: 140)
                        ChargingSurge(color: green)
                    }
                    .opacity(asleep ? 0.4 : 1)
                    .shadow(color: green.opacity(asleep ? 0.15 : 0.8), radius: listening ? 32 : 12)
                    .offset(y: listening ? sin(t * 2.5) * 12 : 0)
                    .modifier(BootSequence(color: green))
                    .frame(width: 300, height: 260)
                    .background(ParticleGalaxy(color: green))

                    VoiceWaves(color: green)
                    .frame(height: 50)
                    .opacity(listening ? 1 : 0)

                    Text(asleep ? "Sleeping" : listening ? words : "Say “Jarvis”")
                        .font(.system(size: 17))
                        .foregroundColor(words.hasPrefix("Opening") && listening ? green : .white)
                        .lineLimit(1)
                        .frame(width: 280, height: 40)
                }
                .frame(width: 300, height: 350)
                .scaleEffect(geo.size.width / 300)
                .position(x: geo.size.width / 2, y: geo.size.height / 2)
            }
        }
        .contextMenu { Button("Quit Jarvis") { NSApp.terminate(nil) } }
        .onAppear { readBattery() }
        .onReceive(timer) { date in
            now = date
            readBattery()
        }
        .onReceive(NotificationCenter.default.publisher(for: Notification.Name("jarvisAwake"))) {
            awake = $0.object as? Bool
        }
        .onReceive(NotificationCenter.default.publisher(for: Notification.Name("jarvisText"))) {
            words = $0.object as? String ?? ""
        }
    }

    func readBattery() {
        let info = IOPSCopyPowerSourcesInfo().takeRetainedValue()
        let list = IOPSCopyPowerSourcesList(info).takeRetainedValue() as [CFTypeRef]
        for source in list {
            if let d = IOPSGetPowerSourceDescription(info, source)?.takeUnretainedValue() as? [String: Any],
               let now = d[kIOPSCurrentCapacityKey] as? Int,
               let max = d[kIOPSMaxCapacityKey] as? Int, max > 0 {
                battery = Double(now) / Double(max)
            }
        }
    }
}
