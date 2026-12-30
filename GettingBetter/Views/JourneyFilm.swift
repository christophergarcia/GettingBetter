import AVFoundation
import SwiftUI

private let filmInk = Color(hex: 0x091B1D)
private let filmGold = Color(hex: 0xFFDC99)

private struct FilmShot {
    let date: Date
    let title: String
    let caption: String
    let stage: Int
    let image: UIImage?
    let voice: Data?
    let symbol: String
    let sky: Scenery.Sky

    static func edit(_ goal: RecoveryGoal, data: Archive, today: Date) -> [Self] {
        let calendar = Calendar.current
        let first = min(today, goal.gardenStart())
        let entries = StoryTimeline(archive: data, space: .garden, goalID: goal.id, now: today).entries
            .filter { $0.date >= first && $0.date <= today }.sorted { $0.date < $1.date }
        let hidden = Set(data.keepsakes.filter { $0.memorial || $0.showInPause == false }.map(\.id))
        let photos = entries.filter { item in
            guard let id = item.sourceID else { return false }
            return item.kind == .photo && item.photo != nil && !hidden.contains(id)
        }
        let memories = entries.filter { $0.kind == .memory }
        let milestones = entries.filter { $0.kind == .milestone && $0.date > first }
        var selected: [StoryEntry] = []
        // Reserve space for the first and most recent entries, birthdays and photographs.
        func append(_ entry: StoryEntry?) {
            if let entry, selected.count < 10, !selected.contains(where: { $0.id == entry.id }) {
                selected.append(entry)
            }
        }
        append(memories.first)
        append(memories.last)
        for item in photos.suffix(3) { append(item) }
        for index in [9, 10, 6, 7, 11, 12, 13, 14] {
            append(milestones.first { $0.id.hasSuffix("-" + String(index)) })
        }
        if let middle = calendar.date(byAdding: .month, value: 6, to: first) {
            append(memories.min { abs($0.date.timeIntervalSince(middle)) < abs($1.date.timeIntervalSince(middle)) })
        }
        let candidates = memories + milestones
        while selected.count < 10 {
            let stops = [first, today] + selected.map(\.date)
            let remaining = candidates.filter { item in !selected.contains { $0.id == item.id } }
            guard let next = remaining.max(by: { a, b in
                func distance(_ entry: StoryEntry) -> TimeInterval {
                    stops.map { abs(entry.date.timeIntervalSince($0)) }.min() ?? 0
                }
                return distance(a) < distance(b)
            }) else { break }
            append(next)
        }
        var scenes = [Self(date: first, title: goal.title, caption: L("The first day"), stage: 0,
                           image: nil, voice: nil, symbol: "sunrise.fill", sky: .dawn)]
        for (i, item) in selected.sorted(by: { $0.date < $1.date }).enumerated() {
            let stage = Growth.stage(from: first, to: item.date)
            let milestone = item.kind == .milestone
            let quotation = item.kind == .memory
            let sameDay = memories.first { memory in
                calendar.isDate(memory.date, inSameDayAs: item.date) && !selected.contains { $0.id == memory.id }
            }
            let skies: [Scenery.Sky] = [.day, .dusk, .day, .night, .dawn, .day, .dusk]
            scenes.append(Self(date: item.date, title: quotation ? "“" + item.body + "”" : milestone ? item.body : item.title,
                               caption: quotation ? "" : milestone ? (sameDay?.body ?? "") : item.body,
                               stage: stage, image: item.photo.flatMap { UIImage(data: $0) },
                               voice: item.voiceNote ?? (milestone ? sameDay?.voiceNote : nil),
                               symbol: item.kind.icon, sky: skies[i % skies.count]))
        }
        scenes.append(Self(date: today, title: L("Still growing"), caption: goal.duration(today),
                           stage: goal.stage(at: today), image: nil, voice: nil, symbol: "leaf.fill", sky: .dusk))
        return scenes
    }
}

// Borrow the shared renderer while the film is on screen.
private struct FilmIsland: UIViewRepresentable {
    let scene: Landscape
    let index: Int
    let finale: Bool
    let fraction: Double
    let motion: Bool
    let playing: Bool

    func makeCoordinator() -> CottageScene.Coordinator { .init() }

    func makeUIView(context: Context) -> DioramaHostView {
        let host = DioramaHostView()
        host.isUserInteractionEnabled = false
        return host
    }

