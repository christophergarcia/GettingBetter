import SwiftUI

struct MyPlan: View {
    @Environment(Journal.self) private var journal
    @State private var editing: Keepsake?
    @State private var reason = ""
    @State private var sign = ""
    @State private var contact = SafeContact(name: "", relation: "", phone: "")
    @State private var plan = IfThenPlan(cue: "", action: "")
    var body: some View {
        // Render and delete against the same list snapshot, including during swipe animations.
        let data = journal.data
        List {
            NavigationLink {
                Directory()
            } label: {
                Label(L("Professional resources"), systemImage: "cross.case.fill")
                    .font(.headline).frame(minHeight: 44)
            }
            Section {
                ForEach(data.keepsakes) { item in
                    Button {
                        editing = item
                    } label: {
                        KeepsakeDetail(item: item)
                    }.buttonStyle(.plain)
                }
                Button(L("Add a keepsake"), systemImage: "heart.circle.fill") { editing = Keepsake() }
                ForEach(data.reasonsWhy.indices, id: \.self) { index in Text(data.reasonsWhy[index]) }
                    .onDelete { remove($0, from: data.reasonsWhy, at: \.reasonsWhy) }
                TextField(L("A reason to keep going"), text: $reason)
                Button(L("Add reason"), systemImage: "plus.circle.fill") {
                    journal.data.reasonsWhy.append(reason.trimmingCharacters(in: .whitespacesAndNewlines))
                    reason = ""
                }.disabled(reason.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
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
        .sheet(item: $editing) { KeepsakeEditor(item: $0) }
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
