
import Foundation
import Combine

enum TimerMode: String, CaseIterable, Identifiable {
    case countdown = "倒计时"
    case overtime = "负计时"
    case stopwatch = "正计时"
    var id: String { rawValue }
}

final class TimerEngine: ObservableObject {
    @Published var remaining: TimeInterval = 300
    @Published var running: Bool = false
    @Published var mode: TimerMode = .countdown
    
    private var total: TimeInterval = 300
    private var tick: AnyCancellable?
    private let step: TimeInterval = 1
    
    func configure(hours: Int, minutes: Int, seconds: Int, mode: TimerMode) {
        self.mode = mode
        switch mode {
        case .countdown, .overtime:
            total = TimeInterval(hours*3600 + minutes*60 + seconds)
            remaining = total
        case .stopwatch:
            total = 0
            remaining = 0
        }
    }
    
    func start() {
        if tick == nil {
            tick = Timer.publish(every: step, on: .main, in: .common).autoconnect().sink { [weak self] _ in
                self?.onTick()
            }
        }
        running = true
    }
    func pause() { running = false }
    func reset() {
        running = false
        switch mode {
        case .countdown, .overtime: remaining = total
        case .stopwatch: remaining = 0
        }
    }
    private func onTick() {
        guard running else { return }
        switch mode {
        case .countdown:
            if remaining > 0 { remaining -= step } else { running = false }
        case .overtime:
            remaining -= step
        case .stopwatch:
            remaining += step
        }
    }
    func formatted(_ interval: TimeInterval) -> String {
        let sign = interval < 0 ? "-" : ""
        let t = abs(Int(interval.rounded(.towardZero)))
        let h = t / 3600
        let m = (t % 3600) / 60
        let s = t % 60
        if h > 0 { return String(format: "%@%02d:%02d:%02d", sign, h, m, s) }
        else { return String(format: "%@%02d:%02d", sign, m, s) }
    }
}
