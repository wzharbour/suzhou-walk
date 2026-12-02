import Foundation
import CoreLocation

enum VisitPeriod: String, CaseIterable, Codable, Identifiable {
    case all = "历代"
    case tang = "唐"
    case northernSong = "北宋"
    case southernSong = "南宋"
    case yuan = "元"
    case ming = "明"
    case qing = "清"

    var id: Self { self }
}

struct PeriodStory: Decodable {
    let period: VisitPeriod
    let label: String
    let headline: String
    let account: String
    let source: URL
}

struct Work: Decodable {
    let author: String
    let era: String
    let title: String
    let excerpt: String
    let relation: String
    let context: String
}

struct Encounter: Decodable, Identifiable {
    struct Choice: Decodable, Identifiable {
        let id: String
        let label: String
        let outcome: String
    }

    let id: String
    let period: VisitPeriod
    let title: String
    let scene: String
    let prompt: String
    let choices: [Choice]
    let historicalNote: String
    let source: URL
}

struct Place: Decodable, Identifiable {
    let id: String
    let name: String
    let district: String
    let latitude: Double
    let longitude: Double
    let question: String
    let fieldNote: String
    let works: [Work]
    let literarySource: URL?
    let historySource: URL
    let stories: [PeriodStory]
    let encounter: Encounter?

    func story(in period: VisitPeriod) -> PeriodStory? {
        stories.first { $0.period == period }
    }

    func appears(in period: VisitPeriod) -> Bool {
        period == .all || story(in: period) != nil
    }

    var coordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }

    static func loadCatalog() throws -> [Place] {
        guard let url = Bundle.main.url(forResource: "places", withExtension: "json") else {
            throw CocoaError(.fileNoSuchFile)
        }
        return try JSONDecoder().decode([Place].self, from: Data(contentsOf: url))
    }
}
