import AVFAudio
import Speech
import PhotosUI
import SwiftUI

/// On-device voice note recorder and player for memories and time capsules.
@MainActor @Observable
final class VoiceNoteController: NSObject, AVAudioRecorderDelegate, AVAudioPlayerDelegate {
    var recording = false
    var playing = false
    var elapsed = 0
    var permissionDenied = false
    var errorMessage = ""

    var clip: Data?
    var transcribing = false
    private var recognition: SFSpeechRecognitionTask?
    private var transcriptURL: URL?
    private var starting = false

    func transcribe(append: @escaping (String) -> Void) {
        guard let clip, !transcribing else { return }
        stopPlayback()
        errorMessage = ""
        guard let recognizer = SFSpeechRecognizer(locale: .current), recognizer.supportsOnDeviceRecognition else {
            errorMessage = "On-device transcription is unavailable. You can still save your recording."
            return
        }
        let url = FileManager.default.temporaryDirectory.appending(path: "\(UUID()).m4a")
        transcriptURL = url
        transcribing = true
        SFSpeechRecognizer.requestAuthorization { [weak self] status in
            Task { @MainActor [weak self] in
                guard let self, self.transcriptURL == url else { return }
                guard status == .authorized else {
                    self.errorMessage = "Allow speech recognition in Settings to transcribe."
                    self.cancelTranscription()
                    return
                }
                do {
                    try clip.write(to: url, options: [.atomic, .completeFileProtection])
                } catch {
                    self.errorMessage = "Couldn’t transcribe. You can still save your recording."
                    self.cancelTranscription()
                    return
                }
                let request = SFSpeechURLRecognitionRequest(url: url)
                request.requiresOnDeviceRecognition = true
                request.shouldReportPartialResults = false
                self.recognition = recognizer.recognitionTask(with: request) { [weak self] result, error in
                    guard result?.isFinal == true || error != nil else { return }
                    let transcript = result?.bestTranscription.formattedString
                    Task { @MainActor in
                        guard let self, self.transcriptURL == url else { return }
                        if let transcript, !transcript.isEmpty {
                            append(transcript)
                        } else {
                            self.errorMessage = "Couldn’t transcribe. You can still save your recording."
                        }
                        self.cancelTranscription()
                    }
                }
            }
        }
    }

    func cancelTranscription() {
        if let transcriptURL { try? FileManager.default.removeItem(at: transcriptURL) }
        transcriptURL = nil
        recognition?.cancel()
        recognition = nil
        transcribing = false
    }

    private var recorder: AVAudioRecorder?
    private static weak var currentPlayer: VoiceNoteController?
    private var player: AVAudioPlayer?
    private var recordingURL: URL?
    private var timerTask: Task<Void, Never>?

    func startRecording() async {
        guard !starting, !recording else { return }
        Self.currentPlayer?.stopPlayback()
        errorMessage = ""
        starting = true
        defer { starting = false }
        let granted = await AVAudioApplication.requestRecordPermission()
        guard starting, UIApplication.shared.applicationState != .background else { return }
        guard granted else {
            permissionDenied = true
            return
        }
        permissionDenied = false
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playAndRecord, mode: .default, options: [.defaultToSpeaker])
            try session.setActive(true)

