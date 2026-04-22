import AVFoundation
import CoreHaptics
import UIKit

final class SpeechController {
    private let synthesizer = AVSpeechSynthesizer()
    private var hapticEngine: CHHapticEngine?
    private var hapticPlayer: CHHapticPatternPlayer?
    private var currentProximity: ObstacleProximity = .clear

    init() {
        prepareHapticEngine()
    }

    // MARK: - Core Haptics Setup

    private func prepareHapticEngine() {
        guard CHHapticEngine.capabilitiesForHardware().supportsHaptics else { return }

        do {
            let engine =   try CHHapticEngine()
            engine.resetHandler = { [weak self] in
                do {
                    try self?.hapticEngine?.start()
                } catch {
                    print("Haptic engine reset failed: \(error)")
                }
            }
            engine.stoppedHandler = { reason in
                print("Haptic engine stopped: \(reason.rawValue)")
            }
            try engine.start()
            hapticEngine = engine
        } catch {
            print("Haptic engine creation failed: \(error)")
        }
    }

    // MARK: - Proximity Haptics

    /// Call this on every depth update so haptics track proximity in real time.
    func updateProximityHaptic(_ proximity: ObstacleProximity) {
        guard proximity != currentProximity else { return }
        currentProximity = proximity

        stopHaptic()

        switch proximity {
        case .clear:
            break
        case .far:
            startRepeatingHaptic(intensity: 0.5, sharpness: 0.35, buzzDuration: 0.08, interval: 0.9, withBeep: false)
        case .nearby:
            startRepeatingHaptic(intensity: 0.8, sharpness: 0.6, buzzDuration: 0.15, interval: 0.35, withBeep: false)
        case .critical:
            startRepeatingHaptic(intensity: 1.0, sharpness: 1.0, buzzDuration: 0.25, interval: 0.12, withBeep: true)
        }
    }

    private func startRepeatingHaptic(intensity: Float, sharpness: Float, buzzDuration: TimeInterval, interval: TimeInterval, withBeep: Bool) {
        guard let engine = hapticEngine else { return }

        let intensityParam = CHHapticEventParameter(parameterID: .hapticIntensity, value: intensity)
        let sharpnessParam = CHHapticEventParameter(parameterID: .hapticSharpness, value: sharpness)

        var events: [CHHapticEvent] = []
        let patternDuration: TimeInterval = 5.0
        var t: TimeInterval = 0
        while t < patternDuration {
            events.append(CHHapticEvent(
                eventType: .hapticContinuous,
                parameters: [intensityParam, sharpnessParam],
                relativeTime: t,
                duration: buzzDuration
            ))

            if withBeep {
                let audioIntensity = CHHapticEventParameter(parameterID: .audioVolume, value: 0.6)
                let audioPitch = CHHapticEventParameter(parameterID: .audioPitch, value: 0.8)
                events.append(CHHapticEvent(
                    eventType: .audioContinuous,
                    parameters: [audioIntensity, audioPitch],
                    relativeTime: t,
                    duration: buzzDuration
                ))
            }

            t += interval
        }

        do {
            let pattern = try CHHapticPattern(events: events, parameters: [])
            let player = try engine.makeAdvancedPlayer(with: pattern)
            player.loopEnabled = true
            player.loopEnd = patternDuration
            try player.start(atTime: CHHapticTimeImmediate)
            hapticPlayer = player
        } catch {
            print("Haptic pattern failed: \(error)")
        }
    }

    private func stopHaptic() {
        try? hapticPlayer?.stop(atTime: CHHapticTimeImmediate)
        hapticPlayer = nil
    }

    // MARK: - Speech (AI responses only)

    func speak(_ text: String, interrupt: Bool = false) {
        if synthesizer.isSpeaking {
            if interrupt {
                synthesizer.stopSpeaking(at: .immediate)
            } else {
                return
            }
        }

        let utterance = AVSpeechUtterance(string: text)
        utterance.rate = 0.45
        utterance.pitchMultiplier = 1.0
        utterance.volume = 1.0

        synthesizer.speak(utterance)
    }
}
