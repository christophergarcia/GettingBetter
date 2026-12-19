import SwiftUI

struct PlanView: View {
    var store: ProgressStore
    var onStartTechnique: (TechniqueKind) -> Void

    @State private var newReason = ""
    @State private var newCue = ""
    @State private var newAction = ""
    @State private var newWarning = ""
    @State private var showAddContact = false

    var body: some View {
        ZStack {
            AmbientBackdrop(
                primary: Color(hex: 0xD0BFFF),
                secondary: Color(hex: 0xFFE8CC),
                accent: Color(hex: 0xB2F2BB),
                intensity: 0.65
            )

            ScrollView(showsIndicators: false) {
                VStack(spacing: 16) {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Coping Plan")
                                .playfulFont(26, .heavy)
                                .foregroundStyle(PlayfulTheme.ink)
                            Text("Stanley-Brown · DBT · Implementation intentions")
                                .playfulFont(12, .semibold)
                                .foregroundStyle(PlayfulTheme.mutedInk)
                        }
                        Spacer()
                    }

                    // Crisis Support Card (always visible)
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(spacing: 8) {
                            Image(systemName: "phone.circle.fill")
                                .font(.system(size: 20))
                                .foregroundStyle(Color(hex: 0x099268))
                            Text("Free 24/7 Real-Human Support")
                                .playfulFont(15, .heavy)
                                .foregroundStyle(PlayfulTheme.ink)
                        }
                        Text("**988** Suicide & Crisis Lifeline (call/text) · Text **HOME** to **741741** (Crisis Text Line) · **1-800-662-4357** (SAMHSA National Helpline, free & confidential)")
                            .playfulFont(12.5, .medium)
                            .foregroundStyle(PlayfulTheme.mutedInk)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(16)
                    .tactileCard(tint: Color(hex: 0xE6FCF5), radius: 22)

                    // Reasons Why
                    VStack(alignment: .leading, spacing: 10) {
                        Text("My Reasons Why")
                            .playfulFont(18, .heavy)
                            .foregroundStyle(PlayfulTheme.ink)

                        ForEach(Array(store.reasonsWhy.enumerated()), id: \.offset) { idx, reason in
                            HStack(spacing: 10) {
                                Image(systemName: "heart.fill")
                                    .foregroundStyle(PlayfulTheme.coralSOS)
                                Text(reason)
                                    .playfulFont(14, .semibold)
                                    .foregroundStyle(PlayfulTheme.ink)
                                Spacer()
                                Button {
                                    store.reasonsWhy.remove(at: idx)
                                } label: {
                                    Image(systemName: "minus.circle.fill")
                                        .foregroundStyle(PlayfulTheme.mutedInk.opacity(0.45))
                                }
                            }
                            .padding(12)
                            .tactileCard(radius: 16)
                        }

                        HStack(spacing: 8) {
                            TextField("Add a reason worth staying steady…", text: $newReason)
                                .playfulFont(13.5, .medium)
                                .padding(10)
                                .background(RoundedRectangle(cornerRadius: 14).fill(.white))
                            Button {
                                let clean = newReason.trimmingCharacters(in: .whitespacesAndNewlines)
                                guard !clean.isEmpty else { return }
                                store.reasonsWhy.append(clean)
                                newReason = ""
                                store.calmDrops += 1
                                SoundManager.shared.playPop(step: 2, soundEnabled: store.soundEnabled, hapticsEnabled: store.hapticsEnabled)
                            } label: {
                                Image(systemName: "plus.circle.fill")
                                    .font(.system(size: 30))
                                    .foregroundStyle(Color(hex: 0xFF6B8A))
                            }
                        }
                    }

                    // If-Then Implementation Intentions
                    VStack(alignment: .leading, spacing: 10) {
                        Text("If–Then Plans")
                            .playfulFont(18, .heavy)
                            .foregroundStyle(PlayfulTheme.ink)
                        Text("Pre-deciding what you'll do when a trigger shows up makes follow-through much easier.")
                            .playfulFont(12.5, .medium)
                            .foregroundStyle(PlayfulTheme.mutedInk)

                        ForEach(store.ifThenPlans) { plan in
                            VStack(alignment: .leading, spacing: 8) {
                                Text("**If** \(plan.cue), **then** I will \(plan.action).")
                                    .playfulFont(14, .medium)
                                    .foregroundStyle(PlayfulTheme.ink)
                                HStack {
                                    Button {
                                        store.incrementPlanUsed(id: plan.id)
                                        SoundManager.shared.playPop(step: 5, soundEnabled: store.soundEnabled, hapticsEnabled: store.hapticsEnabled)
                                    } label: {
                                        Label("I used this! (+2 drops)", systemImage: "checkmark.circle.fill")
                                            .playfulFont(12, .heavy)
                                            .foregroundStyle(.white)
                                            .padding(.horizontal, 12)
                                            .padding(.vertical, 6)
                                            .background(Capsule().fill(Color(hex: 0x2EC4B6)))
                                    }
                                    Spacer()
                                    if plan.timesUsed > 0 {
                                        Text("Used ×\(plan.timesUsed)")
                                            .playfulFont(11, .heavy)
                                            .foregroundStyle(Color(hex: 0x099268))
                                    }
                                }
                            }
                            .padding(14)
                            .tactileCard(radius: 18)
                        }

                        VStack(spacing: 8) {
                            TextField("If… (e.g., I feel lonely after 9 PM)", text: $newCue)
                                .playfulFont(13, .medium)
                                .padding(10)
                                .background(RoundedRectangle(cornerRadius: 12).fill(.white))
                            HStack(spacing: 8) {
                                TextField("Then I will…", text: $newAction)
                                    .playfulFont(13, .medium)
                                    .padding(10)
                                    .background(RoundedRectangle(cornerRadius: 12).fill(.white))
                                Button {
                                    let c = newCue.trimmingCharacters(in: .whitespacesAndNewlines)
                                    let a = newAction.trimmingCharacters(in: .whitespacesAndNewlines)
                                    guard !c.isEmpty && !a.isEmpty else { return }
                                    store.ifThenPlans.append(IfThenPlan(cue: c, action: a))
                                    newCue = ""
                                    newAction = ""
                                    store.calmDrops += 1
                                } label: {
                                    Text("Add")
                                        .playfulFont(13, .heavy)
                                        .foregroundStyle(.white)
                                        .padding(.horizontal, 14)
                                        .padding(.vertical, 10)
                                        .background(Capsule().fill(Color(hex: 0x9775FA)))
                                }
                            }
                        }
                        .padding(12)
                        .tactileCard(tint: Color(hex: 0xF3F0FF), radius: 18)
                    }

                    // Safe People
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Text("Safe People")
                                .playfulFont(18, .heavy)
                                .foregroundStyle(PlayfulTheme.ink)
                            Spacer()
                            Button { showAddContact = true } label: {
                                Label("Add", systemImage: "plus")
                                    .playfulFont(13, .heavy)
                                    .foregroundStyle(Color(hex: 0x5F3DC4))
                            }
                        }

                        if store.safeContacts.isEmpty {
                            Text("Add a trusted friend, family member, sponsor, or counselor to reach out with one tap.")
                                .playfulFont(13, .medium)
                                .foregroundStyle(PlayfulTheme.mutedInk)
                                .padding(14)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .tactileCard(radius: 18)
                        } else {
                            ForEach(store.safeContacts) { contact in
                                HStack(spacing: 12) {
                                    Image(systemName: "person.circle.fill")
                                        .font(.system(size: 32))
                                        .foregroundStyle(Color(hex: 0x9775FA))
                                    VStack(alignment: .leading, spacing: 1) {
                                        Text(contact.name)
                                            .playfulFont(15, .heavy)
                                            .foregroundStyle(PlayfulTheme.ink)
                                        Text(contact.relation.isEmpty ? contact.phone : "\(contact.relation) · \(contact.phone)")
                                            .playfulFont(12, .medium)
                                            .foregroundStyle(PlayfulTheme.mutedInk)
                                    }
                                    Spacer()
                                    if let callURL = URL(string: "tel://\(contact.phone.filter { $0.isNumber || $0 == "+" })") {
                                        Link(destination: callURL) {
                                            Image(systemName: "phone.fill")
                                                .foregroundStyle(.white)
                                                .frame(width: 34, height: 34)
                                                .background(Circle().fill(Color(hex: 0x2EC4B6)))
                                        }
                                    }
                                    if let smsURL = URL(string: "sms://\(contact.phone.filter { $0.isNumber || $0 == "+" })") {
                                        Link(destination: smsURL) {
                                            Image(systemName: "message.fill")
                                                .foregroundStyle(.white)
                                                .frame(width: 34, height: 34)
                                                .background(Circle().fill(Color(hex: 0x339AF0)))
                                        }
                                    }
                                }
                                .padding(12)
                                .tactileCard(radius: 18)
                            }
                        }
                    }

