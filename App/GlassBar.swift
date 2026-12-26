import SwiftUI

/// Dolny pasek kart z prawdziwego Liquid Glass. Strona pod spodem przesuwa się pod szkłem.
struct GlassBar: View {
    @ObservedObject var web: WebModel
    @Namespace private var space

    private static let tabs: [(id: String, title: String, icon: String)] = [
        ("dzis", "Dziś", "house"),
        ("tren", "Trening", "dumbbell"),
        ("naw", "Nawyki", "checkmark.circle"),
        ("post", "Postępy", "chart.bar"),
        ("prof", "Profil", "person"),
    ]

    var body: some View {
        if #available(iOS 26.0, *) {
            row.glassEffect(.regular.interactive(), in: .capsule)
        } else {
            row.background(.ultraThinMaterial, in: Capsule())
        }
    }

    private var row: some View {
        HStack(spacing: 0) {
            ForEach(Self.tabs, id: \.id) { tab in
                let selected = web.tab == tab.id
                Button { web.select(tab.id) } label: {
                    VStack(spacing: 3) {
                        Image(systemName: tab.icon)
                            .symbolVariant(selected ? .fill : .none)
                            .font(.system(size: 20, weight: .semibold))
                            .frame(height: 24)
                        Text(tab.title).font(.system(size: 11, weight: .semibold))
                    }
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity, minHeight: 54)
                    .background {
                        if selected {
                            Capsule().fill(.white.opacity(0.2)).matchedGeometryEffect(id: "wybrana", in: space)
                        }
                    }
                    .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
        .padding(4)
    }
}
