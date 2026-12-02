import SwiftUI
import MapKit
import CoreLocation
import UIKit

struct StreetShape: Decodable {
    let kind: String
    let name: String
    let coordinates: [CLLocationCoordinate2D]
    let bounds: MKMapRect
    let detailLevel: Int
    init(from decoder: Decoder) throws {
        var row = try decoder.unkeyedContainer()
        kind = try row.decode(String.self)
        name = try row.decode(String.self)
        coordinates = try row.decode([[Double]].self).compactMap {
            $0.count == 2 ? CLLocationCoordinate2D(latitude: $0[1], longitude: $0[0]) : nil
        }
        bounds = coordinates.reduce(MKMapRect.null) { rect, coordinate in
            let point = MKMapPoint(coordinate)
            return rect.union(MKMapRect(x: point.x, y: point.y, width: 1, height: 1))
        }
        switch kind {
        case "water", "park", "channel", "trunk", "primary": detailLevel = 0
        case "secondary", "tertiary", "pedestrian", "residential", "bridge": detailLevel = 1
        default: detailLevel = 2
        }
    }
    var area: Bool { ["water", "building", "park"].contains(kind) }
    static let atlas: [StreetShape] = {
        guard let data = NSDataAsset(name: "GusuStreets")?.data,
              let shapes = try? JSONDecoder().decode([StreetShape].self, from: data) else { return [] }
        return shapes.filter { $0.coordinates.count >= 2 }
            .sorted { order($0.kind) < order($1.kind) }
    }()
    private static func order(_ kind: String) -> Int {
        switch kind { case "park": return 0; case "water": return 1; case "building": return 2; default: return 3 }
    }
    static func visibleIndices(in rect: MKMapRect) -> [Int] {
        let latitude = rect.origin.coordinate.latitude
        let width = rect.width * MKMetersPerMapPointAtLatitude(latitude)
        let level = width > 3000 ? 0 : width > 1200 ? 1 : 2
        let padded = rect.insetBy(dx: -rect.width * 0.1, dy: -rect.height * 0.1)
        let candidates = atlas.indices.filter { atlas[$0].detailLevel <= level && padded.intersects(atlas[$0].bounds) }
        // Keep large features legible at each scale. MapKit provides continuous street detail underneath.
        return candidates.sorted {
            let a = atlas[$0].bounds.size, b = atlas[$1].bounds.size
            return a.width + a.height > b.width + b.height
        }.prefix(400).sorted()
    }

    var labelCoordinate: CLLocationCoordinate2D { coordinates[coordinates.count / 2] }

    static func labelIndices(from indices: [Int], in rect: MKMapRect) -> [Int] {
        let width = rect.width * MKMetersPerMapPointAtLatitude(rect.origin.coordinate.latitude)
        guard width < 5200 else { return [] }
        var names = Set<String>()
        var anchors: [MKMapPoint] = []
        var labels: [Int] = []
        // Prioritize named crossings and waterways before filling the gaps with streets.
        let ranked = indices.sorted { labelRank(atlas[$0].kind) < labelRank(atlas[$1].kind) }
        for i in ranked {
            let feature = atlas[i]
            guard !feature.name.isEmpty, !names.contains(feature.name) else { continue }
            let point = MKMapPoint(feature.labelCoordinate)
            guard rect.contains(point), !anchors.contains(where: {
                abs($0.x - point.x) < rect.width * 0.24 && abs($0.y - point.y) < rect.height * 0.08
            }) else { continue }
            labels.append(i)
            names.insert(feature.name)
            anchors.append(point)
            if labels.count == 14 { break }
        }
        return labels
    }

    private static func labelRank(_ kind: String) -> Int {
        switch kind {
        case "bridge": return 0
        case "water", "channel": return 1
        case "park", "pedestrian": return 2
        default: return 3
        }
    }
}

struct CityWalkSuggestion: Decodable {
    let name: String
    let ids: [String]
    static let all: [CityWalkSuggestion] = {
        guard let data = NSDataAsset(name: "GusuRoutes")?.data else { return [] }
        return (try? JSONDecoder().decode([CityWalkSuggestion].self, from: data)) ?? []
    }()
}

enum MapArt: String, CaseIterable {
    case ink = "水墨", neon = "科幻", real = "写实"

    var accent: Color {
        switch self {
        case .ink: return Color(red: 0.12, green: 0.32, blue: 0.27)
        case .neon: return .cyan
        case .real: return .blue
        }
    }

