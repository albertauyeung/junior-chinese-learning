import AVFoundation
import UIKit

/// 廣東話讀音、8-bit 音效同震動回饋
@MainActor
final class Sound: ObservableObject {
    static let shared = Sound()

    private let synth = AVSpeechSynthesizer()
    private let engine = AVAudioEngine()
    private let player = AVAudioPlayerNode()
    private let format = AVAudioFormat(standardFormatWithSampleRate: 44_100, channels: 1)
    private var voice: AVSpeechSynthesisVoice?
    private var pending: DispatchWorkItem?

    private init() {
        // 靜音掣開咗都照出聲：小朋友要聽到讀音
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .default, options: [.duckOthers])
        try? AVAudioSession.sharedInstance().setActive(true)
        pickVoice()
        if let format {
            engine.attach(player)
            engine.connect(player, to: engine.mainMixerNode, format: format)
            engine.mainMixerNode.outputVolume = 0.5
        }
    }

    // MARK: 讀音

    /// 揀最好嘅廣東話聲（增強版／高級版優先）
    func pickVoice() {
        let hk = AVSpeechSynthesisVoice.speechVoices().filter { $0.language == "zh-HK" }
        voice = hk.max { $0.quality.rawValue < $1.quality.rawValue } ?? AVSpeechSynthesisVoice(language: "zh-HK")
    }

    var voiceDescription: String? {
        guard let voice, voice.language == "zh-HK" else { return nil }
        let q: String
        switch voice.quality {
        case .premium: q = "高級"
        case .enhanced: q = "增強"
        default: q = "標準"
        }
        return "\(voice.name)（\(q)）"
    }

    func speak(_ text: String, after delay: TimeInterval = 0) {
        pending?.cancel()
        let work = DispatchWorkItem { [weak self] in
            guard let self else { return }
            self.synth.stopSpeaking(at: .immediate)
            let u = AVSpeechUtterance(string: text)
            u.voice = self.voice ?? AVSpeechSynthesisVoice(language: "zh-HK")
            u.rate = AVSpeechUtteranceDefaultSpeechRate * 0.82
            self.synth.speak(u)
        }
        pending = work
        if delay <= 0 { work.perform() } else { DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: work) }
    }

    func stopSpeaking() {
        pending?.cancel()
        synth.stopSpeaking(at: .immediate)
    }

    // MARK: 音效（方波，似紅白機）

    func chime(_ good: Bool) {
        tones(good ? [660, 880, 1320] : [300, 240])
        if good { UINotificationFeedbackGenerator().notificationOccurred(.success) }
        else { UINotificationFeedbackGenerator().notificationOccurred(.error) }
    }

    func levelUp() {
        tones([523, 659, 784, 1047, 784, 1047, 1319], gap: 0.09)
        UINotificationFeedbackGenerator().notificationOccurred(.success)
    }

    func tap() {
        tones([520], length: 0.07, volume: 0.12)
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }

    func pop() {
        tones([880], length: 0.09, volume: 0.15)
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
    }

    private func tones(_ notes: [Double], gap: Double = 0.12, length: Double = 0.3, volume: Float = 0.22) {
        guard let format, !notes.isEmpty else { return }
        let sr = format.sampleRate
        let frames = Int((Double(notes.count - 1) * gap + length + 0.02) * sr)
        guard frames > 0, let buf = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(frames)),
              let channel = buf.floatChannelData?[0] else { return }
        buf.frameLength = AVAudioFrameCount(frames)
        for i in 0..<frames { channel[i] = 0 }
        for (n, f) in notes.enumerated() {
            let start = Int(Double(n) * gap * sr), count = Int(length * sr)
            for i in 0..<count where start + i < frames {
                let t = Double(i) / sr
                // 快起慢收嘅音量包絡，方波
                let env = Float(min(1, t / 0.01) * exp(-t * 9))
                let square: Float = sin(2 * .pi * f * t) >= 0 ? 1 : -1
                channel[start + i] += square * env * volume
            }
        }
        do {
            if !engine.isRunning { try engine.start() }
            player.scheduleBuffer(buf, at: nil, options: [], completionHandler: nil)
            if !player.isPlaying { player.play() }
        } catch {
            // 出唔到聲唔影響學習
        }
    }
}
