import AVFoundation
import AudioToolbox
import Foundation
import UIKit

final class SoundManager {
    static let shared = SoundManager()

    private let audioQueue = DispatchQueue(label: "com.cmgarcia.gettingbetter.audio", qos: .userInitiated)
    // engine and pendingPause are owned exclusively by audioQueue.
    private var engine: AVAudioEngine?
    private var pendingPause: DispatchWorkItem?
    private var celebration: [DispatchWorkItem] = []
    private var observers: [NSObjectProtocol] = []

    // Only commands cross threads. The render callback owns its oscillators, filters, and PRNG.
    private let lock = NSLock()
    private var targetFreq: Double = 261.63
    private var targetGain: Double = 0.0
    private var targetAmbience: GardenAmbience?
    private var nextChime: (frequency: Double, volume: Double)?

    private struct Random {
        var state: UInt64 = 0x9E37_79B9_7F4A_7C15

        mutating func nextUnit() -> Double {
            state &+= 0x9E37_79B9_7F4A_7C15
            var z = state
            z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
            z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
            z = z ^ (z >> 31)
            return Double(z >> 11) / Double(1 << 53)
        }

        mutating func range(_ lo: Double, _ hi: Double) -> Double {
            lo + (hi - lo) * nextUnit()
        }

        mutating func bipolar() -> Double {
            nextUnit() * 2.0 - 1.0
        }
    }

    private struct PinkNoise {
        private var b0 = 0.0, b1 = 0.0, b2 = 0.0, b3 = 0.0, b4 = 0.0, b5 = 0.0, b6 = 0.0

        mutating func next(_ white: Double) -> Double {
            b0 = 0.99886 * b0 + white * 0.0555179
            b1 = 0.99332 * b1 + white * 0.0750759
            b2 = 0.96900 * b2 + white * 0.1538520
            b3 = 0.86650 * b3 + white * 0.3104856
            b4 = 0.55000 * b4 + white * 0.5329522
            b5 = -0.7616 * b5 - white * 0.0168980
            let pink = (b0 + b1 + b2 + b3 + b4 + b5 + b6 + white * 0.5362) * 0.11
            b6 = white * 0.115926
            return pink
        }
    }

    private final class DropVoice {
        var timer = 0.0
        var active = false
        var isPlink = true
        var age = 0.0
        var duration = 0.03
        var fStart = 900.0
        var fEnd = 1300.0
        var phase = 0.0
        var amp = 0.0
        var lp = 0.0
        var hp = 0.0

        func reset(delay: Double) {
            active = false
            timer = delay
            lp = 0
            hp = 0
            phase = 0
        }

        func sample(rate: Double, night: Bool, pink: Double, rng: inout Random) -> Double {
            if !active {
                timer -= 1.0 / rate
                if timer <= 0 {
                    active = true
                    age = 0
                    isPlink = rng.nextUnit() < 0.58
                    if isPlink {
                        // Gentle water droplet bubble pitch rise (leaf/puddle plink).
                        let base = rng.range(night ? 560.0 : 680.0, night ? 1320.0 : 1720.0)
                        fStart = base
                        fEnd = base * rng.range(1.28, 1.56)
                        duration = rng.range(0.018, 0.042)
                        amp = rng.range(night ? 0.085 : 0.11, night ? 0.16 : 0.21)
                        phase = 0
                    } else {
                        duration = rng.range(0.010, 0.024)
                        amp = rng.range(night ? 0.36 : 0.48, night ? 0.65 : 0.84)
                    }
                }
                return 0.0
            }

            let u = age / duration
            age += 1.0 / rate
            if u >= 1.0 {
                active = false
                timer = rng.range(night ? 0.20 : 0.12, night ? 0.72 : 0.48)
                return 0.0
            }

            if isPlink {
                let freq = fStart + (fEnd - fStart) * (u * (2.0 - u))
                phase += 2.0 * Double.pi * freq / rate
                if phase > 2.0 * Double.pi { phase -= 2.0 * Double.pi }
                let attack = min(1.0, u / 0.12)
                let env = attack * pow(1.0 - u, 2.2)
                return sin(phase) * env * amp
            } else {
                let lpAlpha = min(1.0, 2.0 * Double.pi * (night ? 1800.0 : 2800.0) / rate)
                let hpAlpha = min(1.0, 2.0 * Double.pi * 650.0 / rate)
                lp += (pink - lp) * lpAlpha
                hp += (lp - hp) * hpAlpha
                let env = sin(Double.pi * u)
                return (lp - hp) * env * env * amp
            }
        }
    }

