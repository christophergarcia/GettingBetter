import ImageIO
import PhotosUI
import SwiftUI

extension Landscape {
    @MainActor init(_ journal: Journal, now: Date) {
        self.init()
        space = journal.space
        let calendar = Calendar.current
        season = (calendar.component(.month, from: now) % 12) / 3
        var hour = calendar.component(.hour, from: now)
        #if targetEnvironment(simulator)
        if journal.preview || journal.vault.defaults !== UserDefaults.standard {
            let values = ProcessInfo.processInfo.environment
            if let s = values["GARDEN_TEST_SEASON"].flatMap(Int.init), (0...3).contains(s) { season = s }
            hour = values["GARDEN_TEST_HOUR"].flatMap(Int.init) ?? hour
        }
        #endif
        let choices = space == .minimal ? Scenery() : journal.scenery
        seasonalSnow = choices.weather == .automatic
        scenery = choices.resolved(hour: hour, day: calendar.ordinality(of: .day, in: .year, for: now) ?? 1)
        let data = journal.data
        let active = journal.active
        if let goal = active {
            stage = goal.stage(at: now)
            years = goal.years(at: now)
            plots = data.goals.lazy.filter { $0.id != goal.id }.prefix(6).map { $0.id.uuidString }
        }
        guard space != .minimal else { return }
        // Only build identifiers that fit on the island. Changes to a distant
        // keepsake should not invalidate and rebuild every 3D entity.
        let items = data.keepsakes.lazy.filter { $0.goal == nil || $0.goal == active?.id }
        if let memorial = items.first(where: \.memorial) { ornaments.append(memorial.sceneID) }
        ornaments += items.filter { !$0.memorial }.prefix(10 - ornaments.count).map(\.sceneID)
        ornaments += data.discoveries.prefix(10 - ornaments.count)
        // Twelve accents fill the scene. Bound each legacy counter before adding.
        enrichment = [data.checkIns.count, data.sessionCount, data.waterCount].reduce(0) {
            min(12, $0 + min(12, max(0, $1)))
        }
    }
}

extension Keepsake {
    var sceneID: String { (memorial ? "Memorial" : object) + id.uuidString }
}

private final class KeepsakeImage {
    let bytes: Data
    let image: UIImage

    init(bytes: Data, image: UIImage) {
        self.bytes = bytes
        self.image = image
    }

    static let cache: NSCache<NSUUID, KeepsakeImage> = {
        let cache = NSCache<NSUUID, KeepsakeImage>()
        cache.totalCostLimit = 32 * 1024 * 1024
        cache.countLimit = 48
        return cache
    }()

    // Read only the header to reserve the final size before the first decode.
    static func aspectRatio(_ bytes: Data) -> CGFloat {
        guard let source = CGImageSourceCreateWithData(bytes as CFData, nil),
              let metadata = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
              let width = metadata[kCGImagePropertyPixelWidth] as? CGFloat,
              let height = metadata[kCGImagePropertyPixelHeight] as? CGFloat,
              width > 0, height > 0 else { return 1 }
        let rotated = (metadata[kCGImagePropertyOrientation] as? Int ?? 1) >= 5
        return rotated ? height / width : width / height
    }
}

struct KeepsakePhotoView: View {
    let id: UUID
    let data: Data
    let label: String
    @State private var loaded: KeepsakeImage?

    var body: some View {
        let cached = loaded ?? KeepsakeImage.cache.object(forKey: id as NSUUID)
        Group {
            if let cached, cached.bytes == data {
                Image(uiImage: cached.image)
                    .resizable()
                    .scaledToFit()
                    .accessibilityLabel(label)
            } else {
                Color.fern.opacity(0.06)
                    .aspectRatio(KeepsakeImage.aspectRatio(data), contentMode: .fit)
                    .accessibilityHidden(true)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .task(id: data) {
            if let cached, cached.bytes == data {
                if loaded !== cached { loaded = cached }
                return
            }
            let bytes = data
            let decode = Task.detached(priority: .userInitiated) { () -> UIImage? in
                guard !Task.isCancelled, let raw = UIImage(data: bytes) else { return nil }
                return raw.preparingForDisplay() ?? raw
            }
            let decoded = await withTaskCancellationHandler {
                await decode.value
            } onCancel: {
                decode.cancel()
            }
            guard !Task.isCancelled, let decoded else { return }
            let result = KeepsakeImage(bytes: bytes, image: decoded)
            let cost = decoded.cgImage.map { $0.bytesPerRow * $0.height } ?? bytes.count
            KeepsakeImage.cache.setObject(result, forKey: id as NSUUID, cost: cost)
            loaded = result
        }
        .onDisappear { loaded = nil }
    }
}

struct KeepsakeDetail: View {
    @Environment(\.homeSpace) private var space
    var item: Keepsake
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label(item.name, systemImage: item.memorial ? "tree.fill" : (space == .garden ? "heart.fill" : "bookmark")).font(.headline)
            if !item.note.isEmpty { Text(item.note) }
            if let photo = item.photo {
                KeepsakePhotoView(id: item.id, data: photo, label: item.name)
            }
        }
    }
}

