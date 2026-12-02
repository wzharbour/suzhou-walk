import MapKit
import SwiftUI

private enum MapPanel: Identifiable {
    case point(MapStop), route, atlas, index
    var id: String {
        switch self {
        case .point(let stop): return stop.id
        case .route: return "route"
        case .atlas: return "atlas"
        case .index: return "index"
        }
    }
}

struct WalkHome: View {
    let places: [Place]
    @EnvironmentObject private var journal: WalkJournal
    @StateObject private var location = ForegroundLocation()
    @AppStorage("visitPeriod") private var period = VisitPeriod.all
    @AppStorage("mapArt") private var art = MapArt.ink
    private static let ancientCity = MKCoordinateRegion(
        center: CLLocationCoordinate2D(latitude: 31.308, longitude: 120.613),
        latitudinalMeters: 5500, longitudinalMeters: 5600)
    @State private var camera: MapCameraPosition = .region(Self.ancientCity)
    @State private var shapeIndices: [Int] = []
    @State private var labelIndices: [Int] = []
    @AppStorage("streetLabels") private var streetLabels = true
    @State private var viewport = MKMapRect.null
    @State private var panel: MapPanel?
    @State private var legs: [RouteLeg] = []
    @State private var calculating = false
    @State private var compactControls = true
    @State private var comparing = false
    @State private var reveal = 0.48
    init(places: [Place]) {
        self.places = places
    }
    private var overlayRequest: [Double] {
        [viewport.origin.x, viewport.origin.y, viewport.width, viewport.height, art == .real ? 0 : 1]
    }
    private var plate: String? {
        switch period {
        case .southernSong: return "Pingjiang"
        case .ming: return "Gusu1506"
        default: return nil
        }
    }

    private var visiblePlaces: [Place] { places.filter { $0.appears(in: period) } }
    private var mapStops: [MapStop] {
        var stops = visiblePlaces.map(MapStop.init)
        for stop in journal.active.stops + journal.savedPins where !stops.contains(where: { $0.id == stop.id }) {
            stops.append(stop)
        }
        return stops
    }
    private var nearby: [Place] {
        visiblePlaces.filter { place in
            !journal.active.stops.contains(where: { $0.id == place.id }) &&
            legs.contains(where: { $0.walking && $0.passes(place.coordinate, within: 100) })
        }
    }

