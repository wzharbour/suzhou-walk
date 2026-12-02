import SwiftUI

@main
struct SuzhouWalkApp: App {
    private let places: [Place]
    @StateObject private var journal: WalkJournal

    init() {
        let catalog = (try? Place.loadCatalog()) ?? []
        places = catalog
        _journal = StateObject(wrappedValue: WalkJournal(places: catalog))
    }

    var body: some Scene {
        WindowGroup {
            if places.isEmpty {
                ContentUnavailableView("地点资料未能载入", systemImage: "book.closed",
                                       description: Text("请确认 App 内包含 places.json。"))
            } else {
                WalkHome(places: places)
                    .environmentObject(journal)
                    .tint(.teal)
            }
        }
    }
}

final class WalkJournal: ObservableObject {
    private let defaults: UserDefaults
    @Published private(set) var routes: [CityRoute]
    @Published private(set) var activeID: UUID
    @Published private(set) var notes: [String: PlaceNote]
    @Published private(set) var savedPins: [MapStop]
    var active: CityRoute { routes.first { $0.id == activeID } ?? routes[0] }
    @Published private(set) var visited: Set<String>
    @Published private(set) var encounterChoices: [String: String]

    init(places: [Place], defaults: UserDefaults = .standard) {
        self.defaults = defaults
        let data = defaults.data(forKey: "cityRoutes") ?? Data()
        let existing = (try? JSONDecoder().decode([CityRoute].self, from: data)) ?? []
        let legacy = Set(defaults.stringArray(forKey: "plannedPlaces") ?? [])
        let initial = existing.isEmpty
            ? [CityRoute(name: "苏州漫步", stops: places.filter { legacy.contains($0.id) }.map(MapStop.init))]
            : existing
        routes = initial
        activeID = initial.first { $0.id.uuidString == defaults.string(forKey: "activeRoute") }?.id ?? initial[0].id
        notes = (try? JSONDecoder().decode([String: PlaceNote].self, from: defaults.data(forKey: "placeNotes") ?? Data())) ?? [:]
        savedPins = (try? JSONDecoder().decode([MapStop].self, from: defaults.data(forKey: "savedPins") ?? Data())) ?? []
        visited = Set(defaults.stringArray(forKey: "visitedPlaces") ?? [])
        encounterChoices = defaults.dictionary(forKey: "encounterChoices") as? [String: String] ?? [:]
    }

    func select(_ id: UUID) {
        guard routes.contains(where: { $0.id == id }) else { return }
        activeID = id
        defaults.set(id.uuidString, forKey: "activeRoute")
    }
    func createRoute(named name: String, stops: [MapStop] = []) {
        let title = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty else { return }
        let route = CityRoute(name: title, stops: stops)
        routes.append(route)
        saveRoutes()
        select(route.id)
    }
    func update(_ edit: (inout CityRoute) -> Void) {
        guard let index = routes.firstIndex(where: { $0.id == activeID }) else { return }
        edit(&routes[index])
        saveRoutes()
    }
    private func saveRoutes() {
        if let data = try? JSONEncoder().encode(routes) { defaults.set(data, forKey: "cityRoutes") }
    }
    func toggle(_ stop: MapStop) {
        update { route in
            if let index = route.stops.firstIndex(where: { $0.id == stop.id }) {
                route.stops.remove(at: index)
            } else { route.stops.append(stop) }
        }
    }
    func saveNote(_ note: PlaceNote, for stop: MapStop) {
        if note.rating == 0 && note.text.isEmpty {
            notes.removeValue(forKey: stop.id)
            savedPins.removeAll { $0.id == stop.id }
        } else {
            notes[stop.id] = note
            if UUID(uuidString: stop.id) != nil && !savedPins.contains(where: { $0.id == stop.id }) {
                savedPins.append(stop)
            }
        }
        if let data = try? JSONEncoder().encode(savedPins) { defaults.set(data, forKey: "savedPins") }
        if let data = try? JSONEncoder().encode(notes) { defaults.set(data, forKey: "placeNotes") }
    }

    func toggleVisit(for id: String) {
        if visited.contains(id) { visited.remove(id) } else { visited.insert(id) }
        defaults.set(Array(visited), forKey: "visitedPlaces")
    }

    func finish(_ encounter: Encounter, choice: Encounter.Choice) {
        encounterChoices[encounter.id] = choice.id
        defaults.set(encounterChoices, forKey: "encounterChoices")
    }
}
