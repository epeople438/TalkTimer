
import SwiftUI
import AppKit
import Combine
import CoreGraphics

enum TimerTextColor: String, CaseIterable, Identifiable {
    case white = "白色"
    case black = "黑色"
    case gray = "灰色"
    case red = "红色"
    case green = "绿色"
    var id: String { rawValue }
    var color: Color {
        switch self {
        case .white: return .white
        case .black: return .black
        case .gray: return .gray
        case .red: return .red
        case .green: return .green
        }
    }
}

struct ContentView: View {
    @StateObject private var engine = TimerEngine()
    @AppStorage("hours") private var hours: Int = 0
    @AppStorage("minutes") private var minutes: Int = 5
    @AppStorage("seconds") private var seconds: Int = 0
    @AppStorage("overlayStyle") private var overlayStyleRaw: String = OverlayStyle.solid.rawValue
    @AppStorage("fontScale") private var fontScale: Double = 1.0
    @AppStorage("autoStartFullScreen") private var autoStartFullScreen: Bool = true
    @AppStorage("overlayAlpha") private var overlayAlpha: Double = 0.9
    @AppStorage("textColor") private var textColorRaw: String = TimerTextColor.white.rawValue
    @AppStorage("highestTop") private var highestTop: Bool = true
    @AppStorage("clickThrough") private var clickThrough: Bool = false
    
    @State private var showOverlay: Bool = false
    @State private var raiseCancellable: AnyCancellable?
    @State private var autoStartWatcher: AnyCancellable?
    
    var overlayStyle: OverlayStyle { OverlayStyle(rawValue: overlayStyleRaw) ?? .solid }
    var textColor: TimerTextColor { TimerTextColor(rawValue: textColorRaw) ?? .white }
    
    var body: some View {
        VStack(spacing: 18) {
            Text(engine.formatted(engine.remaining))
                .font(.system(size: 56, weight: .bold, design: .rounded))
                .padding(.top, 10)
            
            HStack(spacing: 12) {
                StepperField(title: "小时", value: $hours, range: 0...23)
                StepperField(title: "分钟", value: $minutes, range: 0...59)
                StepperField(title: "秒", value: $seconds, range: 0...59)
            }
            
            HStack(spacing: 12) {
                Picker("计时模式", selection: $engine.mode) {
                    ForEach(TimerMode.allCases) { m in Text(m.rawValue).tag(m) }
                }.frame(width: 180)
                Picker("悬浮窗样式", selection: $overlayStyleRaw) {
                    ForEach(OverlayStyle.allCases) { s in Text(s.rawValue).tag(s.rawValue) }
                }.frame(width: 160)
                Picker("字体颜色", selection: $textColorRaw) {
                    ForEach(TimerTextColor.allCases) { c in Text(c.rawValue).tag(c.rawValue) }
                }.frame(width: 140)
            }
            
            HStack(spacing: 18) {
                Toggle("全屏时自动启动", isOn: $autoStartFullScreen)
                Toggle("最高置顶", isOn: $highestTop)
                Toggle("点击穿透", isOn: $clickThrough)
            }
            
            HStack(spacing: 24) {
                HStack { Text("字体缩放"); Slider(value: $fontScale, in: 0.6...3.0).frame(width: 160) }
                HStack { Text("透明度"); Slider(value: $overlayAlpha, in: 0.0...1.0).frame(width: 160) }
            }
            
            HStack(spacing: 14) {
                Button(engine.running ? "暂停" : "开始计时") {
                    if !engine.running { engine.start() } else { engine.pause() }
                    openOverlay()
                }
                .keyboardShortcut(.space, modifiers: [])
                .buttonStyle(.borderedProminent)
                
                Button("重置") { engine.reset() }.keyboardShortcut("r")
                
                Button(showOverlay ? "关闭悬浮窗" : "打开悬浮窗") {
                    if showOverlay { OverlayController.shared.close(); showOverlay = false }
                    else { openOverlay() }
                }
            }
            
            TipBox()
            Spacer()
        }
        .padding(24)
        .onAppear {
            engine.configure(hours: hours, minutes: minutes, seconds: seconds, mode: engine.mode)
            armAutoStartWatcherIfNeeded()
        }
        .onChange(of: engine.mode) { _ in engine.configure(hours: hours, minutes: minutes, seconds: seconds, mode: engine.mode) }
        .onChange(of: hours) { _ in engine.configure(hours: hours, minutes: minutes, seconds: seconds, mode: engine.mode) }
        .onChange(of: minutes) { _ in engine.configure(hours: hours, minutes: minutes, seconds: seconds, mode: engine.mode) }
        .onChange(of: seconds) { _ in engine.configure(hours: hours, minutes: minutes, seconds: seconds, mode: engine.mode) }
        
        .onReceive(NSWorkspace.shared.notificationCenter.publisher(for: NSWorkspace.activeSpaceDidChangeNotification)) { _ in
            guard autoStartFullScreen else { return }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
                if isPresenterFrontmostAndFullscreen() {
                    engine.start(); openOverlay()
                }
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: NSWindow.didEnterFullScreenNotification)) { _ in
            guard autoStartFullScreen else { return }
            engine.start(); openOverlay()
        }
        