    var style: MapStyle {
        switch self {
        case .ink: return .standard(elevation: .flat, emphasis: .muted)
        case .neon: return .standard(elevation: .realistic, emphasis: .muted)
        case .real: return .hybrid(elevation: .realistic)
        }
    }
    func wash(for kind: String) -> Color {
        switch (self, kind) {
        case (.ink, "water"): return Color(red: 0.38, green: 0.57, blue: 0.55).opacity(0.80)
        case (.ink, "park"): return Color(red: 0.63, green: 0.68, blue: 0.52).opacity(0.70)
        case (.ink, "building"): return Color(red: 0.43, green: 0.44, blue: 0.39).opacity(0.44)
        case (.neon, "building"): return .indigo.opacity(0.64)
        case (.neon, "water"): return .blue.opacity(0.72)
        case (.neon, "park"): return .teal.opacity(0.34)
        default: return accent.opacity(0.55)
        }
    }
}

struct MapStop: Codable, Identifiable, Equatable {
    let id: String
    var name: String
    let latitude: Double
    let longitude: Double
    var coordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }
    var mapURL: URL {
        // The coordinate always uses the locale-independent decimal representation.
        URL(string: "https://maps.apple.com/?ll=\(latitude),\(longitude)")!
    }
    init(_ place: Place) {
        id = place.id
        name = place.name
        latitude = place.latitude
        longitude = place.longitude
    }
    init(coordinate: CLLocationCoordinate2D, name: String = "自选地点") {
        id = UUID().uuidString
        self.name = name
        latitude = coordinate.latitude
        longitude = coordinate.longitude
    }
}

struct CityRoute: Codable, Identifiable {
    var id = UUID()
    var name: String
    var stops: [MapStop] = []
    var shareText: String {
        ([name] + stops.enumerated().map { "\($0.offset + 1). \($0.element.name) \($0.element.mapURL.absoluteString)" })
            .joined(separator: "\n")
    }
}

struct PlaceNote: Codable {
    var rating = 0
    var text = ""
}

final class ForegroundLocation: NSObject, ObservableObject, CLLocationManagerDelegate {
    private let manager = CLLocationManager()
    private var waiting = false
    @Published var fix: CLLocation?
    @Published var message: String?

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyNearestTenMeters
    }
    func locate() {
        waiting = true
        message = nil
        if manager.authorizationStatus == .notDetermined {
            manager.requestWhenInUseAuthorization()
        } else { requestIfAuthorized() }
    }
    private func requestIfAuthorized() {
        guard waiting else { return }
        switch manager.authorizationStatus {
        case .authorizedAlways, .authorizedWhenInUse:
            manager.requestLocation()
        case .denied, .restricted:
            waiting = false
            message = "定位权限未开启。可以在系统设置中允许使用期间访问位置，或继续浏览苏州。"
        default: break
        }
    }
    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        requestIfAuthorized()
    }
    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        waiting = false
        guard let location = locations.last, location.horizontalAccuracy >= 0 else {
            message = "暂未取得有效位置，请再试一次。"
            return
        }
        fix = location
    }
    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        waiting = false
        message = "暂时无法定位。可以重试，也可以继续在地图上选点。"
    }
}

struct RouteLeg: Identifiable {
    let id: Int
    let path: MKPolyline
    let walking: Bool
    var distance: CLLocationDistance = 0
    var expectedTravelTime: TimeInterval = 0
    static func preview(from: MapStop, to: MapStop, index: Int) -> RouteLeg {
        let ends = [from.coordinate, to.coordinate]
        return RouteLeg(id: index, path: MKPolyline(coordinates: ends, count: ends.count), walking: false)
    }
    func passes(_ coordinate: CLLocationCoordinate2D, within meters: Double) -> Bool {
        let point = MKMapPoint(coordinate)
        let vertices = path.points()
        for i in 1..<max(1, path.pointCount) {
            let a = vertices[i-1], b = vertices[i]
            let dx = b.x-a.x, dy = b.y-a.y
            let t = max(0, min(1, ((point.x-a.x)*dx + (point.y-a.y)*dy) / max(dx*dx+dy*dy, 0.000001)))
            if point.distance(to: MKMapPoint(x: a.x+t*dx, y: a.y+t*dy)) <= meters { return true }
        }
        return false
    }
}
