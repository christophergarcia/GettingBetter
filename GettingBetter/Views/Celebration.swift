import SwiftUI
import UniformTypeIdentifiers

struct Celebration: View {
    let goal: RecoveryGoal
    @Environment(Journal.self) private var journal
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduced
    @State private var reveal = false
    @State private var memories = false
    @State private var preview = false
    @State private var firstYear = true

    private var memoryHeading: String {
        #if targetEnvironment(simulator) || GB_PHONE_REVIEW
        if journal.vault.file == Vault.local.file { return L("Memories from the sample journal") }
        #endif
        return L("Memories")
    }

    var body: some View {
        let stage = min(Growth.labels.count - 1, max(0, goal.stage(at: Date())))
        let space = journal.space
        let labels = space.labels(streakFree: goal.tracking == .gentle)
        let anniversary = stage >= 9 && firstYear && goal.tracking != .gentle
        let quiet = reduced || journal.data.quiet
        NavigationStack {
            ScrollView {
                VStack(spacing: 22) {
                    if stage > 9 && goal.tracking != .gentle {
                        Toggle(L("Revisit one year"), isOn: $firstYear)
                    }
                    SpaceArt(space: space).frame(height: 200).clipShape(.rect(cornerRadius: 18))
                        .drawingGroup().accessibilityHidden(true)
                    if anniversary {
                        Text(L("One year.")).font(.largeTitle.bold())
                        Text(L("There may have been a time when this felt impossible.")).font(.title2)
                        Text(L("And here you are.")).font(.title2)
                    } else {
                        Text(L(labels[min(stage, labels.count - 1)])).font(.largeTitle.bold())
                    }
                    VStack(spacing: 16) {
                        Text(L("You did this.")).font(.title.bold()).foregroundStyle(Color.fern)
                        if space == .garden { Text(L("From a seed to a garden of your own.")) }
                        if space == .wilderness { Text(L("A place of your own, built one step at a time.")) }
                        DisclosureGroup(isExpanded: $memories) {
                            ForEach(Array(labels.prefix(anniversary ? 10 : stage + 1)), id: \.self) { name in
                                Label(L(name), systemImage: space.icon).padding(4)
                            }
                            LazyVStack(alignment: .leading, spacing: 12) {
                                if let entries = goal.memories, !entries.isEmpty {
                                    Label(memoryHeading, systemImage: "book.closed")
                                        .font(.headline)
                                        .foregroundStyle(Color.fern)
                                        .accessibilityAddTraits(.isHeader)
                                        .padding(.top, 12)
                                    ForEach(entries) { memory in
                                        LookBackMemory(memory: memory)
                                    }
                                }
                                ForEach(
                                    journal.data.keepsakes.filter {
                                        !$0.memorial && ($0.goal == nil || $0.goal == goal.id)
                                    }
                                ) {
                                    KeepsakeDetail(item: $0)
                                }
                            }
                            .multilineTextAlignment(.leading)
                        } label: {
                            Text(L("Look back")).frame(minHeight: 44)
                        }
                        Button(L("Preview card")) { preview = true }
                            .gardenProminentButton().controlSize(.large)
                    }.opacity(reveal || quiet ? 1 : 0)
                }.multilineTextAlignment(.center)
                    .padding(.horizontal, 18)
                    .padding(.top, 12)
                    .padding(.bottom, 28)
            }.paperNavBar()
                .toolbar { Button(L("Close")) { dismiss() } }
                .sheet(isPresented: $preview) {
                    CardPreview(space: space, stage: anniversary ? 9 : stage, showTime: goal.tracking != .gentle)
                }
                .onAppear {
                    withAnimation(quiet ? nil : .easeIn(duration: 1.2)) { reveal = true }
                    if !quiet {
                        SoundManager.shared.playCelebration(
                            soundEnabled: journal.data.soundEnabled, hapticsEnabled: journal.data.hapticsEnabled)
                    }
                }
        }
    }
}

private struct LookBackMemory: View {
    let memory: Memory
    @State private var expanded = false

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            if memory.text.isEmpty {
                date
            } else {
                DisclosureGroup(isExpanded: $expanded) {
                    Text(memory.text)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                } label: {
                    VStack(alignment: .leading, spacing: 4) {
                        date
                        if !expanded {
                            Text(memory.text).lineLimit(1)
                        }
                    }
                    .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                    .contentShape(Rectangle())
                }
            }
            if let voice = memory.voiceNote {
                MemoryPlayback(data: voice)
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.fern.opacity(0.08), in: .rect(cornerRadius: 14))
    }

    private var date: some View {
        Text(memory.date, style: .date)
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(Color.fern)
    }
}