    func updateUIView(_ host: DioramaHostView, context: Context) {
        let state = SharedDiorama.HostState(land: scene, water: 0, suspended: false, frozen: false,
                                           motion: motion && playing, picked: { _ in }, frameCamera: frame)
        SharedDiorama.shared.registerOrUpdate(id: context.coordinator.id, container: host, state: state)
    }

    private func frame(_ view: Diorama) {
        let t = motion ? Float(fraction) : 0.5
        let sign: Float = index.isMultiple(of: 2) ? 1 : -1
        var target = SIMD3<Float>(0, 0.35, 0)
        var distance: Float = 12.8 - 1.9 * t
        var tilt: Float = 0.42 + 0.09 * t
        var angle: Float = -0.16 + sign * (t - 0.5) * 0.48
        if index == 0 {
            distance = 15.8 - 2 * t
        } else if finale {
            distance = 11.2 + 5.6 * t
        } else if scene.space == .garden && index == 1 && scene.stage < 6 {
            target = [-0.29, 0.34, 1.36]
            distance = 3.1 + 2.1 * t
            tilt = 0.35
            angle = -0.16 + t * 0.32
        } else if index > 0 && index % 3 == 0 && scene.space == .garden && scene.stage >= 7 {
            target = [-1.28, 1.12, -0.12]
            distance = 7.4 + 1.65 * t
            angle = 0.28 - t * 0.49
            tilt = 0.22
        } else if index % 3 == 2 {
            distance = 9.8 + t * 2.7
            tilt = 0.71 - t * 0.26
        }
        view.frameFilm(target: target, distance: distance, elevation: tilt, azimuth: angle)
    }

    static func dismantleUIView(_ view: DioramaHostView, coordinator: CottageScene.Coordinator) {
        SharedDiorama.shared.unregister(id: coordinator.id)
    }
}

@MainActor private final class FilmAudio {
    private var score: AVAudioPlayer?
    private var recording: AVAudioPlayer?

    func sync(time: Double, playing: Bool, audible: Bool) {
        recording?.stop()
        guard playing && audible else { score?.pause(); return }
        if score == nil, let url = Bundle.main.url(forResource: "FirstLight", withExtension: "m4a") {
            score = try? AVAudioPlayer(contentsOf: url)
            score?.volume = 0.65
        }
        score?.currentTime = time
        score?.play()
    }

    func listen(_ clip: Data) {
        recording = try? AVAudioPlayer(data: clip)
        recording?.play()
    }
}

