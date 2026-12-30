import SwiftUI
import MessageUI

struct QuietSupport: View {
    @Environment(Journal.self) private var journal
    @Environment(\.dismiss) private var dismiss
    @State private var step = 0
    @AccessibilityFocusState private var focused: Bool

    var body: some View {
        let prompts = [
            L("Find one thing around you that feels familiar."),
            L("Notice its color or texture."),
            journal.data.ifThenPlans.first?.action ?? L("Think of one small thing that would help right now.")
        ]
        ScrollView {
            VStack(spacing: 32) {
                Image(systemName: "leaf").font(.largeTitle).foregroundStyle(.tint).accessibilityHidden(true)
                Text(prompts[step]).font(.title2.weight(.medium))
                    .multilineTextAlignment(.center).accessibilityFocused($focused)
                if step < prompts.count - 1 {
                    Button(L("Next step")) { step += 1; focused = true }
                        .gardenProminentButton().controlSize(.large)
                } else {
                    Button(L("Done")) { dismiss() }.gardenProminentButton().controlSize(.large)
                }
                if !journal.data.safeContacts.isEmpty {
                    NavigationLink {
                        List(journal.data.safeContacts) { PersonRow(contact: $0) }
                            .navigationTitle(L("Trusted people"))
                    } label: {
                        Text(L("Trusted people")).frame(minHeight: 44)
                    }
                }
                NavigationLink { Directory() } label: {
                    Text(L("Professional resources")).frame(minHeight: 44)
                }
            }.frame(maxWidth: .infinity).padding(32)
        }
        .navigationTitle(L("One step at a time")).navigationBarTitleDisplayMode(.inline)
    }
}

struct DraftButton: View {
    let contact: SafeContact
    @State private var editing = false

    var body: some View {
        Button(contact.messageDraft == nil ? L("Prepare a message") : L("Review message")) {
            editing = true
        }.buttonStyle(.borderless).frame(minHeight: 44)
            .sheet(isPresented: $editing) {
                DraftEditor(contact: contact, text: contact.messageDraft ?? L("Could you check in with me when you have a moment?"))
            }
    }
}

private struct DraftEditor: View {
    @Environment(Journal.self) private var journal
    @Environment(\.dismiss) private var dismiss
    let contact: SafeContact
    @State var text: String
    @State private var composing = false
    private var trimmed: String { text.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Text(contact.name).font(.headline)
                    Text(contact.phone)
                    TextField(L("Message"), text: $text, axis: .vertical).lineLimit(3...12)
                }
                Button(L("Save draft")) { save(trimmed) }.disabled(trimmed.isEmpty)
                if MFMessageComposeViewController.canSendText() {
                    Button(L("Review in Messages")) { composing = true }
                        .disabled(trimmed.isEmpty || SafeContact.dialableNumber(contact.phone).isEmpty)
                } else {
                    Text(L("Messaging is unavailable on this device. You can still save a draft."))
                }
                if contact.messageDraft != nil {
                    Button(L("Delete draft"), role: .destructive) { save(nil) }
                }
            }
            .navigationTitle(L("Prepare a message")).navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button(L("Close")) { dismiss() } } }
            .sheet(isPresented: $composing) {
                MessageComposer(number: SafeContact.dialableNumber(contact.phone), text: trimmed)
            }
        }
    }

    private func save(_ value: String?) {
        guard let index = journal.data.safeContacts.firstIndex(where: { $0.id == contact.id }) else { return }
        journal.data.safeContacts[index].messageDraft = value
        dismiss()
    }
}

private struct MessageComposer: UIViewControllerRepresentable {
    let number: String
    let text: String

    final class Coordinator: NSObject, MFMessageComposeViewControllerDelegate {
        func messageComposeViewController(_ controller: MFMessageComposeViewController, didFinishWith result: MessageComposeResult) {
            controller.dismiss(animated: true)
        }
    }

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIViewController(context: Context) -> MFMessageComposeViewController {
        let controller = MFMessageComposeViewController()
        controller.messageComposeDelegate = context.coordinator
        controller.recipients = [number]
        controller.body = text
        return controller
    }

    func updateUIViewController(_ controller: MFMessageComposeViewController, context: Context) {}
}

struct SupportNotes: View {
    @Environment(Journal.self) private var journal
    @State private var editing: SupportNote?

    var body: some View {
        List {
            notes(.difficultDate, heading: L("Difficult dates"), action: L("Plan for a date"))
            notes(.setback, heading: L("Setback reflections"), action: L("Reflect on a setback"))
        }
        .navigationTitle(L("Reflections and difficult dates")).navigationBarTitleDisplayMode(.inline)
        .sheet(item: $editing) { SupportNoteEditor(note: $0) }
    }

    private func notes(_ kind: SupportNote.Kind, heading: String, action: String) -> some View {
        let items = (journal.data.supportNotes ?? []).filter { $0.kind == kind }
            .sorted { kind == .setback ? $0.date > $1.date : $0.date < $1.date }
        return Section {
            Button(action, systemImage: "plus.circle") { editing = SupportNote(kind: kind) }
            ForEach(items) { item in
                Button { editing = item } label: {
                    VStack(alignment: .leading) {
                        Text(item.date, style: .date).font(.headline)
                        Text(item.subject).lineLimit(2)
                    }
                }.buttonStyle(.plain)
            }.onDelete { offsets in
                let ids = Set(offsets.map { items[$0].id })
                journal.data.supportNotes?.removeAll { ids.contains($0.id) }
            }
        } header: { Text(heading) } footer: {
            Text(kind == .setback ? L("Reflections leave your recovery dates unchanged.") : L("These plans stay in your journal. No reminders are scheduled."))
        }
    }
}

private struct SupportNoteEditor: View {
    @Environment(Journal.self) private var journal
    @Environment(\.dismiss) private var dismiss
    @State var note: SupportNote
    private var setback: Bool { note.kind == .setback }

    var body: some View {
        NavigationStack {
            Form {
                if setback {
                    DatePicker(L("Date"), selection: $note.date, in: ...Date.now, displayedComponents: .date)
                } else {
                    DatePicker(L("Date"), selection: $note.date, displayedComponents: .date)
                }
                Section {
                    TextField(setback ? L("What happened?") : L("What’s coming up?"), text: $note.subject, axis: .vertical)
                        .lineLimit(2...8)
                    TextField(setback ? L("What could help next time?") : L("How can I prepare?"), text: $note.response, axis: .vertical)
                        .lineLimit(3...12)
                }
            }
            .navigationTitle(setback ? L("Reflect on a setback") : L("Plan for a date"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(L("Cancel")) { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(L("Save")) {
                        var items = journal.data.supportNotes ?? []
                        items.removeAll { $0.id == note.id }
                        items.insert(note, at: 0)
                        journal.data.supportNotes = items
                        dismiss()
                    }.disabled(note.subject.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
    }
}