            let url = FileManager.default.temporaryDirectory
                .appending(path: "capsule-\(UUID().uuidString).m4a")
            let settings: [String: Any] = [
                AVFormatIDKey: Int(kAudioFormatMPEG4AAC),
                AVSampleRateKey: 24_000,
                AVNumberOfChannelsKey: 1,
                AVEncoderAudioQualityKey: AVAudioQuality.medium.rawValue,
                AVEncoderBitRateKey: 48_000,
            ]
            recordingURL = url
            let rec = try AVAudioRecorder(url: url, settings: settings)
            rec.delegate = self
            guard rec.record(forDuration: Double(TimeCapsule.maxVoiceSeconds)) else {
                cleanup()
                errorMessage = "Couldn’t start recording."
                return
            }
            recorder = rec
            recording = true
            elapsed = 0
            timerTask?.cancel()
            timerTask = Task { [weak self] in
                while let self, self.recording, !Task.isCancelled {
                    try? await Task.sleep(for: .seconds(1))
                    guard !Task.isCancelled, self.recording else { break }
                    self.elapsed += 1
                    if self.elapsed >= TimeCapsule.maxVoiceSeconds {
                        _ = self.stopRecording()
                        break
                    }
                }
            }
        } catch {
            cleanup()
            errorMessage = "Couldn’t start recording."
        }
    }

    func stopRecording() -> (data: Data, seconds: Int)? {
        timerTask?.cancel()
        timerTask = nil
        let seconds = max(1, elapsed)
        recorder?.stop()
        recorder = nil
        recording = false
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        guard let url = recordingURL else { return nil }
        defer {
            try? FileManager.default.removeItem(at: url)
            recordingURL = nil
        }
        guard let data = try? Data(contentsOf: url), !data.isEmpty, data.count <= TimeCapsule.maxVoiceBytes else {
            errorMessage = "Voice note could not be saved."
            return nil
        }
        clip = data
        return (data, seconds)
    }

    func togglePlayback(data: Data) {
        if playing {
            stopPlayback()
            return
        }
        Self.currentPlayer?.stopPlayback()
        errorMessage = ""
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playback, mode: .spokenAudio)
            try session.setActive(true)
            let p = try AVAudioPlayer(data: data)
            p.delegate = self
            p.prepareToPlay()
            if p.play() {
                Self.currentPlayer = self
                player = p
                playing = true
            } else {
                errorMessage = "Couldn’t play recording."
            }
        } catch {
            errorMessage = "Couldn’t play recording."
        }
    }

    func stopPlayback() {
        if Self.currentPlayer === self { Self.currentPlayer = nil }
        player?.stop()
        player = nil
        playing = false
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    func cleanup() {
        starting = false
        cancelTranscription()
        timerTask?.cancel()
        timerTask = nil
        recorder?.stop()
        recorder = nil
        recording = false
        if player != nil || recordingURL != nil { stopPlayback() }
        if let url = recordingURL {
            try? FileManager.default.removeItem(at: url)
            recordingURL = nil
        }
    }

    nonisolated func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        Task { @MainActor in
            if self.player === player { self.stopPlayback() }
        }
    }

    nonisolated func audioRecorderDidFinishRecording(_ recorder: AVAudioRecorder, successfully flag: Bool) {
        Task { @MainActor in
            guard self.recorder === recorder else { return }
            if flag {
                _ = self.stopRecording()
            } else {
                self.cleanup()
                self.errorMessage = "Voice note could not be saved."
            }
        }
    }
}

struct TimeCapsulesView: View {
    @Environment(Journal.self) private var journal
    @State private var creating = false
    @State private var selected: TimeCapsule?

