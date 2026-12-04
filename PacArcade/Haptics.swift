import CoreHaptics
import UIKit

/// Тактильная отдача через CoreHaptics (с запасным вариантом UIImpactFeedbackGenerator).
final class Haptics {
    static let shared = Haptics()

    enum Kind { case turn, energizer, ghost, death }

    private var engine: CHHapticEngine?
    private let supported = CHHapticEngine.capabilitiesForHardware().supportsHaptics
    private var lastTurn: TimeInterval = 0

    func prepare() {
        guard supported else { return }
        do {
            let e = try CHHapticEngine()
            e.isAutoShutdownEnabled = true
            e.resetHandler = { [weak self] in
                try? self?.engine?.start()
            }
            try e.start()
            engine = e
        } catch {
            engine = nil
        }
    }

    func play(_ kind: Kind) {
        if kind == .turn {
            let now = ProcessInfo.processInfo.systemUptime
            if now - lastTurn < 0.07 { return }
            lastTurn = now
        }
        guard supported, let engine else {
            fallback(kind)
            return
        }
        do {
            try engine.start()
            let pattern = try makePattern(kind)
            let player = try engine.makePlayer(with: pattern)
            try player.start(atTime: CHHapticTimeImmediate)
        } catch {
            fallback(kind)
        }
    }

    // MARK: Паттерны

    private func transient(_ intensity: Float, _ sharpness: Float, at time: TimeInterval) -> CHHapticEvent {
        CHHapticEvent(
            eventType: .hapticTransient,
            parameters: [
                CHHapticEventParameter(parameterID: .hapticIntensity, value: intensity),
                CHHapticEventParameter(parameterID: .hapticSharpness, value: sharpness)
            ],
            relativeTime: time
        )
    }

    private func continuous(_ intensity: Float, _ sharpness: Float, at time: TimeInterval, duration: TimeInterval) -> CHHapticEvent {
        CHHapticEvent(
            eventType: .hapticContinuous,
            parameters: [
                CHHapticEventParameter(parameterID: .hapticIntensity, value: intensity),
                CHHapticEventParameter(parameterID: .hapticSharpness, value: sharpness)
            ],
            relativeTime: time,
            duration: duration
        )
    }

    private func makePattern(_ kind: Kind) throws -> CHHapticPattern {
        var events: [CHHapticEvent] = []
        switch kind {
        case .turn:
            events = [transient(0.3, 0.5, at: 0)]
        case .energizer:
            events = [transient(0.7, 0.4, at: 0), transient(0.5, 0.3, at: 0.08)]
        case .ghost:
            events = [transient(1.0, 0.7, at: 0), continuous(0.6, 0.3, at: 0.02, duration: 0.15)]
        case .death:
            events = [transient(1.0, 0.8, at: 0), continuous(0.7, 0.2, at: 0.05, duration: 0.9)]
        }
        return try CHHapticPattern(events: events, parameters: [])
    }

    private func fallback(_ kind: Kind) {
        let style: UIImpactFeedbackGenerator.FeedbackStyle
        switch kind {
        case .turn: style = .light
        case .energizer: style = .medium
        case .ghost, .death: style = .heavy
        }
        UIImpactFeedbackGenerator(style: style).impactOccurred()
    }
}
