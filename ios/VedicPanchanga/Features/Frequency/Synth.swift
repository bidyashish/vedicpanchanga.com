import AVFoundation
import Observation

/// The audio render state. Read on the audio thread, written from the main
/// thread; the fields are plain scalars, so a torn read costs at most one
/// buffer of the old value.
nonisolated final class SynthCore: @unchecked Sendable {
    enum Source: Int { case silent, tone, white, pink, brown }
    var source = Source.silent
    var frequency = 432.0
    /// 0 sine, 1 square, 2 sawtooth, 3 triangle.
    var waveform = 0
    var volume: Float = 0.5

    private var phase = 0.0
    private var gain: Float = 0
    private var pink = [Float](repeating: 0, count: 7)
    private var brown: Float = 0

    func render(frames: Int, sampleRate: Double, buffers: UnsafeMutableAudioBufferListPointer) {
        let step = frequency / sampleRate
        let target: Float = source == .silent ? 0 : volume
        for frame in 0..<frames {
            // Short ramp so starting, stopping and volume changes do not click.
            gain += (target - gain) * 0.002
            var sample: Float = 0
            switch source {
            case .silent: break
            case .tone:
                switch waveform {
                case 1: sample = phase < 0.5 ? 0.6 : -0.6
                case 2: sample = Float(2 * phase - 1) * 0.6
                case 3: sample = Float(phase < 0.5 ? 4 * phase - 1 : 3 - 4 * phase)
                default: sample = Float(sin(2 * .pi * phase))
                }
                phase += step
                if phase >= 1 { phase -= 1 }
            case .white:
                sample = Float.random(in: -1...1) * 0.5
            case .pink:
                // Paul Kellet's filter.
                let w = Float.random(in: -1...1)
                pink[0] = 0.99886 * pink[0] + w * 0.0555179
                pink[1] = 0.99332 * pink[1] + w * 0.0750759
                pink[2] = 0.96900 * pink[2] + w * 0.1538520
                pink[3] = 0.86650 * pink[3] + w * 0.3104856
                pink[4] = 0.55000 * pink[4] + w * 0.5329522
                pink[5] = -0.7616 * pink[5] - w * 0.0168980
                sample = (pink[0] + pink[1] + pink[2] + pink[3] + pink[4] + pink[5] + pink[6] + w * 0.5362) * 0.11
                pink[6] = w * 0.115926
            case .brown:
                brown = (brown + 0.02 * Float.random(in: -1...1)) / 1.02
                sample = brown * 3.5
            }
            let out = sample * gain
            for buffer in buffers {
                buffer.mBuffers_assign(frame, out)
            }
        }
    }
}

private extension AudioBuffer {
    nonisolated func mBuffers_assign(_ frame: Int, _ value: Float) {
        mData?.assumingMemoryBound(to: Float.self)[frame] = value
    }
}

/// Tone and noise generator behind the Frequency screen.
@Observable
final class Synth {
    enum Noise: String, CaseIterable { case white, pink, brown }
    static let waveKeys = ["freq_sine", "freq_square", "freq_sawtooth", "freq_triangle"]

    private let core = SynthCore()
    private let engine = AVAudioEngine()
    private var attached = false

    var frequency = 432.0 { didSet { core.frequency = min(20000, max(1, frequency)) } }
    var waveform = 0 { didSet { core.waveform = waveform } }
    var volume = 0.5 { didSet { core.volume = Float(volume) } }
    private(set) var tonePlaying = false
    private(set) var noise: Noise?

    private func ensureRunning() {
        if !attached {
            let core = core
            let format = AVAudioFormat(standardFormatWithSampleRate: 44100, channels: 2)!
            // Runs on the audio thread: `@Sendable` keeps it off the main actor.
            let node = AVAudioSourceNode(format: format) { @Sendable _, _, frameCount, audioBufferList in
                core.render(frames: Int(frameCount), sampleRate: 44100,
                            buffers: UnsafeMutableAudioBufferListPointer(audioBufferList))
                return noErr
            }
            engine.attach(node)
            engine.connect(node, to: engine.mainMixerNode, format: format)
            attached = true
        }
        guard !engine.isRunning else { return }
        // .playback so a tone is audible with the ring switch on silent.
        try? AVAudioSession.sharedInstance().setCategory(.playback)
        try? AVAudioSession.sharedInstance().setActive(true)
        try? engine.start()
    }

    func toggleTone() {
        if tonePlaying { stop() } else { playTone() }
    }

    func playTone() {
        ensureRunning()
        core.source = .tone
        tonePlaying = true
        noise = nil
    }

    func toggle(_ kind: Noise) {
        if noise == kind { stop(); return }
        ensureRunning()
        core.source = kind == .white ? .white : kind == .pink ? .pink : .brown
        noise = kind
        tonePlaying = false
    }

    func stop() {
        core.source = .silent
        tonePlaying = false
        noise = nil
    }

    /// Stops the engine once the fade-out has played.
    func shutdown() {
        stop()
        let engine = engine
        Task {
            try? await Task.sleep(for: .milliseconds(120))
            if !tonePlaying, noise == nil {
                engine.stop()
                try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
            }
        }
    }
}