struct KeepsakeEditor: View {
    @Environment(Journal.self) private var journal
    @Environment(\.dismiss) private var dismiss
    @State var item: Keepsake
    @State private var picker: PhotosPickerItem?
    @State private var error = false
    @State private var loading = false
    @State private var deleting = false
    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField(L("Name"), text: $item.name).accessibilityIdentifier("keepsakeName")
                    Toggle(L("In remembrance"), isOn: $item.memorial)
                    if !item.memorial {
                        if journal.space != .minimal {
                            Picker(L(journal.space == .garden ? "Garden object" : "Retreat object"), selection: $item.object) {
                                Text(L(journal.space == .garden ? "Rose" : "Cairn")).tag("Rose")
                                Text(L("Lantern")).tag("Lantern")
                            }
                        }
                        Menu(L("Ideas")) {
                            ForEach(
                                [
                                    "Family", "Children", "Partner", "Chosen family", "Health", "Dignity",
                                    "Independence", "Pride", "Work", "Finances", "My future",
                                ], id: \.self
                            ) { idea in
                                Button(L(idea)) { item.name = L(idea) }
                            }
                        }
                    } else {
                        Text(
                            L(journal.space == .minimal
                                ? "Remembrances stay apart from milestones and sharing."
                                : "A remembrance tree stays apart from milestones and sharing."))
                    }
                    Picker(L(journal.space == .garden ? "Garden" : "Journey"), selection: $item.goal) {
                        Text(L(journal.space == .garden ? "All gardens" : "All journeys")).tag(UUID?.none)
                        ForEach(journal.data.goals) { goal in Text(goal.title).tag(Optional(goal.id)) }
                    }
                    Toggle(L("Show during a pause"), isOn: $item.showInPause)
                    DatePicker(
                        L("Date"),
                        selection: Binding(
                            get: { item.createdAt ?? Date() },
                            set: { item.createdAt = $0 }),
                        in: ...Date(),
                        displayedComponents: .date)
                    Toggle(
                        L("Include in On this day"),
                        isOn: Binding(
                            get: { item.revisitOnThisDay ?? false },
                            set: {
                                item.revisitOnThisDay = $0 ? true : nil
                                if $0 && item.createdAt == nil { item.createdAt = Date() }
                            }))
                }
                Section {
                    TextField(L("Private note"), text: $item.note, axis: .vertical)
                    PhotosPicker(selection: $picker, matching: .images) {
                        Label(L("Choose photo"), systemImage: "photo")
                    }
                    if loading { ProgressView() }
                    if error { Text(L("Couldn’t load photo. Try a different image.")) }
                    if item.photo != nil {
                        KeepsakeDetail(item: item)
                        Button(L("Remove photo"), role: .destructive) {
                            item.photo = nil
                            picker = nil
                        }
                    }
                }
                if journal.data.keepsakes.contains(where: { $0.id == item.id }) {
                    Button(L("Delete"), role: .destructive) { deleting = true }
                        .confirmationDialog(L("Delete this keepsake?"), isPresented: $deleting, titleVisibility: .visible) {
                            Button(L("Delete"), role: .destructive) {
                                journal.data.keepsakes.removeAll { $0.id == item.id }
                                dismiss()
                            }
                        }
                }
            }
            .navigationTitle(L("Keepsake"))
            .paperList()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(L("Cancel")) { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(L("Save")) {
                        var trimmed = item
                        trimmed.name = item.name.trimmingCharacters(in: .whitespacesAndNewlines)
                        trimmed.note = item.note.trimmingCharacters(in: .whitespacesAndNewlines)
                        if trimmed.createdAt == nil, !journal.data.keepsakes.contains(where: { $0.id == trimmed.id }) {
                            trimmed.createdAt = Date()
                        }
                        journal.put(trimmed, in: \.keepsakes)
                        dismiss()
                    }
                    .disabled(loading || item.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
            .task(id: picker) {
                error = false
                loading = picker != nil
                guard let picker else { return }
                defer { if !Task.isCancelled { loading = false } }
                guard let bytes = try? await picker.loadTransferable(type: Data.self),
                    !Task.isCancelled, let image = UIImage(data: bytes),
                    let thumb = await image.byPreparingThumbnail(ofSize: .init(width: 1024, height: 1024)),
                    !Task.isCancelled, let jpeg = thumb.jpegData(compressionQuality: 0.78)
                else {
                    if !Task.isCancelled { error = true }
                    return
                }
                item.photo = jpeg
            }
        }
    }
}