    private final class BirdVoice {
        let distant: Bool
        var timer = 0.8
        var notesLeft = 0
        var active = false
        var age = 0.0
        var duration = 0.12
        var fStart = 2600.0
        var fEnd = 3200.0
        var vibratoRate = 0.0
        var vibratoDepth = 0.0
        var phase = 0.0
        var amp = 0.0

        init(distant: Bool) {
            self.distant = distant
            self.timer = distant ? 2.4 : 0.9
        }

        func reset(initialDelay: Double) {
            active = false
            notesLeft = 0
            timer = initialDelay
            phase = 0
        }

        func sample(rate: Double, ambience: GardenAmbience, rng: inout Random) -> Double {
            if !active {
                timer -= 1.0 / rate
                if timer <= 0 {
                    if notesLeft > 0 {
                        startNote(ambience: ambience, rng: &rng)
                        notesLeft -= 1
                    } else {
                        let phraseCount = Int(rng.range(1.0, ambience == .sunnyDay ? 3.8 : 2.6))
                        notesLeft = max(0, phraseCount - 1)
                        startNote(ambience: ambience, rng: &rng)
                    }
                }
                return 0.0
            }

            let u = age / duration
            age += 1.0 / rate
            if u >= 1.0 {
                active = false
                if notesLeft > 0 {
                    timer = rng.range(0.055, 0.145)
                } else {
                    let pause: (Double, Double)
                    switch ambience {
                    case .sunnyDay: pause = distant ? (2.8, 6.4) : (1.7, 4.6)
                    case .autumnDay: pause = distant ? (4.5, 9.2) : (3.0, 7.0)
                    case .winterDay: pause = distant ? (6.0, 12.5) : (4.2, 9.5)
                    default: pause = (4.0, 8.0)
                    }
                    timer = rng.range(pause.0, pause.1)
                }
                return 0.0
            }

            let curve = u * u * (3.0 - 2.0 * u)
            var freq = fStart + (fEnd - fStart) * curve
            if vibratoRate > 0 {
                freq *= 1.0 + sin(2.0 * Double.pi * vibratoRate * age) * vibratoDepth
            }
            phase += 2.0 * Double.pi * freq / rate
            if phase > 2.0 * Double.pi { phase -= 2.0 * Double.pi }

            let env = pow(sin(Double.pi * u), 1.45)
            let tone = sin(phase) * 0.90 + sin(phase * 2.0) * 0.07 + sin(phase * 3.0) * 0.03
            return tone * env * amp
        }

        private func startNote(ambience: GardenAmbience, rng: inout Random) {
            active = true
            age = 0
            let roll = rng.nextUnit()
            let baseLo = distant ? 2050.0 : 2250.0
            let baseHi = distant ? 3150.0 : 3450.0
            let base = rng.range(baseLo, baseHi)

            if roll < 0.40 {
                // Upward sweet chirp
                fStart = base * 0.88
                fEnd = base * rng.range(1.18, 1.34)
                duration = rng.range(0.085, 0.145)
                vibratoRate = 0
                vibratoDepth = 0
            } else if roll < 0.72 {
                // Gentle downward call
                fStart = base * rng.range(1.10, 1.24)
                fEnd = base * rng.range(0.76, 0.88)
                duration = rng.range(0.11, 0.185)
                vibratoRate = 0
                vibratoDepth = 0
            } else {
                // Soft warbled note
                fStart = base
                fEnd = base * rng.range(0.95, 1.08)
                duration = rng.range(0.15, 0.24)
                vibratoRate = rng.range(20.0, 28.0)
                vibratoDepth = rng.range(0.03, 0.055)
            }

            let seasonScale: Double = ambience == .sunnyDay ? 1.0 : (ambience == .autumnDay ? 0.82 : 0.70)
            let distanceScale: Double = distant ? 0.62 : 1.0
            amp = rng.range(0.11, 0.185) * seasonScale * distanceScale
        }
    }

    private final class CricketVoice {
        let baseFreq: Double
        let pulseRate: Double
        let gain: Double
        var timer: Double
        var pulsesLeft = 0
        var active = false
        var age = 0.0
        var phase = 0.0

        init(baseFreq: Double, pulseRate: Double, gain: Double, initialDelay: Double) {
            self.baseFreq = baseFreq
            self.pulseRate = pulseRate
            self.gain = gain
            self.timer = initialDelay
        }

