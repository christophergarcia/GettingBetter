import AVFoundation
import Foundation
import UIKit

final class SoundManager {
    static let shared = SoundManager()

    private var engine: AVAudioEngine?
    private var sourceNode: AVAudioSourceNode?
    private var isEngineRunning = false

    // Thread-safe synth parameters read from the audio render thread
    private let lock = NSLock()
    private var targetFreq: Double = 261.63
    private var currentFreq: Double = 261.63
    private var targetGain: Double = 0.0
    private var currentGain: Double = 0.0
    private var phase1: Double = 0.0
    private var phase2: Double = 0.0
    private var pingFreq: Double = 523.25
    private var pingAmp: Double = 0.0
    private var pingPhase: Double = 0.0
    private var sampleRate: Double = 44100.0

    private let impactSoft = UIImpactFeedbackGenerator(style: .soft)
    private let impactLight = UIImpactFeedbackGenerator(style: .light)
    private let notifyGenerator = UINotificationFeedbackGenerator()

    private init() {
        impactSoft.prepare()
        impactLight.prepare()
        notifyGenerator.prepare()
    }

    private func setupEngineIfNeeded() {
        guard engine == nil else { return }
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.ambient, mode: .default, options: [.mixWithOthers])
            try session.setActive(true)
        } catch {
            // Audio session might be unavailable in restricted environments; stay silent gracefully.
            return
        }

        let newEngine = AVAudioEngine()
        let outputFormat = newEngine.outputNode.inputFormat(forBus: 0)
        let sr = outputFormat.sampleRate > 0 ? outputFormat.sampleRate : 44100.0
        sampleRate = sr

        let format =
            AVAudioFormat(standardFormatWithSampleRate: sr, channels: 1)
            ?? outputFormat

        let node = AVAudioSourceNode { [weak self] _, _, frameCount, audioBufferList -> OSStatus in
            guard let self else { return noErr }
            let ablPointer = UnsafeMutableAudioBufferListPointer(audioBufferList)
            let frames = Int(frameCount)

            self.lock.lock()
            let tFreq = self.targetFreq
            let tGain = self.targetGain
            var cFreq = self.currentFreq
            var cGain = self.currentGain
            var p1 = self.phase1
            var p2 = self.phase2
            let pingF = self.pingFreq
            var pAmp = self.pingAmp
            var pPh = self.pingPhase
            let rate = self.sampleRate
            self.lock.unlock()

            let twoPi = 2.0 * Double.pi
            let freqSmooth = 1.0 / (rate * 0.14)
            let gainSmooth = 1.0 / (rate * 0.18)
            let pingDecay = exp(-3.4 / rate)

            for i in 0..<frames {
                cFreq += (tFreq - cFreq) * freqSmooth
                cGain += (tGain - cGain) * gainSmooth

                p1 += twoPi * cFreq / rate
                p2 += twoPi * (cFreq * 1.498) / rate  // gentle fifth harmony
                if p1 > twoPi { p1 -= twoPi }
                if p2 > twoPi { p2 -= twoPi }

                let pad = (sin(p1) * 0.65 + sin(p2) * 0.25 + sin(p1 * 2.0) * 0.10) * cGain

                var ping = 0.0
                if pAmp > 0.0005 {
                    pPh += twoPi * pingF / rate
                    if pPh > twoPi { pPh -= twoPi }
                    ping = (sin(pPh) * 0.78 + sin(pPh * 2.0) * 0.22) * pAmp
                    pAmp *= pingDecay
                } else {
                    pAmp = 0.0
                }

                let sample = Float(max(-0.85, min(0.85, pad + ping)))
                for buffer in ablPointer {
                    if let data = buffer.mData?.assumingMemoryBound(to: Float.self) {
                        data[i] = sample
                    }
                }
            }

            self.lock.lock()
            self.currentFreq = cFreq
            self.currentGain = cGain
            self.phase1 = p1
            self.phase2 = p2
            self.pingAmp = pAmp
            self.pingPhase = pPh
            self.lock.unlock()

            return noErr
        }

        newEngine.attach(node)
        newEngine.connect(node, to: newEngine.mainMixerNode, format: format)
        newEngine.mainMixerNode.outputVolume = 0.55

        self.engine = newEngine
        self.sourceNode = node
    }

    func startSessionAudio(enabled: Bool) {
        guard enabled else {
            silencePad()
            return
        }
        setupEngineIfNeeded()
        guard let engine else { return }
        if !isEngineRunning {
            do {
                try engine.start()
                isEngineRunning = true
            } catch {
                isEngineRunning = false
            }
        }
    }

    func updatePad(for phase: BreathPhaseKind, enabled: Bool) {
        guard enabled else {
            silencePad()
            return
        }
        startSessionAudio(enabled: true)
        lock.lock()
        switch phase {
        case .inhale:
            targetFreq = 261.63  // C4
            targetGain = 0.11
        case .topUpInhale:
            targetFreq = 329.63  // E4
            targetGain = 0.13
        case .holdFull:
            targetFreq = 293.66  // D4
            targetGain = 0.075
        case .exhale:
            targetFreq = 196.00  // G3
            targetGain = 0.09
        case .holdEmpty:
            targetFreq = 174.61  // F3
            targetGain = 0.045
        }
        lock.unlock()
    }

    func silencePad() {
        lock.lock()
        targetGain = 0.0
        lock.unlock()
    }

    func playChime(note: Double = 523.25, volume: Double = 0.16, enabled: Bool) {
        guard enabled else { return }
        startSessionAudio(enabled: true)
        lock.lock()
        pingFreq = note
        pingAmp = volume
        pingPhase = 0.0
        lock.unlock()
    }

    func playPhaseCue(_ phase: BreathPhaseKind, soundEnabled: Bool, hapticsEnabled: Bool) {
        let note: Double
        switch phase {
        case .inhale: note = 523.25  // C5
        case .topUpInhale: note = 659.25  // E5
        case .holdFull: note = 587.33  // D5
        case .exhale: note = 392.00  // G4
        case .holdEmpty: note = 349.23  // F4
        }
        playChime(note: note, volume: 0.12, enabled: soundEnabled)
        updatePad(for: phase, enabled: soundEnabled)

        if hapticsEnabled {
            switch phase {
            case .inhale, .topUpInhale:
                impactLight.impactOccurred(intensity: 0.7)
            case .exhale:
                impactSoft.impactOccurred(intensity: 0.65)
            case .holdFull, .holdEmpty:
                impactSoft.impactOccurred(intensity: 0.45)
            }
        }
    }

    func playPop(step: Int = 0, soundEnabled: Bool, hapticsEnabled: Bool) {
        let scale: [Double] = [392.0, 440.0, 493.88, 523.25, 587.33, 659.25, 783.99]
        let freq = scale[step % scale.count]
        playChime(note: freq, volume: 0.16, enabled: soundEnabled)
        if hapticsEnabled {
            impactLight.impactOccurred(intensity: 0.85)
        }
    }

    func playCelebration(soundEnabled: Bool, hapticsEnabled: Bool) {
        silencePad()
        if hapticsEnabled {
            notifyGenerator.notificationOccurred(.success)
        }
        guard soundEnabled else { return }
        let notes: [Double] = [523.25, 659.25, 783.99, 1046.50]
        for (idx, freq) in notes.enumerated() {
            DispatchQueue.main.asyncAfter(deadline: .now() + Double(idx) * 0.11) { [weak self] in
                self?.playChime(note: freq, volume: 0.14, enabled: true)
            }
        }
    }
}