struct JourneyFilm: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var phase
    @Environment(\.accessibilityReduceMotion) private var reduce
    @Environment(\.appLocked) private var locked
    @State private var shots: [FilmShot]
    @State private var space: HomeSpace = .garden
    @State private var player = FilmAudio()
    @State private var offset = 0.0
    @State private var started: TimeInterval?
    @State private var audible = false
    @State private var seeking = false
    @State private var resume = false
    @State private var looping: Bool
    private let scenery: Scenery
    private let quiet: Bool
    private let duration = 60.0

    init(journal: Journal, goal: RecoveryGoal, preview: Bool = false) {
        _space = State(initialValue: preview || journal.space == .minimal ? .garden : journal.space)
        _shots = State(initialValue: FilmShot.edit(goal, data: journal.data, today: Date()))
        scenery = journal.scenery
        quiet = journal.data.quiet
        _looping = State(initialValue: preview)
    }

    private var playing: Bool { started != nil }
    private var length: Double { duration / Double(shots.count) }
    private var motion: Bool { !reduce && !quiet }
    private var position: Double {
        min(duration, offset + (started.map { CACurrentMediaTime() - $0 } ?? 0))
    }

    private func seek(_ time: Double, play: Bool) {
        offset = max(0, min(duration, time))
        started = play && offset < duration ? CACurrentMediaTime() : nil
        player.sync(time: offset, playing: playing, audible: audible)
    }

    private func toggle() { seek(position == duration ? 0 : position, play: !playing) }

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30, paused: !playing)) { _ in
            let time = position
            let index = min(shots.count - 1, Int(time / length))
            let shot = shots[index]
            let progress = min(1, time / length - Double(index))
            GeometryReader { proxy in
                let landscape = proxy.size.width > proxy.size.height
                ZStack {
                    filmInk.ignoresSafeArea()
                    picture(shot, index, progress, landscape)
                        .ignoresSafeArea()
                        .accessibilityHidden(true)
                    VStack(spacing: 0) {
                        bar
                        Spacer(minLength: 0)
                        let height = proxy.size.height
                        ViewThatFits(in: .vertical) {
                            words(shot, index, landscape).fixedSize(horizontal: false, vertical: true)
                            ScrollView { words(shot, index, landscape) }.id("scroll-\(index)")
                        }
                        .frame(maxHeight: height * (landscape ? 0.39 : 0.36), alignment: .bottom)
                        .padding(.bottom, landscape ? 0 : 16)
                        scrubber(time)
                        controls(index, time, landscape)
                    }
                    .padding(.horizontal, landscape ? 12 : 24)
                    .padding(.bottom, 6)
                }
            }
            .onChange(of: time >= duration) { _, ended in
                if ended && playing { seek(looping ? 0 : duration, play: looping) }
            }
        }
        .preferredColorScheme(.dark)
        .onAppear { if motion && !UIAccessibility.isVoiceOverRunning { seek(0, play: true) } }
        .onDisappear { seek(position, play: false) }
        .onChange(of: phase) { if phase != .active { seek(position, play: false) } }
        .onChange(of: locked) { if locked { dismiss() } }
    }

    private func picture(_ shot: FilmShot, _ index: Int, _ t: Double, _ wide: Bool) -> some View {
        var land = Landscape()
        land.space = space
        land.stage = shot.stage
        land.years = Calendar.current.dateComponents([.year], from: shots[0].date, to: shot.date).year ?? 0
        land.season = Calendar.current.component(.month, from: shot.date) % 12 / 3
        land.scenery = scenery
        land.scenery.sky = shot.sky
        land.scenery.weather = .clear
        land.enrichment = min(12, index)
        let veil = motion && playing ? max(0, 1 - min(t, 1 - t) * 15) : 0
        return GeometryReader { proxy in
            let w = proxy.size.width, h = proxy.size.height
            let frameWidth = wide ? w * 0.63 : w
            let frameHeight = wide ? h : h * 0.71
            ZStack(alignment: .topTrailing) {
                FilmIsland(scene: land, index: index, finale: index == shots.count - 1, fraction: t, motion: motion, playing: playing && shot.image == nil)
                    .frame(width: frameWidth, height: frameHeight)
                if let image = shot.image {
                    Image(uiImage: image)
                        .resizable().scaledToFill()
                        .frame(width: frameWidth, height: frameHeight)
                        .scaleEffect(1 + (motion ? t * 0.065 : 0))
                        .clipped()
                }
                LinearGradient(stops: [
                    .init(color: .black.opacity(0.46), location: 0),
                    .init(color: .clear, location: 0.29),
                    .init(color: .clear, location: 0.54),
                    .init(color: filmInk, location: 1)
                ], startPoint: .top, endPoint: .bottom)
                .frame(width: frameWidth, height: frameHeight)
                if wide {
                    LinearGradient(colors: [filmInk, .clear, .clear], startPoint: .leading, endPoint: .trailing)
                        .frame(width: frameWidth)
                }
            }
            .frame(width: w, height: h, alignment: .topTrailing)
            .overlay { if veil > 0 { filmInk.opacity(veil * 0.94) } }
        }
    }

    private var bar: some View {
        HStack {
            Button { dismiss() } label: { icon("xmark") }.accessibilityLabel(L("Close"))
            Spacer()
            Menu {
                ForEach([HomeSpace.garden, .wilderness, .coastal], id: \.self) { option in
                    Button { space = option } label: {
                        Label(L(option.name), systemImage: option == space ? "checkmark" : option.icon)
                    }
                }
            } label: {
                HStack(spacing: 7) {
                    Image(systemName: space.icon)
                    Text(L(space.name)).fontWeight(.semibold)
                    Image(systemName: "chevron.down").font(.caption2.bold())
                }.font(.subheadline).padding(.horizontal, 15).frame(minHeight: 44)
                    .background(.black.opacity(0.34), in: .capsule)
            }.accessibilityLabel(L("Choose your space"))
            Spacer()
            Button {
                audible.toggle()
                player.sync(time: position, playing: playing, audible: audible)
            } label: { icon(audible ? "speaker.wave.2.fill" : "speaker.slash.fill") }
                .accessibilityLabel(audible ? L("Mute music") : L("Play music"))
        }
        .padding(.top, 6)
        .foregroundStyle(.white)
    }

    private func icon(_ name: String) -> some View {
        Image(systemName: name).font(.body.weight(.medium)).frame(width: 44, height: 44)
            .background(.black.opacity(0.34), in: .circle)
    }

    private func words(_ shot: FilmShot, _ index: Int, _ wide: Bool) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 9) {
                Image(systemName: shot.symbol)
                Text(shot.date.formatted(date: .long, time: .omitted)).tracking(1.3).textCase(.uppercase)
            }
            .font(.caption.weight(.bold)).foregroundStyle(filmGold)
            Text(shot.title)
                .font(.system(shot.title.count > 36 ? .title2 : .largeTitle, design: .serif, weight: .medium))
                .foregroundStyle(.white)
                .fontDesign(.serif)
                .accessibilityAddTraits(.isHeader)
            if !shot.caption.isEmpty {
                Text(shot.caption).font(.body).foregroundStyle(.white.opacity(0.88))
            }
            if let audio = shot.voice {
                Button(L("Play voice note"), systemImage: "waveform") {
                    seek(position, play: false)
                    player.listen(audio)
                }.foregroundStyle(filmGold).frame(minHeight: 44)
            }
        }
        .multilineTextAlignment(.leading)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.trailing, wide ? 300 : 0)
        .id(index)
        .transition(.opacity)
        .animation(motion && playing ? .easeInOut(duration: 0.32) : nil, value: index)
    }

    private func scrubber(_ time: Double) -> some View {
        GeometryReader { proxy in
            let width = proxy.size.width
            ZStack(alignment: .leading) {
                HStack(spacing: 3) {
                    ForEach(shots.indices, id: \.self) { i in
                        Capsule().fill(.white.opacity(0.29)).frame(height: 4)
                            .overlay(alignment: .leading) {
                                GeometryReader { segment in
                                    Capsule().fill(filmGold)
                                        .frame(width: segment.size.width * min(1, max(0, time / length - Double(i))))
                                }
                            }
                    }
                }
                Circle().fill(filmGold).frame(width: 12, height: 12)
                    .offset(x: (width - 12) * time / duration)
            }
            .frame(height: 44)
            .contentShape(.rect)
            .gesture(DragGesture(minimumDistance: 0).onChanged { event in
                if !seeking { resume = playing; seeking = true }
                seek(event.location.x / max(width, 1) * duration, play: false)
            }.onEnded { _ in
                seeking = false
                seek(offset, play: resume)
            })
        }
        .frame(height: 44)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(L("Journey film"))
        .accessibilityValue(clock(time))
        .accessibilityAdjustableAction { direction in
            seek(time + (direction == .increment ? length : -length), play: playing)
        }
    }

    private func clock(_ seconds: Double) -> String {
        String(format: "%d:%02d", Int(seconds) / 60, Int(seconds) % 60)
    }

    private func controls(_ index: Int, _ time: Double, _ wide: Bool) -> some View {
        HStack {
            Text(clock(time)).font(.caption.monospacedDigit()).foregroundStyle(.white.opacity(0.8))
            Spacer()
            Button { seek(Double(max(0, index - 1)) * length, play: playing) } label: {
                Image(systemName: "backward.end.fill").frame(width: 44, height: 44)
            }.accessibilityLabel(L("Previous moment"))
            Spacer()
            Button(action: toggle) {
                Image(systemName: playing ? "pause.fill" : time >= duration ? "arrow.counterclockwise" : "play.fill")
                    .font(.title2).foregroundStyle(filmInk)
                    .frame(width: wide ? 48 : 62, height: wide ? 48 : 62)
                    .background(.white, in: .circle)
            }.accessibilityLabel(playing ? L("Pause") : time >= duration ? L("Replay") : L("Play"))
            Spacer()
            Button { seek(Double(index + 1) * length, play: playing) } label: {
                Image(systemName: "forward.end.fill").frame(width: 44, height: 44)
            }.accessibilityLabel(L("Next moment")).disabled(index == shots.count - 1)
            Spacer()
            Button { looping.toggle() } label: {
                Image(systemName: "repeat").frame(width: 44, height: 44)
                    .foregroundStyle(looping ? filmGold : Color.white.opacity(0.6))
            }.accessibilityLabel(L("Repeat")).accessibilityAddTraits(looping ? .isSelected : [])
        }
        .foregroundStyle(.white)
        .buttonStyle(.plain)
        .font(.title3)
    }
}
