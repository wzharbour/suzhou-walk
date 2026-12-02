import SwiftUI

struct EncounterView: View {
    let encounter: Encounter
    let placeName: String
    @EnvironmentObject private var journal: WalkJournal

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Label("\(encounter.period.rawValue) · \(placeName)", systemImage: "mappin.and.ellipse")
                    .font(.subheadline).foregroundStyle(.secondary)
                Text("情境创作").font(.headline).foregroundStyle(.teal)
                Text(encounter.scene).font(.system(.title3, design: .serif)).lineSpacing(6)
                if let chosen = encounter.choices.first(where: { $0.id == journal.encounterChoices[encounter.id] }) {
                    Divider()
                    Label(chosen.label, systemImage: "pencil.line").font(.headline)
                    Text(chosen.outcome).lineSpacing(4)
                    Text("已收入本机访古手记").font(.footnote).foregroundStyle(.secondary)
                } else {
                    Text(encounter.prompt).font(.headline)
                    ForEach(encounter.choices) { choice in
                        Button { journal.finish(encounter, choice: choice) } label: {
                            Text(choice.label).frame(maxWidth: .infinity).padding(.vertical, 4)
                        }
                        .buttonStyle(.bordered)
                    }
                }
                Divider()
                Label("史料依据", systemImage: "book").font(.headline)
                Text(encounter.historicalNote).lineSpacing(4)
                Link("阅读原文出处", destination: encounter.source)
            }.padding()
        }
        .navigationTitle(encounter.title).navigationBarTitleDisplayMode(.inline)
    }
}
