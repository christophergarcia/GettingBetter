import SwiftUI

struct MyPlan: View {
    @Environment(Journal.self) private var journal
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var type
    @State private var editing: Keepsake?
    @State private var reason = ""
    @State private var savedReasonCount = 0
    @State private var highlightedReasonIndex: Int?
    @State private var showReasonSaved = false
    @State private var reasonFeedbackTask: Task<Void, Never>?
    @FocusState private var reasonFocused: Bool
    @State private var sign = ""
    @State private var contact = SafeContact(name: "", relation: "", phone: "")
    @State private var plan = IfThenPlan(cue: "", action: "")

    private var quiet: Bool { reduceMotion || journal.data.quiet }
    private var trimmedReason: String { reason.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        // Render and delete against the same list snapshot, including during swipe animations.
        let data = journal.data
        List {
            NavigationLink {
                Directory()
            } label: {
                HStack {
                    Image(systemName: "cross.case.fill").foregroundStyle(.tint).accessibilityHidden(true)
                    Text(L("Professional resources")).lineLimit(nil).fixedSize(horizontal: false, vertical: true)
                }.font(.headline).frame(minHeight: 44)
            }
            Section {
                NavigationLink { SupportNotes() } label: {
                    HStack {
                        Image(systemName: "calendar").accessibilityHidden(true)
                        Text(L("Reflections and difficult dates")).fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            Section {
                ForEach(data.keepsakes) { item in
                    Button {
                        editing = item
                    } label: {
                        KeepsakeDetail(item: item)
                            .contentShape(Rectangle())
                            .lineLimit(nil).fixedSize(horizontal: false, vertical: true)
                    }.buttonStyle(.plain)
                        .accessibilityLabel(item.name)
                        .accessibilityValue(item.note)
                }
                Button(L("Add a keepsake"), systemImage: "heart.circle.fill") { editing = Keepsake() }
                ForEach(data.reasonsWhy.indices, id: \.self) { index in
                    reasonRow(data.reasonsWhy[index], isNew: highlightedReasonIndex == index)
                }
                .onDelete {
                    highlightedReasonIndex = nil
                    remove($0, from: data.reasonsWhy, at: \.reasonsWhy)
                }
                reasonComposer
            } header: {
                Text(L("What matters to me")).font(.headline).foregroundStyle(Color.primary)
            }
            Section {
                ForEach(data.warningSigns.indices, id: \.self) { index in Text(data.warningSigns[index]) }
                    .onDelete { remove($0, from: data.warningSigns, at: \.warningSigns) }
                TextField(L("What I notice"), text: $sign)
                Button(L("Add sign"), systemImage: "plus.circle.fill") {
                    journal.data.warningSigns.append(sign.trimmingCharacters(in: .whitespacesAndNewlines))
                    sign = ""
                }.disabled(sign.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            } header: {
                Text(L("Early signs")).font(.headline).foregroundStyle(Color.primary)
            }
            Section {
                ForEach(data.ifThenPlans) { item in
                    VStack(alignment: .leading) {
                        Text(item.cue).font(.headline)
                        Text(item.action)
                    }
                }.onDelete { remove($0, from: data.ifThenPlans, at: \.ifThenPlans) }
                TextField(L("When this happens"), text: $plan.cue)
                TextField(L("I can try"), text: $plan.action)
                Button(L("Add plan"), systemImage: "plus.circle.fill") {
                    let trimmed = IfThenPlan(
                        cue: plan.cue.trimmingCharacters(in: .whitespacesAndNewlines),
                        action: plan.action.trimmingCharacters(in: .whitespacesAndNewlines))
                    journal.data.ifThenPlans.append(trimmed)
                    plan = IfThenPlan(cue: "", action: "")
                }.disabled(plan.cue.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || plan.action.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            } header: {
                Text(L("Coping plans")).font(.headline).foregroundStyle(Color.primary)
            }
            Section {
                ForEach(data.safeContacts) { PersonRow(contact: $0) }
                    .onDelete { remove($0, from: data.safeContacts, at: \.safeContacts) }
                TextField(L("Name"), text: $contact.name)
                TextField(L("Relationship"), text: $contact.relation)
                TextField(L("Phone"), text: $contact.phone).keyboardType(.phonePad)
                Button(L("Add contact"), systemImage: "plus.circle.fill") {
                    let trimmed = SafeContact(
                        name: contact.name.trimmingCharacters(in: .whitespacesAndNewlines),
                        relation: contact.relation.trimmingCharacters(in: .whitespacesAndNewlines),
                        phone: contact.phone.trimmingCharacters(in: .whitespacesAndNewlines))
                    journal.data.safeContacts.append(trimmed)
                    contact = SafeContact(name: "", relation: "", phone: "")
                }.disabled(
                    contact.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                        || SafeContact.dialableNumber(contact.phone).isEmpty)
            } header: {
                Text(L("Trusted people")).font(.headline).foregroundStyle(Color.primary)
            }
        }
        .scrollDismissesKeyboard(.interactively)
        .navigationTitle(L("My Plan"))
        .toolbarTitleDisplayMode(.inlineLarge)
        .contentMargins(.top, 8, for: .scrollContent)
        .paperList()
        .sensoryFeedback(.success, trigger: savedReasonCount) { _, _ in
            journal.data.hapticsEnabled
        }
        .onDisappear { reasonFeedbackTask?.cancel() }
        .sheet(item: $editing) { KeepsakeEditor(item: $0) }
    }

    private func reasonRow(_ text: String, isNew: Bool) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: isNew ? "checkmark.circle.fill" : "sparkle")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(isNew ? Color.fern : Color.fern.opacity(0.75))
                .padding(.top, 2)
                .accessibilityHidden(true)
            Text(text)
                .fixedSize(horizontal: false, vertical: true)
            if isNew {
                Spacer(minLength: 6)
                Text(L("Saved"))
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Color.fern)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Color.fern.opacity(0.14), in: .capsule)
                    .transition(.opacity)
            }
        }
        .padding(.vertical, 2)
        .listRowBackground(isNew ? Color.fern.opacity(0.12) : nil)
        .animation(quiet ? nil : .easeInOut(duration: 0.3), value: isNew)
    }