    var body: some View {
        MapReader { proxy in
            Map(position: $camera) {
                if art != .real {
                    ForEach(shapeIndices, id: \.self) { i in
                        let shape = StreetShape.atlas[i]
                        if shape.area {
                            MapPolygon(coordinates: shape.coordinates).foregroundStyle(art.wash(for: shape.kind))
                        } else {
                            let major = ["trunk", "primary", "secondary", "tertiary"].contains(shape.kind)
                            let bridge = shape.kind == "bridge"
                            let footpath = ["steps", "footway", "path"].contains(shape.kind)
                            MapPolyline(coordinates: shape.coordinates)
                                .stroke(bridge ? (art == .neon ? Color.mint : .brown) : shape.kind == "channel" ? art.wash(for: "water") : art.accent.opacity(major || footpath ? 0.62 : 0.30),
                                        style: StrokeStyle(lineWidth: bridge ? 3 : major || shape.kind == "channel" ? 2 : 1,
                                                           lineCap: .round, dash: footpath ? [2, 3] : []))
                        }
                    }
                    if streetLabels {
                        ForEach(labelIndices, id: \.self) { i in
                            let feature = StreetShape.atlas[i]
                            Annotation("", coordinate: feature.labelCoordinate) {
                                Text(feature.name).font(.caption2.weight(.medium)).lineLimit(1)
                                    .padding(.horizontal, 4).background(.thinMaterial, in: Capsule())
                                    .allowsHitTesting(false)
                            }.annotationTitles(.hidden)
                        }
                    }
                }
                if let fix = location.fix {
                    Annotation("我的位置", coordinate: fix.coordinate) {
                        Circle().fill(.blue).frame(width: 15, height: 15)
                            .overlay(Circle().stroke(.white, lineWidth: 3))
                    }
                }
                ForEach(legs) { leg in
                    MapPolyline(leg.path)
                        .stroke(art.accent, style: StrokeStyle(lineWidth: leg.walking ? 5 : 3,
                                                              lineCap: .round, dash: leg.walking ? [] : [5, 5]))
                }
                ForEach(mapStops) { stop in
                    let label = places.first { $0.id == stop.id }?.story(in: period)?.label ?? stop.name
                    Annotation(label, coordinate: stop.coordinate) {
                        Button { panel = .point(stop) } label: {
                            if let n = journal.active.stops.firstIndex(where: { $0.id == stop.id }) {
                                Text("\(n+1)").bold().frame(width: 34, height: 34)
                            } else if let model = LandmarkModel(placeID: stop.id) {
                                Image(model.thumbnail).resizable().scaledToFit().frame(width: 54, height: 48)
                            } else {
                                Image(systemName: "mappin").frame(width: 34, height: 34)
                            }
                        }
                        .background(art.accent, in: Circle()).foregroundStyle(art == .neon ? Color.black : .white)
                        .accessibilityLabel(label)
                    }
                }
            }
            .mapStyle(art.style)
            .mapControls { MapScaleView() }
            .onMapCameraChange(frequency: .onEnd) { viewport = $0.rect }
            .task(id: overlayRequest) {
                guard !viewport.isNull, art != .real else { shapeIndices = []; labelIndices = []; return }
                let rect = viewport
                let (shapes, labels) = await Task.detached(priority: .userInitiated) {
                    let indices = StreetShape.visibleIndices(in: rect)
                    return (indices, StreetShape.labelIndices(from: indices, in: rect))
                }.value
                if !Task.isCancelled { shapeIndices = shapes; labelIndices = labels }
            }
            .environment(\.colorScheme, art == .neon ? .dark : .light)
            .saturation(art == .ink ? 0.35 : 1)
            .overlay { MapTexture(art: art).allowsHitTesting(false).accessibilityHidden(true) }
            .onTapGesture(coordinateSpace: .local) { point in
                guard let coordinate = proxy.convert(point, from: .local) else { return }
                let hit = mapStops.compactMap { stop -> (MapStop, CGFloat)? in
                    guard let p = proxy.convert(stop.coordinate, to: .local) else { return nil }
                    return (stop, hypot(point.x-p.x, point.y-p.y))
                }.min { $0.1 < $1.1 }
                panel = .point(hit.flatMap { $0.1 < 28 ? $0.0 : nil } ?? MapStop(coordinate: coordinate))
            }
        }
        .overlay {
            if comparing, let plate {
                GeometryReader { geo in
                    let width = geo.size.width * CGFloat(reveal)
                    ZStack(alignment: .topLeading) {
                        Image(plate).resizable().scaledToFit()
                            .frame(width: geo.size.width, height: geo.size.height)
                            .background(Color(white: 0.16))
                            .mask(alignment: .leading) { Rectangle().frame(width: width) }
                        Rectangle().fill(.white).frame(width: 2).offset(x: width)
                        Text(period == .ming ? "1506 · 苏州府城图" : "1229 · 平江图")
                            .font(.caption.bold()).padding(6)
                            .background(.regularMaterial, in: Capsule()).padding(8)
                    }.allowsHitTesting(false)
                    Rectangle().fill(.clear).frame(width: width)
                        .contentShape(Rectangle())
                        .onTapGesture { panel = .atlas }
                        .accessibilityLabel("查看古图原幅与出处")
                }
            }
        }
        .overlay(alignment: .top) {
            HStack {
                Menu {
                    Picker("年代", selection: $period) {
                        ForEach(VisitPeriod.allCases) { Text($0.rawValue).tag($0) }
                    }
                    if [.southernSong, .ming, .qing].contains(period) {
                        Button("查看本期古图") { panel = .atlas }
                    }
                } label: { Label(period.rawValue, systemImage: "clock.arrow.circlepath") }
                Button { panel = .index } label: {
                    Label("\(visiblePlaces.count) 处", systemImage: "list.bullet")
                }.accessibilityLabel("查看本年代的 \(visiblePlaces.count) 处地点")
                Spacer()
                Menu {
                    Picker("地图画风", selection: $art) {
                        ForEach(MapArt.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                    }
                    if art != .real { Toggle("标注街巷与水系", isOn: $streetLabels) }
                } label: { Label(art.rawValue, systemImage: "paintpalette") }
            }
            .buttonStyle(.borderedProminent).tint(Color(white: 0.18)).padding(.horizontal)
        }
        .safeAreaInset(edge: .bottom) {
            VStack(alignment: .trailing) {
                if plate != nil {
                    HStack {
                        Button(comparing ? "收起古图" : "古今对照") { comparing.toggle() }
                        if comparing {
                            Slider(value: $reveal, in: 0.1...0.9)
                                .accessibilityLabel("调整古图展示宽度")
                            Text("原幅对读").font(.caption)
                        }
                    }.padding(8).background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12))
                        .fixedSize(horizontal: !comparing, vertical: false)
                }
                HStack {
                    if art != .real, let url = URL(string: "https://www.openstreetmap.org/copyright") {
                        Link("© OpenStreetMap", destination: url).font(.caption2)
                            .padding(4).background(.regularMaterial, in: Capsule())
                    }
                    Menu {
                        Button("古城全图") { camera = .region(Self.ancientCity) }
                        Button("山塘至虎丘") {
                            camera = .region(MKCoordinateRegion(center: CLLocationCoordinate2D(latitude: 31.329, longitude: 120.590),
                                                               latitudinalMeters: 3600, longitudinalMeters: 3350))
                        }
                        Button("全部收录区域") {
                            camera = .region(MKCoordinateRegion(center: CLLocationCoordinate2D(latitude: 31.317, longitude: 120.604),
                                                               latitudinalMeters: 8100, longitudinalMeters: 7700))
                        }
                    } label: { Image(systemName: "map") }.accessibilityLabel("选择地图范围")
                    Spacer()
                    Button { location.locate() } label: { Image(systemName: "location.fill") }.accessibilityLabel("我的位置")
                    if compactControls {
                        Button { panel = .route } label: { Image(systemName: "point.topleft.down.to.point.bottomright.curvepath") }
                            .accessibilityLabel("编辑路线")
                    }
                    Button {
                        withAnimation(.easeInOut(duration: 0.18)) { compactControls.toggle() }
                    } label: {
                        Image(systemName: compactControls ? "chevron.up" : "chevron.down")
                    }.accessibilityLabel(compactControls ? "展开路线栏" : "收起路线栏，扩大地图")
                }.buttonStyle(.borderedProminent).tint(Color(white: 0.20))
                if !compactControls {
                    Button { panel = .route } label: {
                        HStack {
                            Image(systemName: "point.topleft.down.to.point.bottomright.curvepath")
                            VStack(alignment: .leading) {
                                Text(journal.active.name).font(.headline)
                                Text(routeCaption).font(.caption)
                            }
                            Spacer()
                            Text("编辑路线").font(.subheadline)
                        }.padding(.horizontal).padding(.vertical, 8)
                    }.background(.regularMaterial, in: RoundedRectangle(cornerRadius: 18))
                        .buttonStyle(.plain)
                }
            }.padding(.horizontal)
        }
        .sheet(item: $panel) { page in
            switch page {
            case .point(let stop):
                StopCard(stop: stop, place: places.first { $0.id == stop.id }, period: $period)
                    .presentationDetents([.medium, .large]).presentationDragIndicator(.visible)
            case .route:
                RouteEditor(places: places, nearby: nearby, period: $period, caption: routeCaption)
            case .atlas:
                NavigationStack { HistoricalAtlas(period: period).padding().navigationTitle("古图对读") }
            case .index:
                NavigationStack {
                    List(visiblePlaces) { place in
                        Button {
                            camera = .region(MKCoordinateRegion(center: place.coordinate, latitudinalMeters: 750, longitudinalMeters: 750))
                            panel = .point(MapStop(place))
                        } label: {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(place.name).font(.headline)
                                Text(place.story(in: period)?.headline ?? place.question).font(.subheadline)
                            }
                        }
                    }
                    .navigationTitle(period.rawValue + " · 访古地点")
                    .toolbar { Button("完成") { panel = nil } }
                }
                .presentationDetents([.medium, .large])
            }
        }
        .onReceive(location.$fix) { fix in
            if let fix { camera = .region(MKCoordinateRegion(center: fix.coordinate, latitudinalMeters: 800, longitudinalMeters: 800)) }
        }
        .alert("当前位置", isPresented: Binding(get: { location.message != nil }, set: { if !$0 { location.message = nil } })) {
            Button("好") { location.message = nil }
        } message: { Text(location.message ?? "") }
        .task(id: journal.active.stops) { await buildPath(journal.active.stops) }
    }

    private var routeCaption: String {
        let count = journal.active.stops.count
        if count < 2 { return "\(count) 个途经点 · 点地图添加地点" }
        if calculating { return "\(count) 个途经点 · 正在查询步行路段" }
        if legs.contains(where: { !$0.walking }) { return "\(count) 个途经点 · 虚线为未取得步行路径的路段" }
        guard legs.count == count - 1 else { return "\(count) 个途经点 · 等待查询" }
        let distance = legs.reduce(0) { $0 + $1.distance }
        let duration = legs.reduce(0) { $0 + $1.expectedTravelTime }
        guard distance > 0, duration > 0 else { return "\(count) 个途经点 · 步行线路" }
        let minutes = Int(ceil(duration / 60))
        return String(format: "%d 个途经点 · %.1f 公里 · 步行约 %d 分钟", count, distance / 1000, minutes)
    }

    @MainActor private func buildPath(_ stops: [MapStop]) async {
        let pairs = Array(zip(stops, stops.dropFirst()))
        legs = pairs.enumerated().map { RouteLeg.preview(from: $0.element.0, to: $0.element.1, index: $0.offset) }
        calculating = !pairs.isEmpty
        for (index, pair) in pairs.enumerated() {
            guard !Task.isCancelled else { return }
            let request = MKDirections.Request()
            request.source = MKMapItem(placemark: MKPlacemark(coordinate: pair.0.coordinate))
            request.destination = MKMapItem(placemark: MKPlacemark(coordinate: pair.1.coordinate))
            request.transportType = .walking
            let result = try? await MKDirections(request: request).calculate()
            guard !Task.isCancelled else { return }
            if let route = result?.routes.first {
                legs[index] = RouteLeg(id: index, path: route.polyline, walking: true,
                                       distance: route.distance, expectedTravelTime: route.expectedTravelTime)
            }
        }
        if !Task.isCancelled { calculating = false }
    }
}