        func reset(initialDelay: Double) {
            active = false
            pulsesLeft = 0
            timer = initialDelay
            phase = 0
        }

        func sample(rate: Double, rng: inout Random) -> Double {
            if !active {
                timer -= 1.0 / rate
                if timer <= 0 {
                    active = true
                    age = 0
                    pulsesLeft = Int(rng.range(2.8, 4.6))
                }
                return 0.0
            }

            let pulseDur = 1.0 / pulseRate
            let total = Double(max(1, pulsesLeft)) * pulseDur
            age += 1.0 / rate
            if age >= total {
                active = false
                timer = rng.nextUnit() < 0.24 ? rng.range(2.4, 4.8) : rng.range(0.55, 1.35)
                return 0.0
            }

            let u = (age.truncatingRemainder(dividingBy: pulseDur)) / pulseDur
            let pulseEnv = pow(sin(Double.pi * u), 2.0)
            let burstEnv = sin(Double.pi * min(1.0, age / total))
            phase += 2.0 * Double.pi * baseFreq / rate
            if phase > 2.0 * Double.pi { phase -= 2.0 * Double.pi }
            return sin(phase) * pulseEnv * (0.45 + 0.55 * burstEnv) * gain
        }
    }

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

        var targetAmbience: GardenAmbience?
        var activeAmbience: GardenAmbience?
        var cachedAmbience: GardenAmbience?
        var cachedLPAlpha = 0.0
        var cachedHPAlpha = 0.0
        var cachedBedLevel = 0.0
        var ambienceGain = 0.0
        var ambienceTime = 0.0
        var rng = Random()
        var pink = PinkNoise()
        var bedLP1 = 0.0
        var bedLP2 = 0.0
        var bedHP = 0.0
        let drop0 = DropVoice()
        let drop1 = DropVoice()
        let drop2 = DropVoice()
        let drop3 = DropVoice()
        let bird0 = BirdVoice(distant: false)
        let bird1 = BirdVoice(distant: true)
        let cricket0 = CricketVoice(baseFreq: 3620.0, pulseRate: 21.0, gain: 0.058, initialDelay: 0.6)
        let cricket1 = CricketVoice(baseFreq: 3980.0, pulseRate: 19.2, gain: 0.041, initialDelay: 1.4)

        init() {
            resetAmbienceVoices()
        }