    var body: some View {
        let now = Date()
        let capsules = (journal.data.timeCapsules ?? []).sorted { $0.unlockDate < $1.unlockDate }
        let ready = capsules.filter { $0.openedAt == nil && $0.unlockDate <= now }
        let sealed = capsules.filter { !$0.isUnlocked(at: now) }
        let opened = capsules.filter { $0.openedAt != nil }.sorted { ($0.openedAt ?? $0.unlockDate) > ($1.openedAt ?? $1.unlockDate) }

        List {
            if capsules.isEmpty {
                Section {
                    VStack(alignment: .leading, spacing: 10) {
                        Text(L("Write to your future self"))
                            .font(.headline)
                        Text(L("Seal a letter, a photo or a short voice note for a date ahead. It stays private on this device until you open it."))
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                        Button {
                            creating = true
                        } label: {
                            Label(L("Create time capsule"), systemImage: "envelope.badge.fill")
                        }
                        .gardenProminentButton()
                        .padding(.top, 4)
                        .accessibilityIdentifier("createCapsuleButton")
                    }
                    .padding(.vertical, 6)
                }
            }

            if !ready.isEmpty {
                Section {
                    ForEach(ready) { capsule in
                        capsuleRow(capsule, badge: L("Ready to open"), accent: Color.berry)
                    }
                } header: {
                    Text(L("Ready to open")).font(.headline).foregroundStyle(Color.primary)
                }
            }

            if !sealed.isEmpty {
                Section {
                    ForEach(sealed) { capsule in
                        capsuleRow(
                            capsule,
                            badge: L("Opens") + " " + capsule.unlockDate.formatted(date: .abbreviated, time: .omitted),
                            accent: Color.fern)
                    }
                } header: {
                    Text(L("Sealed")).font(.headline).foregroundStyle(Color.primary)
                }
            }

            if !opened.isEmpty {
                Section {
                    ForEach(opened) { capsule in
                        capsuleRow(
                            capsule,
                            badge: L("Opened") + " "
                                + (capsule.openedAt ?? capsule.unlockDate).formatted(date: .abbreviated, time: .omitted),
                            accent: Color.secondary)
                    }
                } header: {
                    Text(L("Opened")).font(.headline).foregroundStyle(Color.primary)
                }
            }
        }
        .navigationTitle(L("Time capsules"))
        .toolbarTitleDisplayMode(.inlineLarge)
        .paperList()
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    creating = true
                } label: {
                    Label(L("Create time capsule"), systemImage: "plus")
                }
                .accessibilityIdentifier("addCapsule")
            }
        }
        .sheet(isPresented: $creating) {
            TimeCapsuleEditor()
        }
        .navigationDestination(item: $selected) { capsule in
            TimeCapsuleRevealView(capsule: capsule)
        }
    }

    private func capsuleRow(_ capsule: TimeCapsule, badge: String, accent: Color) -> some View {
        Button {
            selected = capsule
        } label: {
            HStack(spacing: 12) {
                Image(systemName: capsule.isUnlocked(at: Date()) ? "envelope.open.fill" : "lock.fill")
                    .font(.headline)
                    .foregroundStyle(accent)
                    .frame(width: 36, height: 36)
                    .background(accent.opacity(0.12), in: .circle)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 3) {
                    Text(capsule.title.isEmpty ? L("Time capsule") : capsule.title)
                        .font(.headline)
                        .foregroundStyle(Color.primary)
                    Text(badge)
                        .font(.subheadline)
                        .foregroundStyle(accent)
                }
                Spacer(minLength: 0)
                if capsule.photo != nil {
                    Image(systemName: "photo")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .accessibilityHidden(true)
                }
                if capsule.voiceNote != nil {
                    Image(systemName: "waveform")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .accessibilityHidden(true)
                }
            }
            .padding(.vertical, 4)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
    }
}

struct TimeCapsuleEditor: View {
    @Environment(Journal.self) private var journal
    @Environment(\.dismiss) private var dismiss
    @Environment(\.calendar) private var calendar

    @State private var title = ""
    @State private var letter = ""
    @State private var unlockDate: Date = Calendar.current.date(byAdding: .month, value: 3, to: Date()) ?? Date()
    @State private var goalID: UUID?
    @State private var picker: PhotosPickerItem?
    @State private var photo: Data?
    @State private var photoLoading = false
    @State private var photoError = false
    @State private var audio = VoiceNoteController()

    private var canSave: Bool {
        let hasTitle = !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        let hasContent =
            !letter.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || photo != nil || audio.clip != nil
        return !photoLoading && !audio.recording && hasTitle && hasContent
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField(L("Title"), text: $title)
                        .accessibilityIdentifier("capsuleTitle")
                    if !journal.data.goals.isEmpty {
                        Picker(L("Journey"), selection: $goalID) {
                            Text(L("All journeys")).tag(UUID?.none)
                            ForEach(journal.data.goals) { goal in
                                Text(goal.title).tag(Optional(goal.id))
                            }
                        }
                    }
                }