private struct MapTexture: View {
    let art: MapArt
    var body: some View {
        Canvas { context, size in
            switch art {
            case .real: break
            case .ink:
                context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(.brown.opacity(0.075)))
                for i in 0..<Int(size.width * size.height / 100) {
                    let x = CGFloat((i * 997) % 10007) / 10007 * size.width
                    let y = CGFloat((i * i + 163 * i) % 9967) / 9967 * size.height
                    context.fill(Path(ellipseIn: CGRect(x: x, y: y, width: 1.5, height: 0.8)), with: .color(.brown.opacity(0.12)))
                }
            case .neon:
                var path = Path()
                for x in stride(from: CGFloat.zero, to: size.width, by: 32) {
                    path.move(to: CGPoint(x: x, y: 0)); path.addLine(to: CGPoint(x: x, y: size.height))
                }
                for y in stride(from: CGFloat.zero, to: size.height, by: 32) {
                    path.move(to: CGPoint(x: 0, y: y)); path.addLine(to: CGPoint(x: size.width, y: y))
                }
                context.stroke(path, with: .color(.cyan.opacity(0.14)), lineWidth: 0.6)
            }
        }
    }
}

struct PeriodPicker: View {
    @Binding var period: VisitPeriod

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("访古时间轴", systemImage: "clock").font(.subheadline.bold())
            Picker("访古时间轴", selection: $period) {
                ForEach(VisitPeriod.allCases) { value in Text(value.rawValue).tag(value) }
            }
            .pickerStyle(.segmented)
        }
    }
}

