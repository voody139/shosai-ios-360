import Foundation
import AVFoundation

// Voice output through the system voice. The 3.6.0 app ships an ONNX voice
// pack; iOS uses the built-in ru-RU voice instead of an on-device model.

final class VoiceEngine {
    private let synthesizer = AVSpeechSynthesizer()

    var isSpeaking: Bool { synthesizer.isSpeaking }

    func speak(_ text: String, rate: Float = 0.5, language: String = "ru-RU") {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        if synthesizer.isSpeaking { synthesizer.stopSpeaking(at: .immediate) }
        let utterance = AVSpeechUtterance(string: String(trimmed.prefix(4000)))
        utterance.voice = AVSpeechSynthesisVoice(language: language)
        utterance.rate = max(0.1, min(0.9, rate))
        synthesizer.speak(utterance)
    }

    func stop() {
        if synthesizer.isSpeaking {
            synthesizer.stopSpeaking(at: .immediate)
        }
    }
}