                Section {
                    DatePicker(
                        L("Open on"),
                        selection: $unlockDate,
                        in: (calendar.date(byAdding: .day, value: 1, to: Date()) ?? Date())...,
                        displayedComponents: .date)
                    HStack(spacing: 8) {
                        presetButton(L("1 month"), component: .month, value: 1)
                        presetButton(L("6 months"), component: .month, value: 6)
                        presetButton(L("1 year"), component: .year, value: 1)
                    }
                } header: {
                    Text(L("Unlock date")).font(.headline).foregroundStyle(Color.primary)
                }

                Section {
                    TextField(L("Write a letter to your future self"), text: $letter, axis: .vertical)
                        .lineLimit(5...12)
                        .accessibilityIdentifier("capsuleLetter")
                } header: {
                    Text(L("Letter")).font(.headline).foregroundStyle(Color.primary)
                }

                Section {
                    PhotosPicker(selection: $picker, matching: .images) {
                        Label(photo == nil ? L("Add photo") : L("Replace photo"), systemImage: "photo")
                    }
                    if photoLoading { ProgressView() }
                    if photoError { Text(L("Couldn’t load photo. Try a different image.")).foregroundStyle(Color.berry) }
                    if let photo {
                        KeepsakePhotoView(id: UUID(), data: photo, label: title)
                            .frame(maxHeight: 220)
                        Button(L("Remove photo"), role: .destructive) {
                            self.photo = nil
                            self.picker = nil
                        }
                    }
                } header: {
                    Text(L("Photo")).font(.headline).foregroundStyle(Color.primary)
                }

                Section {
                    if audio.recording {
                        HStack {
                            Label(
                                L("Recording") + " · " + formatSeconds(audio.elapsed),
                                systemImage: "record.circle"
                            )
                            .foregroundStyle(Color.berry)
                            Spacer()
                            Button(L("Stop")) {
                                _ = audio.stopRecording()
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(Color.berry)
                        }
                    } else if let voiceData = audio.clip {
                        HStack {
                            Button {
                                audio.togglePlayback(data: voiceData)
                            } label: {
                                Label(
                                    audio.playing
                                        ? L("Stop")
                                        : L("Play voice note") + " · " + formatSeconds(max(1, audio.elapsed)),
                                    systemImage: audio.playing ? "stop.fill" : "play.fill")
                            }
                            Spacer()
                            Button(L("Remove"), role: .destructive) {
                                audio.stopPlayback()
                                audio.clip = nil
                            }
                        }
                    } else {
                        Button {
                            Task { await audio.startRecording() }
                        } label: {
                            Label(L("Record voice note"), systemImage: "mic.fill")
                        }
                    }
                    if audio.permissionDenied {
                        Text(L("Microphone access is off. You can enable it in Settings to record a voice note."))
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                    if !audio.errorMessage.isEmpty {
                        Text(L(audio.errorMessage))
                            .font(.footnote)
                            .foregroundStyle(Color.berry)
                    }
                } header: {
                    Text(L("Voice recording")).font(.headline).foregroundStyle(Color.primary)
                } footer: {
                    Text(L("Up to two minutes, stored privately with your journal."))
                }
            }
            .paperList()
            .navigationTitle(L("New time capsule"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L("Cancel")) {
                        audio.cleanup()
                        dismiss()
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(L("Seal capsule")) {
                        let capsule = TimeCapsule(
                            createdAt: Date(),
                            unlockDate: calendar.startOfDay(for: unlockDate),
                            title: title.trimmingCharacters(in: .whitespacesAndNewlines),
                            letter: letter.trimmingCharacters(in: .whitespacesAndNewlines),
                            photo: photo,
                            voiceNote: audio.clip,
                            voiceDurationSeconds: audio.clip == nil ? nil : max(1, audio.elapsed),
                            goalID: goalID,
                            openedAt: nil)
                        journal.saveCapsule(capsule)
                        audio.cleanup()
                        dismiss()
                    }
                    .accessibilityIdentifier("sealCapsule")
                    .disabled(!canSave)
                }
            }
            .onDisappear { audio.cleanup() }
            .task(id: picker) {
                photoError = false
                photoLoading = picker != nil
                guard let picker else { return }
                defer { if !Task.isCancelled { photoLoading = false } }
                guard let bytes = try? await picker.loadTransferable(type: Data.self),
                    !Task.isCancelled, let image = UIImage(data: bytes),
                    let thumb = await image.byPreparingThumbnail(ofSize: .init(width: 1024, height: 1024)),
                    !Task.isCancelled, let jpeg = thumb.jpegData(compressionQuality: 0.78)
                else {
                    if !Task.isCancelled { photoError = true }
                    return
                }
                photo = jpeg
            }
        }
    }

    private func presetButton(_ label: String, component: Calendar.Component, value: Int) -> some View {
        Button(label) {
            if let next = calendar.date(byAdding: component, value: value, to: Date()) {
                unlockDate = next
            }
        }
        .buttonStyle(.bordered)
        .font(.subheadline)
    }

    private func formatSeconds(_ total: Int) -> String {
        String(format: "%d:%02d", total / 60, total % 60)
    }
}

