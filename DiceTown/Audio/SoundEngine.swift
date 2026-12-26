import AVFoundation
import Foundation

/// Procedural cartoon tabletop audio synthesizer using AVAudioEngine (zero external audio files needed).
@MainActor
public final class SoundEngine {
    public static let shared = SoundEngine()

    private var engine: AVAudioEngine?
    private var player: AVAudioPlayerNode?
    private let sampleRate: Double = 44_100
    private var format: AVAudioFormat?
    private var buffers: [DiceTownSoundEffect: AVAudioPCMBuffer] = [:]
    private var isPrepared = false

    private init() {}

    private func prepareIfNeeded() {
        guard !isPrepared else { return }
        isPrepared = true

        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.ambient, mode: .default, options: [.mixWithOthers])
            try session.setActive(true)
        } catch {
            // Optional in simulators
        }

        let audioEngine = AVAudioEngine()
        let playerNode = AVAudioPlayerNode()
        guard let fmt = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 1) else { return }

        audioEngine.attach(playerNode)
        audioEngine.connect(playerNode, to: audioEngine.mainMixerNode, format: fmt)
        audioEngine.mainMixerNode.outputVolume = 0.72

        self.engine = audioEngine
        self.player = playerNode
        self.format = fmt

        buffers[.popTap] = synthPop(startFreq: 380, endFreq: 640, duration: 0.065)
        buffers[.diceClatter] = synthDiceClatter()
        buffers[.pawnHop] = synthPop(startFreq: 320, endFreq: 520, duration: 0.055)
        buffers[.coinChime] = synthArpeggio(freqs: [987.77, 1318.51], stepDuration: 0.075, decay: 18)
        buffers[.buyStamp] = synthArpeggio(freqs: [523.25, 659.25, 783.99], stepDuration: 0.065, decay: 16)
        buffers[.houseBuild] = synthArpeggio(freqs: [440, 554.37, 659.25], stepDuration: 0.055, decay: 20)
        buffers[.hotelFanfare] = synthArpeggio(freqs: [523.25, 659.25, 783.99, 1046.5], stepDuration: 0.085, decay: 12)
        buffers[.cardWhoosh] = synthCardWhoosh()
        buffers[.shieldDing] = synthArpeggio(freqs: [880, 1174.66, 1760], stepDuration: 0.07, decay: 14)
        buffers[.jailBoing] = synthPop(startFreq: 420, endFreq: 160, duration: 0.24)
        buffers[.gavelTap] = synthPop(startFreq: 260, endFreq: 140, duration: 0.09)
        buffers[.victoryFanfare] = synthArpeggio(freqs: [523.25, 659.25, 783.99, 1046.5, 1318.51], stepDuration: 0.11, decay: 8)
        buffers[.softError] = synthPop(startFreq: 210, endFreq: 145, duration: 0.14)

        try? audioEngine.start()
    }

    public func play(_ effect: DiceTownSoundEffect, enabled: Bool) {
        guard enabled else { return }
        prepareIfNeeded()
        guard let audioEngine = engine, let playerNode = player, let buffer = buffers[effect] else { return }
        if !audioEngine.isRunning {
            try? audioEngine.start()
        }
        playerNode.scheduleBuffer(buffer, at: nil, options: [], completionHandler: nil)
        if !playerNode.isPlaying {
            playerNode.play()
        }
    }

    private func makeBuffer(duration: Double) -> AVAudioPCMBuffer? {
        guard let fmt = format else { return nil }
        let frames = AVAudioFrameCount(sampleRate * duration)
        guard let buf = AVAudioPCMBuffer(pcmFormat: fmt, frameCapacity: frames) else { return nil }
        buf.frameLength = frames
        return buf
    }

    private func synthPop(startFreq: Double, endFreq: Double, duration: Double) -> AVAudioPCMBuffer? {
        guard let buf = makeBuffer(duration: duration), let ch = buf.floatChannelData?[0] else { return nil }
        let count = Int(buf.frameLength)
        var phase = 0.0
        for i in 0..<count {
            let t = Double(i) / sampleRate
            let frac = t / duration
            let freq = startFreq + (endFreq - startFreq) * frac
            phase += 2.0 * .pi * freq / sampleRate
            let env = sin(frac * .pi) * exp(-frac * 3.2)
            ch[i] = Float(sin(phase) * env * 0.42)
        }
        return buf
    }

    private func synthArpeggio(freqs: [Double], stepDuration: Double, decay: Double) -> AVAudioPCMBuffer? {
        let total = stepDuration * Double(freqs.count) + 0.16
        guard let buf = makeBuffer(duration: total), let ch = buf.floatChannelData?[0] else { return nil }
        let count = Int(buf.frameLength)
        for i in 0..<count { ch[i] = 0 }
        for (idx, freq) in freqs.enumerated() {
            let startSample = Int(Double(idx) * stepDuration * sampleRate)
            for i in startSample..<count {
                let t = Double(i - startSample) / sampleRate
                let env = exp(-t * decay)
                let wave = sin(2.0 * .pi * freq * t) * 0.65 + sin(4.0 * .pi * freq * t) * 0.22
                ch[i] += Float(wave * env * 0.28)
            }
        }
        return buf
    }

    private func synthDiceClatter() -> AVAudioPCMBuffer? {
        let duration = 0.34
        guard let buf = makeBuffer(duration: duration), let ch = buf.floatChannelData?[0] else { return nil }
        let count = Int(buf.frameLength)
        let hits = [0.0, 0.055, 0.115, 0.185, 0.255]
        var seed: UInt64 = 987654321
        for i in 0..<count {
            let t = Double(i) / sampleRate
            var acc = 0.0
            for (k, h) in hits.enumerated() where t >= h {
                let dt = t - h
                let f = 520.0 + Double(k) * 75.0
                seed = seed &* 6364136223846793005 &+ 1
                let noise = Double(Int64(bitPattern: seed) >> 33) / Double(Int32.max)
                acc += (sin(2.0 * .pi * f * dt) * 0.45 + noise * 0.35) * exp(-dt * 95.0)
            }
            ch[i] = Float(max(-0.85, min(0.85, acc * 0.42)))
        }
        return buf
    }

    private func synthCardWhoosh() -> AVAudioPCMBuffer? {
        let duration = 0.16
        guard let buf = makeBuffer(duration: duration), let ch = buf.floatChannelData?[0] else { return nil }
        let count = Int(buf.frameLength)
        var seed: UInt64 = 424242
        for i in 0..<count {
            let frac = Double(i) / Double(count)
            seed = seed &* 6364136223846793005 &+ 1
            let noise = Double(Int64(bitPattern: seed) >> 33) / Double(Int32.max)
            let env = sin(frac * .pi)
            ch[i] = Float(noise * env * 0.22)
        }
        return buf
    }
}
