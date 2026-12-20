import PhotosUI
import SwiftUI

extension Landscape {
    @MainActor init(_ journal: Journal, now: Date) {
        self.init()
        let data = journal.data
        if let goal = journal.active {
            stage = goal.stage(at: now)
            years = goal.years(at: now)
            plots = data.goals.filter { $0.id != goal.id }.map { $0.id.uuidString }
        }
        let items = data.keepsakes.filter { $0.goal == nil || $0.goal == journal.active?.id }
        // One quiet memorial grove represents all remembrance entries.
        let memorial = items.first(where: \.memorial).map { [$0.sceneID] } ?? []
        ornaments = memorial + items.filter { !$0.memorial }.map(\.sceneID) + data.discoveries
        // Twelve accents fill the scene. Bound each legacy counter before adding.
        enrichment = [data.checkIns.count, data.sessionCount, data.waterCount].reduce(0) {
            min(12, $0 + min(12, max(0, $1)))
        }
    }
}

extension Keepsake {
    var sceneID: String { (memorial ? "Memorial" : object) + id.uuidString }
}

private enum KeepsakeImageCache {
    static let shared: NSCache<NSString, UIImage> = {
        let cache = NSCache<NSString, UIImage>()
        cache.countLimit = 48
        return cache
    }()

    static func key(id: UUID, data: Data) -> NSString {
        let head = data.prefix(16).map { String(format: "%02x", $0) }.joined()
        let tail = data.suffix(16).map { String(format: "%02x", $0) }.joined()
        return "\(id.uuidString)-\(data.count)-\(head)-\(tail)" as NSString
    }
}

private struct KeepsakePhotoView: View {
    let id: UUID
    let data: Data
    let label: String
    @State private var image: UIImage?

    var body: some View {
        let cacheKey = KeepsakeImageCache.key(id: id, data: data)
        let displayed = image ?? KeepsakeImageCache.shared.object(forKey: cacheKey)
        Group {
            if let displayed {
                Image(uiImage: displayed)
                    .resizable()
                    .scaledToFit()
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .accessibilityLabel(label)
            }
        }
        .task(id: cacheKey) {
            if let cached = KeepsakeImageCache.shared.object(forKey: cacheKey) {
                image = cached
                return
            }
            let bytes = data
            let decoded = await Task.detached(priority: .userInitiated) { () -> UIImage? in
                guard let raw = UIImage(data: bytes) else { return nil }
                return raw.preparingForDisplay() ?? raw
            }.value
            guard !Task.isCancelled, let decoded else { return }
            KeepsakeImageCache.shared.setObject(decoded, forKey: cacheKey)
            image = decoded
        }
    }
}

struct KeepsakeDetail: View {
    var item: Keepsake
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label(item.name, systemImage: item.memorial ? "tree.fill" : "heart.fill").font(.headline)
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
                        Picker(L("Garden object"), selection: $item.object) {
                            ForEach(["Rose", "Lantern"], id: \.self) { Text(L($0)).tag($0) }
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
                        Text(L("A remembrance tree stays apart from milestones and sharing."))
                    }
                    Picker(L("Garden"), selection: $item.goal) {
                        Text(L("All gardens")).tag(UUID?.none)
                        ForEach(journal.data.goals) { goal in Text(goal.title).tag(Optional(goal.id)) }
                    }
                    Toggle(L("Show during a pause"), isOn: $item.showInPause)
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
