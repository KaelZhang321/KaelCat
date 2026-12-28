import AVFoundation
import Foundation

/// Queue-based bilingual speech synthesizer built on AVSpeechSynthesizer.
/// Supports sequential utterances in different voices (e.g. English word -> Chinese translation)
/// without overlap or cut-off.
final class SpeechManager: NSObject, AVSpeechSynthesizerDelegate {
    struct Item {
        let text: String
        let lang: String // "zh-CN" or "en-US"
        let pauseAfter: TimeInterval
    }

    private let synth = AVSpeechSynthesizer()
    private var queue: [Item] = []
    private var speaking = false
    private var draining = false
    /// Words-per-minute multiplier relative to platform default rate (0.50).
    var rateScale: Float = 1.0

    override init() {
        super.init()
        synth.delegate = self
    }

    /// Detects predominant language: any CJK ideograph => zh-CN, otherwise en-US.
    static func languageForText(_ text: String) -> String {
        for scalar in text.unicodeScalars {
            let v = scalar.value
            if (0x4E00...0x9FFF).contains(v) || (0x3400...0x4DBF).contains(v) {
                return "zh-CN"
            }
        }
        return "en-US"
    }

    func speak(text: String, lang: String? = nil, interrupt: Bool = true) {
        let clean = text.replacingOccurrences(of: "\n", with: "，")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else { return }
        speakSequence([Item(text: clean, lang: lang ?? Self.languageForText(clean), pauseAfter: 0)], interrupt: interrupt)
    }

    func speakPair(en: String, zh: String) {
        speakSequence([
            Item(text: en, lang: "en-US", pauseAfter: 0.35),
            Item(text: zh, lang: "zh-CN", pauseAfter: 0)
        ], interrupt: true)
    }

    func speakSequence(_ items: [Item], interrupt: Bool = true) {
        guard !items.isEmpty else { return }
        let work = { [weak self] in
            guard let self else { return }
            if interrupt {
                self.queue = items
                if self.synth.isSpeaking { self.synth.stopSpeaking(at: .immediate) }
                self.speaking = false
                self.pump()
            } else {
                guard self.queue.count + items.count <= 8 else { return }
                self.queue.append(contentsOf: items)
                self.pump()
            }
        }
        if Thread.isMainThread { work() } else { DispatchQueue.main.async(execute: work) }
    }

    func stopAll() {
        let work = { [weak self] in
            guard let self else { return }
            self.queue.removeAll()
            if self.synth.isSpeaking { self.synth.stopSpeaking(at: .immediate) }
            self.speaking = false
        }
        if Thread.isMainThread { work() } else { DispatchQueue.main.async(execute: work) }
    }

    private func pump() {
        guard !speaking, !queue.isEmpty, !synth.isSpeaking else { return }
        let next = queue.removeFirst()
        let u = AVSpeechUtterance(string: next.text)
        u.voice = AVSpeechSynthesisVoice(language: next.lang) ?? AVSpeechSynthesisVoice(language: "en-US")
        u.rate = AVSpeechUtteranceDefaultSpeechRate * rateScale
        u.volume = 0.95
        u.postUtteranceDelay = next.pauseAfter
        u.preUtteranceDelay = 0.05
        speaking = true
        synth.speak(u)
    }

    private func advanceOnMain() {
        speaking = false
        if !draining {
            draining = true
            // Tiny defer so AVSpeechSynthesizer finishes internal state cleanup before next utterance.
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { [weak self] in
                guard let self else { return }
                self.draining = false
                self.pump()
            }
        }
    }

    func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        if Thread.isMainThread { advanceOnMain() } else { DispatchQueue.main.async { [weak self] in self?.advanceOnMain() } }
    }

    func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        if Thread.isMainThread { advanceOnMain() } else { DispatchQueue.main.async { [weak self] in self?.advanceOnMain() } }
    }
}