private struct HistoricalAtlas: View {
    let period: VisitPeriod

    @ViewBuilder var body: some View {
        switch period {
        case .southernSong:
            mapPlate(asset: "Pingjiang", title: "1229 · 平江图",
                     credit: "石刻照片：kanegen",
                     source: "https://commons.wikimedia.org/wiki/File:Pingjiangtu.jpg")
        case .ming:
            mapPlate(asset: "Gusu1506", title: "1506 ·《姑苏志》苏州府城图",
                     credit: "王鏊、林世远《姑苏志》",
                     source: "https://commons.wikimedia.org/wiki/File:City_wall_of_Suzhou_in_1506.jpg")
        case .qing:
            if let archive = URL(string: "https://digitalatlas.asdc.sinica.edu.tw/map_detail.jsp?id=A104000067") {
                Link("查阅清代《苏州府舆图》", destination: archive)
            }
        case .all, .tang, .northernSong, .yuan:
            EmptyView()
        }
    }

    private func mapPlate(asset: String, title: String, credit: String, source: String) -> some View {
        NavigationLink {
            AtlasReader(asset: asset, title: title, credit: credit, source: source)
        } label: {
            VStack(alignment: .leading, spacing: 8) {
                Image(asset).resizable().scaledToFit().frame(maxWidth: .infinity)
                    .frame(height: 200).accessibilityHidden(true)
                Label(title, systemImage: "magnifyingglass").font(.headline)
            }
            .padding().frame(maxWidth: .infinity, alignment: .leading)
            .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 16))
        }.buttonStyle(.plain)
    }
}

private struct AtlasReader: View {
    let asset: String
    let title: String
    let credit: String
    let source: String
    @State private var zoom = 1.0

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            GeometryReader { bounds in
                ScrollView([.horizontal, .vertical]) {
                    Image(asset).resizable().scaledToFit()
                        .frame(width: bounds.size.width * CGFloat(zoom))
                        .accessibilityLabel(title)
                }
            }
            HStack {
                Image(systemName: "minus.magnifyingglass")
                Slider(value: $zoom, in: 1...5).accessibilityLabel("古地图放大倍数")
                Image(systemName: "plus.magnifyingglass")
            }
            if let url = URL(string: source) {
                Link(credit + " · 图版来源", destination: url)
            }
            if asset == "Pingjiang", let terms = URL(string: "https://creativecommons.org/licenses/by/2.0/") {
                Link("照片授权 · CC BY 2.0", destination: terms)
            }
        }
        .padding().navigationTitle(title).navigationBarTitleDisplayMode(.inline)
    }
}
