import SwiftUI

struct MyPlan: View {
    @Environment(Journal.self) private var journal
    @State private var editing: Keepsake?
    @State private var reason = ""
    @State private var sign = ""
    @State private var contact = SafeContact(name: "", relation: "", phone: "")
    @State private var plan = IfThenPlan(cue: "", action: "")
    var body: some View {
        List {
            NavigationLink(L("Professional resources")) { Directory() }
            Section(L("What matters to me")) {
                ForEach(journal.data.keepsakes) { item in
                    Button {
                        editing = item
                    } label: {
                        KeepsakeDetail(item: item)
                    }.buttonStyle(.plain)
                }
                Button(L("Add a keepsake")) { editing = Keepsake() }
                ForEach(journal.data.reasonsWhy.indices, id: \.self) { i in Text(journal.data.reasonsWhy[i]) }
                    .onDelete { journal.data.reasonsWhy.remove(atOffsets: $0) }
                TextField(L("A reason to keep going"), text: $reason)
                Button(L("Add reason")) {
                    journal.data.reasonsWhy.append(reason)
                    reason = ""
                }.disabled(reason.isEmpty)
            }
            Section(L("Early signs")) {
                ForEach(journal.data.warningSigns.indices, id: \.self) { i in Text(journal.data.warningSigns[i]) }
                    .onDelete { journal.data.warningSigns.remove(atOffsets: $0) }
                TextField(L("What I notice"), text: $sign)
                Button(L("Add sign")) {
                    journal.data.warningSigns.append(sign)
                    sign = ""
                }.disabled(sign.isEmpty)
            }
            Section(L("Coping plans")) {
                ForEach(journal.data.ifThenPlans) { item in
                    VStack(alignment: .leading) {
                        Text(item.cue).font(.headline)
                        Text(item.action)
                    }
                }.onDelete { journal.data.ifThenPlans.remove(atOffsets: $0) }
                TextField(L("When this happens"), text: $plan.cue)
                TextField(L("I can try"), text: $plan.action)
                Button(L("Add plan")) {
                    journal.data.ifThenPlans.append(plan)
                    plan = IfThenPlan(cue: "", action: "")
                }.disabled(plan.cue.isEmpty || plan.action.isEmpty)
            }
            Section(L("Trusted people")) {
                ForEach(journal.data.safeContacts) { PersonRow(contact: $0) }
                    .onDelete { journal.data.safeContacts.remove(atOffsets: $0) }
                TextField(L("Name"), text: $contact.name)
                TextField(L("Relationship"), text: $contact.relation)
                TextField(L("Phone"), text: $contact.phone).keyboardType(.phonePad)
                Button(L("Add contact")) {
                    journal.data.safeContacts.append(contact)
                    contact = SafeContact(name: "", relation: "", phone: "")
                }.disabled(contact.name.isEmpty || contact.phone.filter(\.isNumber).isEmpty)
            }
        }.navigationTitle(L("My Plan"))
            .sheet(item: $editing) { KeepsakeEditor(item: $0) }
    }
}

struct PersonRow: View {
    let contact: SafeContact
    var body: some View {
        let number = contact.phone.filter { $0.isNumber || $0 == "+" }
        VStack(alignment: .leading) {
            Text(contact.name).font(.headline)
            Text(contact.relation + " " + contact.phone)
            HStack(spacing: 30) {
                if let url = URL(string: "tel:" + number) { Link(L("Call"), destination: url) }
                if let url = URL(string: "sms:" + number) { Link(L("Text"), destination: url) }
            }.buttonStyle(.borderless).frame(minHeight: 44)
        }
    }
}
