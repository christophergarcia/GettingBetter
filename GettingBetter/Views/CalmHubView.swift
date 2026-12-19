import SwiftUI

struct Tools: View {
    @State private var relax = false
    var body: some View {
        List {
            Button { relax = true } label: { Label(L("Relax in the garden"),systemImage:"leaf.fill") }
        }.navigationTitle(L("Tools"))
            .fullScreenCover(isPresented:$relax) { Relax() }
    }
}
