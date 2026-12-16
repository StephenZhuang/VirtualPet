import SwiftUI

struct ArchiveView: View {
    let store: GameStore

    var body: some View {
        NavigationStack {
            Text("档案")
                .foregroundStyle(.secondary)
                .navigationTitle("档案")
        }
    }
}

#Preview {
    ArchiveView(store: .preview())
}
