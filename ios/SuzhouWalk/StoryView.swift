import SwiftUI

struct StoryView: View {
    let place: Place
    @Binding var period: VisitPeriod
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var journal: WalkJournal
    @State private var showingEncounter = false

    private var currentEncounter: Encounter? {
        guard let encounter = place.encounter, period == .all || period == encounter.period else { return nil }
        return encounter
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    Text(place.district).font(.subheadline).foregroundStyle(.secondary)
                    PeriodPicker(period: $period)
                    if let story = place.story(in: period) {
                        Text(story.headline).font(.title.bold())
                        Text(story.account).lineSpacing(4)
                        Link("查看这段沿革的出处", destination: story.source)
                    } else if period == .all {
                        Text(place.question).font(.title.bold())
                        ForEach(place.stories, id: \.period) { entry in
                            Button { period = entry.period } label: {
                                Label(entry.period.rawValue + " · " + entry.headline, systemImage: "clock")
                            }.buttonStyle(.bordered)
                        }
                    } else {
                        Text("本站暂未收录这一时期的史料。").foregroundStyle(.secondary)
                    }
                    let works = place.works.filter { period == .all || $0.era == period.rawValue }
                    ForEach(works, id: \.author) { work in
                        VStack(alignment: .leading, spacing: 10) {
                            Text("\(work.era) · \(work.author)　《\(work.title)》")
                                .font(.subheadline.bold()).foregroundStyle(.teal)
                            Text("“\(work.excerpt)”").font(.system(.title2, design: .serif))
                            Text(work.relation).font(.headline)
                            Text(work.context).lineSpacing(4)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding().background(.thinMaterial, in: RoundedRectangle(cornerRadius: 16))
                    }
                    if !works.isEmpty, let source = place.literarySource {
                        Link("阅读作品出处", destination: source)
                    }
                    if period == .all {
                        Divider()
                        Label("到现场看什么", systemImage: "eye").font(.headline)
                        Text(place.fieldNote).lineSpacing(4)
                        Link("查看地点沿革", destination: place.historySource)
                    }
                    if let encounter = currentEncounter {
                        Divider()
                        Label("地点奇遇 · " + encounter.title, systemImage: "sparkles").font(.headline)
                        if journal.encounterChoices[encounter.id] != nil {
                            Button("重读我的奇遇手记") { showingEncounter = true }
                        } else if journal.visited.contains(place.id) {
                            Button("进入奇遇") { showingEncounter = true }
                        } else {
                            Text("抵达后点「我来过」，开启这段情境故事。").foregroundStyle(.secondary)
                        }
                    }
                }.padding()
            }
            .navigationTitle(place.name).navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") { dismiss() }
                }
            }
            .safeAreaInset(edge: .bottom) {
                HStack {
                    Button { journal.toggle(MapStop(place)) } label: {
                        Label(journal.active.stops.contains { $0.id == place.id } ? "移出路线" : "加入路线", systemImage: "bookmark")
                    }.buttonStyle(.borderedProminent)
                    Button {
                        journal.toggleVisit(for: place.id)
                        if journal.visited.contains(place.id), let encounter = currentEncounter,
                           journal.encounterChoices[encounter.id] == nil {
                            showingEncounter = true
                        }
                    } label: {
                        Label(journal.visited.contains(place.id) ? "已到访" : "我来过",
                              systemImage: journal.visited.contains(place.id) ? "checkmark.circle.fill" : "circle")
                    }.buttonStyle(.bordered)
                }.frame(maxWidth: .infinity).padding().background(.bar)
            }
            .navigationDestination(isPresented: $showingEncounter) {
                if let encounter = currentEncounter {
                    EncounterView(encounter: encounter, placeName: place.name)
                }
            }
        }
    }
}
