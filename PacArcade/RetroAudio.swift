import AVFoundation

enum SFX {
    case start, wakaA, wakaB, eatGhost, energizer, fruit, extraLife, death
}

/// Ретро-синтезатор: прямоугольная и треугольная волны, все звуки генерируются в коде.
final class RetroAudio {
    static let shared = RetroAudio()

    private enum Wave { case square, triangle }

    private struct Tone {
        var f0: Double
        var f1: Double
        var dur: Double
        var wave: Wave = .square
        var vol: Float = 0.2
        var duty: Double = 0.5
    }

    private let engine = AVAudioEngine()
    private let format = AVAudioFormat(standardFormatWithSampleRate: 44100, channels: 1)!
    private var players: [AVAudioPlayerNode] = []
    private let wakaPlayer = AVAudioPlayerNode()
    private var buffers: [SFX: AVAudioPCMBuffer] = [:]
    private var nextPlayer = 0
    private var wakaFlip = false
    private var prepared = false

    var isMuted = false {
        didSet { engine.mainMixerNode.outputVolume = isMuted ? 0 : 1 }
    }

    // MARK: Подготовка

    func prepare() {
        guard !prepared else { return }
        prepared = true

        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.ambient, mode: .default, options: [])
        try? session.setActive(true)

        for _ in 0..<3 { players.append(AVAudioPlayerNode()) }
        for p in players + [wakaPlayer] {
            engine.attach(p)
            engine.connect(p, to: engine.mainMixerNode, format: format)
        }
        buildBuffers()
        engine.mainMixerNode.outputVolume = isMuted ? 0 : 1
        startEngine()

        NotificationCenter.default.addObserver(
            forName: .AVAudioEngineConfigurationChange, object: engine, queue: .main
        ) { [weak self] _ in self?.startEngine() }

        NotificationCenter.default.addObserver(
            forName: AVAudioSession.interruptionNotification, object: nil, queue: .main
        ) { [weak self] note in
            let raw = note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt ?? 0
            if AVAudioSession.InterruptionType(rawValue: raw) == .ended {
                try? AVAudioSession.sharedInstance().setActive(true)
                self?.startEngine()
            }
        }
    }

    private func startEngine() {
        if !engine.isRunning { try? engine.start() }
        for p in players + [wakaPlayer] where !p.isPlaying { p.play() }
    }

    // MARK: Воспроизведение

    func play(_ sfx: SFX) {
        guard !isMuted, let buffer = buffers[sfx] else { return }
        if !engine.isRunning { startEngine() }
        let player: AVAudioPlayerNode
        if sfx == .wakaA || sfx == .wakaB {
            player = wakaPlayer
        } else {
            player = players[nextPlayer % players.count]
            nextPlayer += 1
        }
        player.scheduleBuffer(buffer, at: nil, options: .interrupts, completionHandler: nil)
        if !player.isPlaying { player.play() }
    }

    /// Чередующийся «waka-waka».
    func playWaka() {
        wakaFlip.toggle()
        play(wakaFlip ? .wakaA : .wakaB)
    }

    // MARK: Синтез

    private func buildBuffers() {
        buffers[.wakaA] = render([Tone(f0: 300, f1: 640, dur: 0.075, wave: .triangle, vol: 0.45)])
        buffers[.wakaB] = render([Tone(f0: 640, f1: 300, dur: 0.075, wave: .triangle, vol: 0.45)])

        buffers[.energizer] = render([
            Tone(f0: 220, f1: 880, dur: 0.07, wave: .square, vol: 0.18),
            Tone(f0: 880, f1: 440, dur: 0.07, wave: .square, vol: 0.18)
        ])

        // Восходящий аркадный аккорд при поедании призрака
        let ghostNotes: [Double] = [262, 330, 392, 523, 659, 784, 1047, 1319]
        buffers[.eatGhost] = render(ghostNotes.enumerated().map { i, f in
            Tone(f0: f, f1: f * 1.04, dur: i == ghostNotes.count - 1 ? 0.14 : 0.04, wave: .square, vol: 0.2, duty: 0.25)
        })

        buffers[.fruit] = render([
            note(1046.5, 0.06), note(1318.5, 0.06), note(1568, 0.06), note(2093, 0.14)
        ])

        buffers[.extraLife] = render([
            note(659, 0.07), note(784, 0.07), note(1319, 0.07),
            note(1047, 0.07), note(1175, 0.07), note(1568, 0.16)
        ])

        // Нисходящий звук гибели
        var death: [Tone] = []
        for i in 0..<9 {
            let start = 980 - Double(i) * 85
            death.append(Tone(f0: start, f1: start - 330, dur: 0.13, wave: .square, vol: 0.2, duty: 0.5))
        }
        death.append(Tone(f0: 120, f1: 50, dur: 0.18, wave: .triangle, vol: 0.4))
        buffers[.death] = render(death)

        // Стартовая мелодия
        let b4 = 493.88, b5 = 987.77, fs5 = 739.99, ds5 = 622.25
        let c5 = 523.25, c6 = 1046.5, g5 = 783.99, e5 = 659.25
        let f5 = 698.46, gs5 = 830.61, a5 = 880.0
        let s: Double = 0.09
        let melody: [Tone] = [
            note(b4, s), note(b5, s), note(fs5, s), note(ds5, s), note(b5, s), note(fs5, s), note(ds5, s * 2), rest(s),
            note(c5, s), note(c6, s), note(g5, s), note(e5, s), note(c6, s), note(g5, s), note(e5, s * 2), rest(s),
            note(b4, s), note(b5, s), note(fs5, s), note(ds5, s), note(b5, s), note(fs5, s), note(ds5, s * 2), rest(s / 2),
            note(ds5, s / 2), note(e5, s / 2), note(f5, s), note(f5, s / 2), note(fs5, s / 2), note(g5, s),
            note(g5, s / 2), note(gs5, s / 2), note(a5, s), note(b5, s * 2)
        ]
        buffers[.start] = render(melody)
    }

    private func note(_ f: Double, _ d: Double) -> Tone {
        Tone(f0: f, f1: f, dur: d, wave: .square, vol: 0.17, duty: 0.25)
    }

    private func rest(_ d: Double) -> Tone {
        Tone(f0: 440, f1: 440, dur: d, wave: .square, vol: 0)
    }

    private func render(_ tones: [Tone]) -> AVAudioPCMBuffer {
        let sr = format.sampleRate
        let total = tones.reduce(0) { $0 + Int($1.dur * sr) }
        let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(max(total, 1)))!
        buffer.frameLength = AVAudioFrameCount(total)
        guard let data = buffer.floatChannelData?[0] else { return buffer }

        var offset = 0
        var phase = 0.0
        for tone in tones {
            let n = Int(tone.dur * sr)
            for i in 0..<n {
                if tone.vol == 0 {
                    data[offset + i] = 0
                    continue
                }
                let t = Double(i) / Double(max(n, 1))
                let f = tone.f0 + (tone.f1 - tone.f0) * t
                phase += f / sr
                phase -= floor(phase)

                let s: Double
                switch tone.wave {
                case .square: s = phase < tone.duty ? 1 : -1
                case .triangle: s = 4 * abs(phase - 0.5) - 1
                }
                let attack = min(1, Double(i) / (0.002 * sr))
                let release = min(1, Double(n - i) / (0.006 * sr))
                data[offset + i] = Float(s * attack * release) * tone.vol
            }
            offset += n
        }
        return buffer
    }
}
