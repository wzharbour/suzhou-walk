import SwiftUI
import MapKit

struct StopCard: View {
    let stop: MapStop
    let place: Place?
    @Binding var period: VisitPeriod
    @EnvironmentObject private var journal: WalkJournal
    @State private var showingStory = false
    @State private var resolvedName = ""
    @State private var surroundings: [String] = []

    private var point: MapStop {
        var copy = stop
        if !resolvedName.isEmpty { copy.name = resolvedName }
        return copy
    }
    private var inRoute: Bool { journal.active.stops.contains { $0.id == stop.id } }
    private var note: PlaceNote { journal.notes[stop.id] ?? PlaceNote() }
    private var shareText: String {
        [point.name, place?.story(in: period)?.headline ?? "", note.text,
         note.rating > 0 ? "我的评价 \(note.rating)/5" : "", point.mapURL.absoluteString]
            .filter { !$0.isEmpty }.joined(separator: "\n")
    }

    var body: some View {
        NavigationStack {
            Form {
                if let model = LandmarkModel(placeID: stop.id) {
                    Section {
                        NavigationLink {
                            LandmarkScene(model: model)
                        } label: {
                            HStack {
                                Image(model.thumbnail).resizable().scaledToFit().frame(width: 86, height: 66)
                                Label("走进立体场景", systemImage: "cube")
                            }
                        }
                    }
                }
                Section(period.rawValue + " · 地点内容") {
                    if let place {
                        Text(place.story(in: period)?.headline ?? (period == .all ? place.question : "本时期暂无收录史料。"))
                        if let entry = place.story(in: period) {
                            Text(entry.account)
                            Link("史料出处", destination: entry.source)
                        } else if period == .all {
                            Text(place.fieldNote)
                            Text(place.stories.map { $0.period.rawValue + " · " + $0.label }.joined(separator: "　"))
                                .font(.caption).foregroundStyle(.secondary)
                        }
                        Button("查看作品、人物与事件") { showingStory = true }
                    } else {
                        Text("自选途经点").foregroundStyle(.secondary)
                        Text(String(format: "%.5f°, %.5f°", stop.latitude, stop.longitude)).font(.caption.monospacedDigit())
                    }
                    if !surroundings.isEmpty {
                        LabeledContent("附近", value: surroundings.joined(separator: "、"))
                    }
                    Link("在系统地图中查看", destination: point.mapURL)
                }
                Section {
                    Button(inRoute ? "从当前路线移除" : "加入「\(journal.active.name)」") { journal.toggle(point) }
                    ShareLink(item: shareText) { Label("分享地点", systemImage: "square.and.arrow.up") }
                }
                Section("我的评价与记录") {
                    Picker("评分", selection: Binding(get: { note.rating }, set: { value in
                        var changed = note; changed.rating = value; journal.saveNote(changed, for: point)
                    })) {
                        Text("未评").tag(0)
                        ForEach(1...5, id: \.self) { Text("\($0) 星").tag($0) }
                    }
                    TextField("记下见闻、路况或喜欢的角度", text: Binding(get: { note.text }, set: { value in
                        var changed = note; changed.text = value; journal.saveNote(changed, for: point)
                    }), axis: .vertical).lineLimit(2...6)
                }
            }
            .navigationTitle(point.name).navigationBarTitleDisplayMode(.inline)
            .sheet(isPresented: $showingStory) {
                if let place { StoryView(place: place, period: $period) }
            }
            .task(id: stop.id) { await lookup() }
        }
    }

    @MainActor private func lookup() async {
        let request = MKLocalPointsOfInterestRequest(center: stop.coordinate, radius: 160)
        let results = try? await MKLocalSearch(request: request).start()
        guard !Task.isCancelled else { return }
        let center = CLLocation(latitude: stop.latitude, longitude: stop.longitude)
        let nearby = (results?.mapItems ?? []).compactMap { item -> (String, Double)? in
            guard let name = item.name, let location = item.placemark.location else { return nil }
            return (name, location.distance(from: center))
        }.sorted { $0.1 < $1.1 }
        surroundings = Array(nearby.prefix(3).map { $0.0 })
        if place == nil, stop.name == "自选地点", let first = nearby.first, first.1 < 55 {
            resolvedName = first.0 + "附近"
        }
    }
}

struct RouteEditor: View {
    let places: [Place]
    let nearby: [Place]
    @Binding var period: VisitPeriod
    let caption: String
    @EnvironmentObject private var journal: WalkJournal
    @Environment(\.dismiss) private var dismiss
    @State private var creating = false
    @State private var title = ""
    @State private var selected: MapStop?

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Picker("当前路线", selection: Binding(get: { journal.activeID }, set: journal.select)) {
                        ForEach(journal.routes) { Text($0.name).tag($0.id) }
                    }
                    Button("新建路线") { title = ""; creating = true }
                }
                Section("从主题路线开始") {
                    ForEach(CityWalkSuggestion.all, id: \.name) { suggestion in
                        let stops = suggestion.ids.compactMap { id in places.first { $0.id == id } }.map(MapStop.init)
                        Button {
                            journal.createRoute(named: suggestion.name, stops: stops)
                        } label: {
                            VStack(alignment: .leading, spacing: 4) {
                                Label(suggestion.name, systemImage: "plus.circle")
                                Text(stops.map(\.name).joined(separator: " → ")).font(.caption).foregroundStyle(.secondary)
                            }
                        }
                    }
                }
                Section {
                    ForEach(journal.active.stops) { stop in
                        Button { selected = stop } label: {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(stop.name).font(.headline)
                                if let place = places.first(where: { $0.id == stop.id }) {
                                    Text(place.story(in: period)?.headline ?? (period == .all ? place.question : "本时期暂无收录史料。"))
                                        .font(.subheadline).foregroundStyle(.secondary)
                                }
                            }
                        }
                    }
                    .onMove { from, to in journal.update { $0.stops.move(fromOffsets: from, toOffset: to) } }
                    .onDelete { offsets in journal.update { $0.stops.remove(atOffsets: offsets) } }
                    Button("去地图选点") { dismiss() }
                } header: { Text("途经顺序") } footer: { Text(caption) }
                if !nearby.isEmpty {
                    Section("步行路线旁 100 米内") {
                        ForEach(nearby) { place in
                            Button(place.name) { selected = MapStop(place) }
                        }
                    }
                }
                if !journal.active.stops.isEmpty {
                    ShareLink(item: journal.active.shareText) { Label("分享路线与途经点", systemImage: "square.and.arrow.up") }
                }
            }
            .navigationTitle("我的路线")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) { Button("完成") { dismiss() } }
                ToolbarItem(placement: .topBarTrailing) { EditButton() }
            }
            .alert("新建路线", isPresented: $creating) {
                TextField("路线名称", text: $title)
                Button("取消", role: .cancel) {}
                Button("创建") { journal.createRoute(named: title) }
                    .disabled(title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
            .sheet(item: $selected) { stop in
                StopCard(stop: stop, place: places.first { $0.id == stop.id }, period: $period)
            }
        }
    }
}