    private var reasonComposer: some View {
        let actionLayout = type.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 10))
            : AnyLayout(HStackLayout(spacing: 12))
        return VStack(alignment: .leading, spacing: 10) {
            Text(L("A reason to keep going"))
                .font(.subheadline.weight(.medium))
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityHidden(true)
            TextField("", text: $reason)
                .accessibilityLabel(L("A reason to keep going"))
                .focused($reasonFocused)
                .submitLabel(.done)
                .onSubmit { saveReason() }
                .roundedInput()

            actionLayout {
                if showReasonSaved {
                    Label(L("Saved to your plan"), systemImage: "checkmark.circle.fill")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(Color.fern)
                        .transition(.opacity)
                }
                if !type.isAccessibilitySize { Spacer(minLength: 0) }
                Button {
                    saveReason()
                } label: {
                    Label(L("Add reason"), systemImage: "plus.circle.fill")
                        .font(.subheadline.weight(.semibold))
                        .frame(maxWidth: type.isAccessibilitySize ? .infinity : nil, minHeight: 28)
                }
                .buttonStyle(.bordered)
                .controlSize(.large)
                .disabled(trimmedReason.isEmpty)
            }
            .animation(quiet ? nil : .easeInOut(duration: 0.25), value: showReasonSaved)
        }
        .padding(.vertical, 4)
    }

    private func saveReason() {
        let trimmed = trimmedReason
        guard !trimmed.isEmpty else { return }
        let newIndex = journal.data.reasonsWhy.count
        let performSave = {
            journal.data.reasonsWhy.append(trimmed)
            reason = ""
            highlightedReasonIndex = newIndex
            showReasonSaved = true
        }
        if quiet {
            performSave()
        } else {
            withAnimation(.snappy(duration: 0.3)) { performSave() }
        }
        reasonFocused = false
        savedReasonCount += 1
        AccessibilityNotification.Announcement(L("Saved to your plan")).post()
        reasonFeedbackTask?.cancel()
        reasonFeedbackTask = Task {
            try? await Task.sleep(for: .seconds(2.4))
            guard !Task.isCancelled else { return }
            if quiet {
                highlightedReasonIndex = nil
                showReasonSaved = false
            } else {
                withAnimation(.easeOut(duration: 0.35)) {
                    highlightedReasonIndex = nil
                    showReasonSaved = false
                }
            }
        }
    }

    private func remove<Element: Equatable>(
        _ rows: IndexSet, from displayed: [Element], at key: WritableKeyPath<Archive, [Element]>
    ) {
        guard journal.data[keyPath: key] == displayed, rows.allSatisfy(displayed.indices.contains) else { return }
        journal.data[keyPath: key].remove(atOffsets: rows)
    }
}

struct PersonRow: View {
    let contact: SafeContact
    var body: some View {
        let subtitle = [contact.relation, contact.phone]
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
            .joined(separator: " ")
        VStack(alignment: .leading) {
            Text(contact.name).font(.headline)
            if !subtitle.isEmpty { Text(subtitle) }
            DraftButton(contact: contact)
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 30) { actions }.fixedSize(horizontal: true, vertical: false)
                VStack(alignment: .leading, spacing: 8) { actions }
            }.buttonStyle(.borderless)
        }
    }

    @ViewBuilder private var actions: some View {
        let number = SafeContact.dialableNumber(contact.phone)
        if !number.isEmpty, let phone = URL(string: "tel:" + number), let sms = URL(string: "sms:" + number) {
            Link(destination: phone) { Text(L("Call")).frame(minWidth: 44, minHeight: 44) }
            Link(destination: sms) { Text(L("Text")).frame(minWidth: 44, minHeight: 44) }
        }
    }
}