        func resetAmbienceVoices() {
            drop0.reset(delay: 0.06)
            drop1.reset(delay: 0.19)
            drop2.reset(delay: 0.31)
            drop3.reset(delay: 0.44)
            bird0.reset(initialDelay: 0.75)
            bird1.reset(initialDelay: 2.3)
            cricket0.reset(initialDelay: 0.65)
            cricket1.reset(initialDelay: 1.55)
        }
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
                let began = raw == AVAudioSession.InterruptionType.began.rawValue
                self.audioQueue.async { [weak self] in
                    guard let self else { return }
                    if began || self.engine?.isRunning == false {
                        self.resetEngineOnAudioQueue()
                    }
                }
            })
        observers.append(
            center.addObserver(
                forName: .AVAudioEngineConfigurationChange, object: nil, queue: .main
            ) { [weak self] _ in
                self?.audioQueue.async { [weak self] in
                    self?.resetEngineOnAudioQueue()
                }
            })
    }

    private func resetEngineOnAudioQueue() {
        pendingPause?.cancel()
        pendingPause = nil
        engine?.stop()
        engine = nil
    }

    private func hasPendingChime() -> Bool {
        lock.lock()
        defer { lock.unlock() }
        return nextChime != nil
    }

    private func ensureEngineRunning(pauseWhenQuietAfterStart: Bool) {
        guard UIApplication.shared.applicationState == .active else { return }
        audioQueue.async { [weak self] in
            guard let self else { return }
            if self.isContinuousSilent() && !self.hasPendingChime() { return }
            self.pendingPause?.cancel()
            self.pendingPause = nil
            guard self.startSessionAudioOnAudioQueue() else { return }
            if pauseWhenQuietAfterStart || self.isContinuousSilent() {
                self.schedulePauseOnAudioQueue()
            }
        }
    }

    private func startSessionAudioOnAudioQueue() -> Bool {
        if engine?.isRunning == true { return true }
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.ambient, mode: .default, options: [.mixWithOthers])
            try session.setActive(true)
        } catch {
            return false
        }

        // Re-check in case the user silenced or exited while the session activated.
        if isContinuousSilent() && !hasPendingChime() { return false }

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
                voice.targetAmbience = self.targetAmbience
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
            let tAmb = voice.targetAmbience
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
            let ambAttack = min(1.0, 1.0 / (rate * 0.45))
            let ambFade = min(1.0, 1.0 / (rate * 0.25))
            let pingDecay = exp(-3.4 / rate)

            for i in 0..<frames {
                cFreq += (tFreq - cFreq) * freqSmooth
                cGain += (tGain - cGain) * gainSmooth

                var pad = 0.0
                if cGain > 0.0001 {
                    p1 += twoPi * cFreq / rate
                    p2 += twoPi * (cFreq * 1.498) / rate  // gentle fifth harmony
                    if p1 > twoPi { p1 -= twoPi }
                    if p2 > twoPi { p2 -= twoPi }
                    pad = (sin(p1) * 0.65 + sin(p2) * 0.25 + sin(p1 * 2.0) * 0.10) * cGain
                }

                // Weather-matched procedural ambience (rain, breeze, birds, evening crickets).
                if voice.activeAmbience != tAmb {
                    voice.ambienceGain += (0.0 - voice.ambienceGain) * ambFade
                    if voice.ambienceGain < 0.002 {
                        voice.activeAmbience = tAmb
                        voice.resetAmbienceVoices()
                        if tAmb == nil { voice.ambienceGain = 0.0 }
                    }
                } else if tAmb != nil {
                    voice.ambienceGain += (1.0 - voice.ambienceGain) * ambAttack
                } else {
                    voice.ambienceGain = 0.0
                }

                var amb = 0.0
                if let active = voice.activeAmbience, voice.ambienceGain > 0.0002 {
                    voice.ambienceTime += 1.0 / rate
                    let t = voice.ambienceTime
                    let pink = voice.pink.next(voice.rng.bipolar())

                    if voice.cachedAmbience != active {
                        let lpCut: Double
                        let hpCut: Double
                        switch active {
                        case .surf, .surfNight:
                            lpCut = active == .surf ? 1720 : 980
                            hpCut = 104
                            voice.cachedBedLevel = active == .surf ? 1.31 : 1.08
                        case .wind:
                            lpCut = 850
                            hpCut = 125
                            voice.cachedBedLevel = 1.1
                        case .fog:
                            lpCut = 430
                            hpCut = 112
                            voice.cachedBedLevel = 0.55
                        case .rainDay:
                            lpCut = 2250.0; hpCut = 280.0; voice.cachedBedLevel = 1.05
                        case .rainNight:
                            lpCut = 1400.0; hpCut = 240.0; voice.cachedBedLevel = 0.90
                        case .sunnyDay:
                            lpCut = 780.0; hpCut = 230.0; voice.cachedBedLevel = 0.50
                        case .autumnDay:
                            lpCut = 1020.0; hpCut = 240.0; voice.cachedBedLevel = 0.68
                        case .winterDay:
                            lpCut = 620.0; hpCut = 220.0; voice.cachedBedLevel = 0.52
                        case .clearNight:
                            lpCut = 520.0; hpCut = 210.0; voice.cachedBedLevel = 0.44
                        }
                        voice.cachedLPAlpha = min(1.0, 1.0 - exp(-twoPi * lpCut / rate))
                        voice.cachedHPAlpha = min(1.0, 1.0 - exp(-twoPi * hpCut / rate))
                        voice.cachedAmbience = active
                    }

                    let swell: Double
                    switch active {
                    case .surf, .surfNight:
                        // Slow wash and retreat, phase-modulated so successive waves differ.
                        let cycle = twoPi * 0.152 * t + 0.42 * sin(0.33 * t)
                        swell = 0.56 + 0.32 * sin(cycle) - 0.105 * sin(2 * cycle)
                    case .wind:
                        swell = 0.59 + 0.27 * sin(0.76 * t) + 0.13 * sin(1.81 * t)
                    case .fog:
                        swell = 0.68 + 0.15 * sin(0.39 * t)
                    case .rainDay:
                        swell = 0.88 + 0.12 * (0.6 * sin(twoPi * 0.055 * t) + 0.4 * sin(twoPi * 0.037 * t))
                    case .rainNight:
                        swell = 0.90 + 0.10 * (0.6 * sin(twoPi * 0.048 * t) + 0.4 * sin(twoPi * 0.031 * t))
                    case .sunnyDay:
                        swell = 0.72 + 0.28 * (0.65 * sin(twoPi * 0.075 * t) + 0.35 * sin(twoPi * 0.043 * t))
                    case .autumnDay:
                        swell = 0.68 + 0.32 * (0.6 * sin(twoPi * 0.088 * t) + 0.4 * sin(twoPi * 0.051 * t))
                    case .winterDay:
                        swell = 0.76 + 0.24 * (0.6 * sin(twoPi * 0.062 * t) + 0.4 * sin(twoPi * 0.039 * t))
                    case .clearNight:
                        swell = 0.78 + 0.22 * (0.6 * sin(twoPi * 0.052 * t) + 0.4 * sin(twoPi * 0.033 * t))
                    }

                    voice.bedLP1 += (pink - voice.bedLP1) * voice.cachedLPAlpha
                    voice.bedLP2 += (voice.bedLP1 - voice.bedLP2) * voice.cachedLPAlpha
                    voice.bedHP += (voice.bedLP2 - voice.bedHP) * voice.cachedHPAlpha
                    let bed = (voice.bedLP2 - voice.bedHP) * voice.cachedBedLevel * swell

                    var detail = 0.0
                    switch active {
                    case .wind, .fog, .surf, .surfNight:
                        break
                    case .rainDay, .rainNight:
                        let nightRain = active == .rainNight
                        detail += voice.drop0.sample(rate: rate, night: nightRain, pink: pink, rng: &voice.rng)
                        detail += voice.drop1.sample(rate: rate, night: nightRain, pink: pink, rng: &voice.rng)
                        detail += voice.drop2.sample(rate: rate, night: nightRain, pink: pink, rng: &voice.rng)
                        detail += voice.drop3.sample(rate: rate, night: nightRain, pink: pink, rng: &voice.rng)
                    case .sunnyDay, .autumnDay, .winterDay:
                        detail += voice.bird0.sample(rate: rate, ambience: active, rng: &voice.rng)
                        detail += voice.bird1.sample(rate: rate, ambience: active, rng: &voice.rng)
                    case .clearNight:
                        detail += voice.cricket0.sample(rate: rate, rng: &voice.rng)
                        detail += voice.cricket1.sample(rate: rate, rng: &voice.rng)
                    }

                    amb = (bed + detail) * voice.ambienceGain
                }

                var ping = 0.0
                if pAmp > 0.0005 {
                    pPh += twoPi * pingF / rate
                    if pPh > twoPi { pPh -= twoPi }
                    ping = (sin(pPh) * 0.78 + sin(pPh * 2.0) * 0.22) * pAmp
                    pAmp *= pingDecay
                } else {
                    pAmp = 0.0
                }

                data[i] = Float(max(-0.85, min(0.85, pad + amb + ping)))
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

    // Let short tones, the pad, and ambience fades finish, then stop rendering silent audio.
    private func isContinuousSilent() -> Bool {
        lock.lock()
        defer { lock.unlock() }
        return targetGain == 0 && targetAmbience == nil
    }

    private func schedulePauseOnAudioQueue() {
        pendingPause?.cancel()
        guard engine?.isRunning == true, isContinuousSilent() else { return }
        let work = DispatchWorkItem { [weak self] in
            guard let self, self.isContinuousSilent() else { return }
            self.engine?.pause()
        }
        pendingPause = work
        audioQueue.asyncAfter(deadline: .now() + 2.2, execute: work)
    }

    private func pauseWhenQuiet() {
        audioQueue.async { [weak self] in
            self?.schedulePauseOnAudioQueue()
        }
    }

    func updateAmbience(_ ambience: GardenAmbience?) {
        guard let ambience else {
            lock.lock()
            targetAmbience = nil
            lock.unlock()
            pauseWhenQuiet()
            return
        }
        lock.lock()
        targetGain = 0.0
        targetAmbience = ambience
        lock.unlock()
        ensureEngineRunning(pauseWhenQuietAfterStart: false)
    }

    func updatePad(for phase: BreathPhaseKind, enabled: Bool) {
        guard enabled else {
            silencePad()
            return
        }
        lock.lock()
        targetAmbience = nil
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
        ensureEngineRunning(pauseWhenQuietAfterStart: false)
    }

    func silencePad() {
        celebration.forEach { $0.cancel() }
        celebration.removeAll()
        lock.lock()
        targetGain = 0.0
        targetAmbience = nil
        lock.unlock()
        pauseWhenQuiet()
    }

    private func playChime(note: Double, volume: Double = 0.16, enabled: Bool) {
        guard enabled else { return }
        lock.lock()
        nextChime = (note, volume)
        lock.unlock()
        ensureEngineRunning(pauseWhenQuietAfterStart: true)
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