struct TimeCapsuleRevealView: View {
    let capsule: TimeCapsule
    @Environment(Journal.self) private var journal
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduced
    @State private var confirmEarly = false
    @State private var confirmDelete = false
    @State private var audio = VoiceNoteController()

    private var liveCapsule: TimeCapsule {
        (journal.data.timeCapsules ?? []).first(where: { $0.id == capsule.id }) ?? capsule
    }

    var body: some View {
        let item = liveCapsule
        let unlocked = item.isUnlocked(at: Date())
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                if unlocked {
                    unlockedContent(item)
                } else {
                    sealedContent(item)
                }
            }
            .frame(maxWidth: 600, alignment: .leading)
            .padding(20)
            .frame(maxWidth: .infinity)
        }
        .paperNavBar()
        .navigationTitle(item.title.isEmpty ? L("Time capsule") : item.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .destructiveAction) {
                Button(role: .destructive) {
                    confirmDelete = true
                } label: {
                    Image(systemName: "trash")
                }
                .accessibilityLabel(L("Delete"))
            }
        }
        .confirmationDialog(
            L("Delete this time capsule?"), isPresented: $confirmDelete, titleVisibility: .visible
        ) {
            Button(L("Delete"), role: .destructive) {
                audio.cleanup()
                journal.deleteCapsule(item.id)
                dismiss()
            }
        }
        .confirmationDialog(
            L("Open this time capsule early?"), isPresented: $confirmEarly, titleVisibility: .visible
        ) {
            Button(L("Open now")) {
                var updated = item
                updated.openedAt = Date()
                journal.saveCapsule(updated)
            }
        }
        .onAppear {
            if item.openedAt == nil, item.unlockDate <= Date() {
                var updated = item
                updated.openedAt = Date()
                journal.saveCapsule(updated)
            }
        }
        .onDisappear { audio.cleanup() }
    }

    private func sealedContent(_ item: TimeCapsule) -> some View {
        VStack(spacing: 18) {
            Image(systemName: "lock.fill")
                .font(.system(size: 40))
                .foregroundStyle(Color.fern)
                .frame(width: 84, height: 84)
                .background(Color.fern.opacity(0.11), in: .circle)
                .accessibilityHidden(true)
            Text(L("Sealed until") + " " + item.unlockDate.formatted(date: .long, time: .omitted))
                .font(.title3.bold())
                .multilineTextAlignment(.center)
            Text(
                L("Created on") + " " + item.createdAt.formatted(date: .long, time: .omitted)
            )
            .font(.subheadline)
            .foregroundStyle(.secondary)
            Text(L("Your letter, photo and voice note stay sealed until this date."))
                .font(.body)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            Button(L("Open early")) {
                confirmEarly = true
            }
            .buttonStyle(.bordered)
            .padding(.top, 8)
            .accessibilityIdentifier("openCapsuleEarly")
        }
        .frame(maxWidth: .infinity)
        .padding(24)
        .panel()
    }

    private func unlockedContent(_ item: TimeCapsule) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 4) {
                Label(
                    L("Created on") + " " + item.createdAt.formatted(date: .long, time: .omitted),
                    systemImage: "envelope.open.fill"
                )
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Color.fern)
                if let opened = item.openedAt {
                    Text(L("Opened") + " " + opened.formatted(date: .long, time: .omitted))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            if !item.letter.isEmpty {
                Text(item.letter)
                    .font(.body)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(16)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .panel()
            }

            if let photo = item.photo {
                KeepsakePhotoView(id: item.id, data: photo, label: item.title)
            }

            if let voice = item.voiceNote {
                let secs = item.voiceDurationSeconds ?? 0
                Button {
                    audio.togglePlayback(data: voice)
                } label: {
                    HStack(spacing: 12) {
                        Image(systemName: audio.playing ? "stop.circle.fill" : "play.circle.fill")
                            .font(.title2)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(audio.playing ? L("Stop") : L("Play voice note"))
                                .font(.headline)
                            if secs > 0 {
                                Text(String(format: "%d:%02d", secs / 60, secs % 60))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        Spacer()
                    }
                    .padding(14)
                    .panel()
                }
                .buttonStyle(.plain)
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("unlockedCapsuleContent")
    }
}

struct MemoryRecording: View {
    let audio: VoiceNoteController
    @Binding var text: String
    @Environment(\.scenePhase) private var phase

    var body: some View {
        Section {
            if audio.recording {
                Button {
                    _ = audio.stopRecording()
                } label: {
                    Label(L("Stop") + String(format: " · %d:%02d", audio.elapsed / 60, audio.elapsed % 60),
                          systemImage: "stop.circle.fill")
                        .monospacedDigit().foregroundStyle(Color.berry)
                }
            } else if let clip = audio.clip {
                if audio.transcribing {
                    HStack {
                        ProgressView()
                        Button(L("Cancel")) { audio.cancelTranscription() }
                    }
                } else {
                    Button {
                        audio.togglePlayback(data: clip)
                    } label: {
                        Label(audio.playing ? L("Stop") : L("Play voice note"),
                              systemImage: audio.playing ? "stop.fill" : "play.fill")
                    }
                    Button {
                        audio.transcribe { result in
                            text += (text.isEmpty ? "" : "\n") + result
                        }
                    } label: {
                        Label(L("Transcribe on this iPhone"), systemImage: "text.quote")
                    }
                    Button(L("Remove recording"), role: .destructive) {
                        audio.stopPlayback()
                        audio.clip = nil
                        audio.errorMessage = ""
                    }
                }
            } else {
                Button {
                    Task { await audio.startRecording() }
                } label: {
                    HStack {
                        Image(systemName: "mic.fill").accessibilityHidden(true)
                        Text(L("Record voice note"))
                            .lineLimit(nil)
                            .fixedSize(horizontal: false, vertical: true)
                            .multilineTextAlignment(.leading)
                    }
                    .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                }
                .accessibilityIdentifier("recordMemory")
            }
            if audio.permissionDenied {
                Text(L("Microphone access is off. You can enable it in Settings to record a voice note."))
                    .font(.footnote)
            }
            if !audio.errorMessage.isEmpty {
                Text(L(audio.errorMessage)).foregroundStyle(Color.berry)
            }
        } footer: {
            Text(L("Up to two minutes, stored privately with your journal."))
        }
        .onChange(of: phase) { _, state in
            if state == .background {
                if audio.recording { _ = audio.stopRecording() }
                audio.cleanup()
            }
        }
    }
}

struct MemoryPlayback: View {
    let data: Data
    @State private var audio = VoiceNoteController()
    @Environment(\.scenePhase) private var phase

    var body: some View {
        Button {
            audio.togglePlayback(data: data)
        } label: {
            Label(audio.playing ? L("Stop") : L("Play voice note"),
                  systemImage: audio.playing ? "stop.circle.fill" : "play.circle.fill")
                .frame(minHeight: 44)
        }
        .buttonStyle(.borderless)
        .onDisappear { if audio.playing { audio.stopPlayback() } }
        .onChange(of: phase) { if phase != .active && audio.playing { audio.stopPlayback() } }
        if !audio.errorMessage.isEmpty { Text(L(audio.errorMessage)) }
    }
}
