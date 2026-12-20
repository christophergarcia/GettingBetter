import AVFoundation
import AudioToolbox
import Foundation
import UIKit

final class SoundManager {
    static let shared = SoundManager()

    private var engine: AVAudioEngine?
    private var pendingPause: DispatchWorkItem?
    private var celebration: [DispatchWorkItem] = []
    private var observers: [NSObjectProtocol] = []

    // Only commands cross threads. The render callback owns its oscillators and decay.
    private let lock = NSLock()
    private var targetFreq: Double = 261.63
    private var targetGain: Double = 0.0
    private var nextChime: (frequency: Double, volume: Double)?

    private final class Voice {
        var targetFreq = 261.63
        var currentFreq = 261.63
        var targetGain = 0.0
        var currentGain = 0.0
        var phase1 = 0.0
        var phase2 = 0.0
        var pingFreq = 523.25
        var pingAmp = 0.0
        var pingPhase = 0.0
    }

    private let impactSoft = UIImpactFeedbackGenerator(style: .soft)
    private let impactLight = UIImpactFeedbackGenerator(style: .light)
    private let notifyGenerator = UINotificationFeedbackGenerator()

    private init() {
        impactSoft.prepare()
        impactLight.prepare()
        notifyGenerator.prepare()
        let center = NotificationCenter.default
        observers.append(
            center.addObserver(
                forName: AVAudioSession.interruptionNotification, object: nil, queue: .main
            ) { [weak self] note in
                guard let self else { return }
                let raw = note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt
                if raw == AVAudioSession.InterruptionType.began.rawValue || self.engine?.isRunning == false {
                    self.resetEngine()
                }
            })
        observers.append(
            center.addObserver(
                forName: .AVAudioEngineConfigurationChange, object: nil, queue: .main
            ) { [weak self] _ in
                self?.resetEngine()
            })
    }

    private func resetEngine() {
        pendingPause?.cancel()
        pendingPause = nil
        engine?.stop()
        engine = nil
    }

    private func startSessionAudio() -> Bool {
        guard UIApplication.shared.applicationState == .active else { return false }
        if engine?.isRunning == true { return true }
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.ambient, mode: .default, options: [.mixWithOthers])
            try session.setActive(true)
        } catch {
            return false
        }

        // A changing or unavailable output route may report zero channels or sample rate.
        // In that case leave the graph untouched and retry on the next requested sound.
        let newEngine = engine ?? AVAudioEngine()
        let outputFormat = newEngine.outputNode.outputFormat(forBus: 0)
        let rate = outputFormat.sampleRate
        guard outputFormat.channelCount > 0, rate.isFinite, rate >= 1000,
            let format = AVAudioFormat(standardFormatWithSampleRate: rate, channels: 1)
        else { return false }
        if engine == nil {
            let node = source(format: format)
            newEngine.attach(node)
            newEngine.connect(node, to: newEngine.mainMixerNode, format: format)
            newEngine.mainMixerNode.outputVolume = 0.55
        }
        do {
            try newEngine.start()
            engine = newEngine
            return true
        } catch {
            engine = nil
            return false
        }
    }

    private func source(format: AVAudioFormat) -> AVAudioSourceNode {
        let rate = format.sampleRate
        let voice = Voice()
        return AVAudioSourceNode(format: format) { [weak self] _, _, frameCount, audioBufferList -> OSStatus in
            let frames = Int(frameCount)
            guard frames > 0 else { return noErr }
            let buffer = audioBufferList.pointee.mBuffers
            guard audioBufferList.pointee.mNumberBuffers == 1, buffer.mNumberChannels == 1,
                Int(buffer.mDataByteSize) >= frames * MemoryLayout<Float>.stride,
                let data = buffer.mData?.assumingMemoryBound(to: Float.self)
            else { return kAudio_ParamError }

            // If a control is being changed, keep playing the previous parameters
            // for this buffer rather than blocking the audio thread.
            if let self, self.lock.try() {
                voice.targetFreq = self.targetFreq
                voice.targetGain = self.targetGain
                if let ping = self.nextChime {
                    voice.pingFreq = ping.frequency
                    voice.pingAmp = ping.volume
                    voice.pingPhase = 0
                    self.nextChime = nil
                }
                self.lock.unlock()
            }

            let tFreq = voice.targetFreq
            let tGain = voice.targetGain
            var cFreq = voice.currentFreq
            var cGain = voice.currentGain
            var p1 = voice.phase1
            var p2 = voice.phase2
            let pingF = voice.pingFreq
            var pAmp = voice.pingAmp
            var pPh = voice.pingPhase
            let twoPi = 2.0 * Double.pi
            let freqSmooth = min(1.0, 1.0 / (rate * 0.14))
            let gainSmooth = min(1.0, 1.0 / (rate * 0.18))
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

                data[i] = Float(max(-0.85, min(0.85, pad + ping)))
            }

            voice.currentFreq = cFreq
            voice.currentGain = cGain
            voice.phase1 = p1
            voice.phase2 = p2
            voice.pingAmp = pAmp
            voice.pingPhase = pPh
            return noErr
        }
    }

    // Let short tones and the pad fade finish, then stop rendering silent audio.
    private func isPadSilent() -> Bool {
        lock.lock()
        defer { lock.unlock() }
        return targetGain == 0
    }

    private func pauseWhenQuiet() {
        pendingPause?.cancel()
        guard engine?.isRunning == true, isPadSilent() else { return }
        let work = DispatchWorkItem { [weak self] in
            guard let self, self.isPadSilent() else { return }
            self.engine?.pause()
        }
        pendingPause = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.0, execute: work)
    }

    func updatePad(for phase: BreathPhaseKind, enabled: Bool) {
        guard enabled else {
            silencePad()
            return
        }
        guard startSessionAudio() else { return }
        pendingPause?.cancel()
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
        celebration.forEach { $0.cancel() }
        celebration.removeAll()
        lock.lock()
        targetGain = 0.0
        lock.unlock()
        pauseWhenQuiet()
    }

    private func playChime(note: Double, volume: Double = 0.16, enabled: Bool) {
        guard enabled, startSessionAudio() else { return }
        lock.lock()
        nextChime = (note, volume)
        lock.unlock()
        pauseWhenQuiet()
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
        let freq = scale[max(0, step) % scale.count]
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
            let work = DispatchWorkItem { [weak self] in
                self?.playChime(note: freq, volume: 0.14, enabled: true)
            }
            celebration.append(work)
            DispatchQueue.main.asyncAfter(deadline: .now() + Double(idx) * 0.11, execute: work)
        }
    }
}
