import AVFoundation
import Foundation

/// Offline cartoon character voice announcer using native iOS AVSpeechSynthesizer.
/// Each of the 6 DiceTown mascots has a distinct pitch & speaking cadence in both 中文 and English.
@MainActor
public final class VoiceManager {
    public static let shared = VoiceManager()

    private let synthesizer = AVSpeechSynthesizer()

    private init() {}

    public func speak(_ text: String, persona: AIPersona, language: AppLanguage, enabled: Bool) {
        guard enabled else { return }
        let cleaned = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty else { return }

        if synthesizer.isSpeaking {
            synthesizer.stopSpeaking(at: .immediate)
        }

        let utterance = AVSpeechUtterance(string: cleaned)
        utterance.voice = AVSpeechSynthesisVoice(language: language == .zh ? "zh-CN" : "en-US")
        utterance.pitchMultiplier = persona.voicePitch
        utterance.rate = persona.voiceRate
        utterance.volume = 0.82
        synthesizer.speak(utterance)
    }

    public func stop() {
        if synthesizer.isSpeaking {
            synthesizer.stopSpeaking(at: .immediate)
        }
    }
}