                    // Evidence-based Coping Deck
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Evidence-Based Coping Deck")
                            .playfulFont(18, .heavy)
                            .foregroundStyle(PlayfulTheme.ink)

                        ForEach(CopingTip.library) { tip in
                            VStack(alignment: .leading, spacing: 8) {
                                HStack(spacing: 10) {
                                    Image(systemName: tip.icon)
                                        .font(.system(size: 16, weight: .bold))
                                        .foregroundStyle(.white)
                                        .frame(width: 34, height: 34)
                                        .background(Circle().fill(tip.color))
                                    VStack(alignment: .leading, spacing: 1) {
                                        Text(tip.framework)
                                            .playfulFont(10.5, .heavy)
                                            .foregroundStyle(tip.color)
                                        Text(tip.title)
                                            .playfulFont(15, .heavy)
                                            .foregroundStyle(PlayfulTheme.ink)
                                    }
                                    Spacer()
                                    if let tech = tip.linkedTechnique {
                                        Button("Try") { onStartTechnique(tech) }
                                            .playfulFont(12, .heavy)
                                            .foregroundStyle(.white)
                                            .padding(.horizontal, 12)
                                            .padding(.vertical, 6)
                                            .background(Capsule().fill(tip.color))
                                    }
                                }
                                Text(tip.body)
                                    .playfulFont(13, .medium)
                                    .foregroundStyle(PlayfulTheme.mutedInk)
                            }
                            .padding(14)
                            .tactileCard(radius: 20)
                        }
                    }

                    // Early warning signs
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Early Warning Signs")
                            .playfulFont(18, .heavy)
                            .foregroundStyle(PlayfulTheme.ink)
                        ForEach(Array(store.warningSigns.enumerated()), id: \.offset) { idx, sign in
                            HStack {
                                Image(systemName: "exclamationmark.triangle.fill")
                                    .foregroundStyle(Color(hex: 0xFAB005))
                                Text(sign)
                                    .playfulFont(13.5, .medium)
                                    .foregroundStyle(PlayfulTheme.ink)
                                Spacer()
                                Button {
                                    store.warningSigns.remove(at: idx)
                                } label: {
                                    Image(systemName: "minus.circle.fill")
                                        .foregroundStyle(PlayfulTheme.mutedInk.opacity(0.45))
                                }
                            }
                            .padding(12)
                            .tactileCard(radius: 16)
                        }
                        HStack(spacing: 8) {
                            TextField("Add an early cue you notice…", text: $newWarning)
                                .playfulFont(13.5, .medium)
                                .padding(10)
                                .background(RoundedRectangle(cornerRadius: 14).fill(.white))
                            Button {
                                let clean = newWarning.trimmingCharacters(in: .whitespacesAndNewlines)
                                guard !clean.isEmpty else { return }
                                store.warningSigns.append(clean)
                                newWarning = ""
                            } label: {
                                Image(systemName: "plus.circle.fill")
                                    .font(.system(size: 30))
                                    .foregroundStyle(Color(hex: 0xFAB005))
                            }
                        }
                    }
                }
                .padding(.horizontal, 18)
                .padding(.top, 10)
                .padding(.bottom, 26)
                .frame(maxWidth: 820)
                .frame(maxWidth: .infinity)
            }
        }
        .sheet(isPresented: $showAddContact) {
            AddContactSheet(store: store)
                .presentationDetents([.medium])
                .presentationCornerRadius(28)
        }
    }
}

struct AddContactSheet: View {
    var store: ProgressStore
    @Environment(\.dismiss) private var dismiss

    @State private var name = ""
    @State private var relation = ""
    @State private var phone = ""

    var body: some View {
        NavigationStack {
            Form {
                TextField("Name", text: $name)
                TextField("Relationship (Friend, Sponsor, Therapist…)", text: $relation)
                TextField("Phone number", text: $phone)
                    .keyboardType(.phonePad)
            }
            .navigationTitle("Add Safe Person")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        let cleanName = name.trimmingCharacters(in: .whitespacesAndNewlines)
                        guard !cleanName.isEmpty else { return }
                        store.safeContacts.append(SafeContact(name: cleanName, relation: relation, phone: phone))
                        dismiss()
                    }
                }
            }
        }
    }
}