        .onReceive(NSWorkspace.shared.notificationCenter.publisher(for: NSWorkspace.activeSpaceDidChangeNotification)) { _ in
            OverlayController.shared.raise()
        }
        .onChange(of: highestTop) { _ in OverlayController.shared.highestTop = highestTop; OverlayController.shared.raise() }
        .onChange(of: clickThrough) { _ in OverlayController.shared.clickThrough = clickThrough; OverlayController.shared.raise() }
        .onChange(of: engine.running) { running in
            raiseCancellable?.cancel()
            if running {
                raiseCancellable = Timer.publish(every: 2, on: .main, in: .common)
                    .autoconnect()
                    .sink { _ in OverlayController.shared.raise() }
            } else {
                armAutoStartWatcherIfNeeded()
            }
        }
        .onChange(of: autoStartFullScreen) { _ in armAutoStartWatcherIfNeeded() }
    }
    
    private func armAutoStartWatcherIfNeeded() {
        autoStartWatcher?.cancel()
        guard autoStartFullScreen && !engine.running else { return }
        autoStartWatcher = Timer.publish(every: 0.5, on: .main, in: .common)
            .autoconnect()
            .sink { _ in
                if isPresenterFrontmostAndFullscreen() {
                    engine.start(); openOverlay()
                }
            }
    }
    
    func openOverlay() {
        showOverlay = true
        OverlayController.shared.highestTop = highestTop
        OverlayController.shared.clickThrough = clickThrough
        OverlayController.shared.show {
            OverlayView(style: overlayStyle,
                        running: engine.running,
                        startPause: { if engine.running { engine.pause() } else { engine.start() } },
                        reset: { engine.reset() },
                        textColor: textColor.color,
                        alpha: overlayAlpha)
            .environmentObject(engine)
            .frame(minWidth: 260, minHeight: 96)
        }
        OverlayController.shared.raise()
    }
    
    private func isPresenterFrontmostAndFullscreen() -> Bool {
        let presenters: Set<String> = [
            "com.apple.iWork.Keynote",
            "com.microsoft.Powerpoint",
            "com.apple.Preview",
            "com.adobe.Reader",
            "com.kingsoft.wpsoffice.mac"
        ]
        guard let app = NSWorkspace.shared.frontmostApplication,
              let bid = app.bundleIdentifier,
              presenters.contains(bid) else { return false }
        let options: CGWindowListOption = [.optionOnScreenOnly, .excludeDesktopElements]
        guard let list = CGWindowListCopyWindowInfo(options, kCGNullWindowID) as? [[String: Any]] else { return false }
        for win in list {
            let pid = win[kCGWindowOwnerPID as String] as? pid_t ?? 0
            if pid == app.processIdentifier {
                if let b = win[kCGWindowBounds as String] as? [String: CGFloat] {
                    let rect = CGRect(x: b["X"] ?? 0, y: b["Y"] ?? 0, width: b["Width"] ?? 0, height: b["Height"] ?? 0)
                    for screen in NSScreen.screens {
                        let f = screen.frame
                        let wOK = abs(rect.width - f.width) <= 2
                        let hOK = abs(rect.height - f.height) <= 2
                        if (wOK && hOK) { return true }
                    }
                }
            }
        }
        return false
    }
}

struct TipBox: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("提示").font(.headline)
            Text("空格：开始/暂停 · R：重置 · ‘最高置顶’压住全屏；‘点击穿透’不拦鼠标；悬浮窗可拖动并记住位置。")
                .foregroundColor(.secondary)
        }
        .padding(12)
        .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}

struct StepperField: View {
    let title: String
    @Binding var value: Int
    let range: ClosedRange<Int>
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.caption).foregroundColor(.secondary)
            HStack(spacing: 8) {
                Stepper("", value: $value, in: range).labelsHidden()
                Text("\(value)").frame(width: 36, alignment: .trailing).monospacedDigit()
            }
        }.frame(width: 120, alignment: .leading)
    }
}

struct OverlayView: View {
    let style: OverlayStyle
    @EnvironmentObject var engine: TimerEngine
    let running: Bool
    let startPause: () -> Void
    let reset: () -> Void
    let textColor: Color
    let alpha: Double
    @AppStorage("fontScale") private var fontScale: Double = 1.0
    
    var body: some View {
        switch style {
        case .solid:
            HStack(spacing: 12) {
                timerText
                ControlButtons(running: engine.running, startPause: startPause, reset: reset)
            }
            .padding(.horizontal, 16).padding(.vertical, 10)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(Color(NSColor.windowBackgroundColor).opacity(max(alpha, 0.05)))
                    .shadow(radius: 8, y: 2)
            )
            .padding(8)
        case .clear:
            VStack(spacing: 4) {
                timerText.opacity(max(alpha, 0.05))
                HStack(spacing: 8) {
                    Button(running ? "暂停" : "开始", action: startPause).buttonStyle(.bordered)
                    Button("重置", action: reset).buttonStyle(.bordered)
                }.opacity(0.8)
            }
            .padding(8)
            .background(Color.clear)
        }
    }
    
    private var timerText: some View {
        Text(engine.formatted(engine.remaining))
            .font(.system(size: 52 * fontScale, weight: .bold, design: .rounded))
            .foregroundColor(textColor)
            .monospacedDigit()
            .lineLimit(1)
            .minimumScaleFactor(0.3)
            .frame(minWidth: 160, maxWidth: 420)
    }
}

struct ControlButtons: View {
    let running: Bool
    let startPause: () -> Void
    let reset: () -> Void
    var body: some View {
        HStack(spacing: 8) {
            Button(running ? "暂停" : "开始", action: startPause).buttonStyle(.borderedProminent)
            Button("重置", action: reset).buttonStyle(.bordered)
        }
    }
}