struct GardenArt: View {
    var body: some View {
        Canvas { c, size in
            let k = min(size.width / 300, size.height / 200)
            c.translateBy(x: (size.width - 300 * k) / 2, y: (size.height - 200 * k) / 2)
            c.scaleBy(x: k, y: k)
            func oval(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ color: UInt32) {
                c.fill(Path(ellipseIn: CGRect(x: x, y: y, width: w, height: h)), with: .color(Color(hex: color)))
            }
            func rect(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ color: UInt32) {
                c.fill(
                    Path(roundedRect: CGRect(x: x, y: y, width: w, height: h), cornerRadius: 4),
                    with: .color(Color(hex: color)))
            }
            oval(52, 0, 196, 196, 0xB4E6DE)
            oval(157, 16, 49, 49, 0xFFF1A4)
            oval(9, 129, 280, 66, 0x7ABD76)
            rect(88, 80, 13, 76, 0x784636)
            for i in 0..<22 {
                let a = Double(i) * 2.4
                oval(64 + 44 * cos(a), 46 + 27 * sin(a), 62, 57, [0xF77887, 0xFFADAE, 0xF9739C][i % 3])
            }
            for i in 0..<52 {
                let a = Double(i) * 2.4
                oval(91 + cos(a) * Double(i % 55), 70 + sin(a) * Double(i % 44), 6, 6, 0xFFE7BD)
            }
            rect(145, 102, 90, 59, 0xFFE3AE)
            var roof = Path()
            roof.addLines([CGPoint(x: 133, y: 109), CGPoint(x: 190, y: 58), CGPoint(x: 247, y: 109)])
            roof.closeSubpath()
            c.fill(roof, with: .color(Color(hex: 0xC94E37)))
            rect(178, 122, 24, 39, 0x215C54)
            for x: CGFloat in [152, 210] { rect(x, 122, 17, 19, 0xD68036) }
            for i in 0..<28 {
                let x = Double(i) * 8.2 + 34
                let y = 164 + sin(Double(i) * 3.7) * 10
                oval(x, y, 10, 10, [0xFFE482, 0xF77893, 0xFFFFF2][i % 3])
            }
        }
    }
}

// The shareable image and its spoken label use exactly the same public milestone text.
private struct PublicArt: View {
    let space: HomeSpace
    let stage: Int
    let showTime: Bool
    var heading: String {
        let labels = space.labels(streakFree: !showTime)
        return L(stage == 9 && showTime ? "One year." : labels[min(stage, labels.count - 1)])
    }
    var body: some View {
        VStack(spacing: 22) {
            SpaceArt(space: space).frame(width: 312, height: 194).clipShape(.rect(cornerRadius: 16))
            Text(heading).font(.system(size: 32, weight: .bold, design: space == .garden ? .rounded : .default))
            Text(L("I did this.")).font(.system(size: 23, weight: .semibold, design: space == .garden ? .rounded : .default))
        }
        .foregroundStyle(Color(hex: space.palette(holiday: .ordinary, dark: false).fern))
        .frame(width: 360, height: 450)
        .background(Color(hex: space.palette(holiday: .ordinary, dark: false).paper))
        .multilineTextAlignment(.center)
    }
}

struct ExportFile: FileDocument {
    static var readableContentTypes: [UTType] { [.png, .json, .pdf] }
    let bytes: Data
    init(_ bytes: Data) { self.bytes = bytes }
    init(configuration: ReadConfiguration) throws {
        guard let data = configuration.file.regularFileContents else { throw CocoaError(.fileReadCorruptFile) }
        bytes = data
    }
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: bytes)
    }
}

private struct CardPreview: View {
    let space: HomeSpace
    let stage: Int
    let showTime: Bool
    @Environment(\.dismiss) private var dismiss
    @State private var artwork: (image: UIImage, png: Data)?
    @State private var download = false
    @State private var error = false
    var body: some View {
        let card = PublicArt(space: space, stage: stage, showTime: showTime)
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    if let artwork {
                        let image = Image(uiImage: artwork.image)
                        image.resizable().scaledToFit()
                            .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                            .accessibilityLabel(
                            card.heading + " " + L("I did this."))
                        Text(
                            L(
                                "Only artwork and milestone words appear. A personal account may reveal your identity."
                            ))
                        ShareLink(item: image, preview: SharePreview(L(space.name), image: image)) {
                            Label(L("Share"), systemImage: "square.and.arrow.up")
                        }.gardenProminentButton().controlSize(.large)
                        Button(L("Save image")) { download = true }
                            .buttonStyle(.bordered).controlSize(.large)
                            .fileExporter(
                                isPresented: $download, document: ExportFile(artwork.png), contentType: .png,
                                defaultFilename: L(space.name)
                            ) {
                                if case .failure = $0 { error = true }
                            }
                    }
                    if error { Text(L("Couldn’t save the file. Try again.")) }
                }.padding(.horizontal, 18)
                    .padding(.top, 12)
                    .padding(.bottom, 28)
            }.paperNavBar()
                .toolbar { Button(L("Close")) { dismiss() } }
                .task {
                    guard artwork == nil else { return }
                    let renderer = ImageRenderer(content: card)
                    renderer.scale = 3
                    // Compressing the picture would hold up the sheet as it slides in.
                    guard let image = renderer.uiImage,
                        let png = await Task.detached(operation: { image.pngData() }).value
                    else {
                        error = true
                        return
                    }
                    artwork = (image, png)
                }
        }
    }
}
