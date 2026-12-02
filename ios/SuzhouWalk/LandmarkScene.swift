import SceneKit
import SwiftUI
import UIKit
import simd

enum LandmarkModel: String {
    case tigerHill = "TigerHill", panGate = "PanGate"

    init?(placeID: String) {
        switch placeID {
        case "yunyan": self = .tigerHill
        case "panmen": self = .panGate
        default: return nil
        }
    }
    var title: String { self == .tigerHill ? "云岩寺塔" : "盘门" }
    var thumbnail: String { rawValue + "Pin" }
}

private struct PaintedFace: Decodable {
    let color: String
    let vertices: [SCNVector3]

    init(from decoder: Decoder) throws {
        var row = try decoder.unkeyedContainer()
        color = try row.decode(String.self)
        vertices = try row.decode([[Float]].self).compactMap { p in
            p.count == 3 ? SCNVector3(p[0], p[1], p[2]) : nil
        }
    }
}

private struct LandmarkViewport: UIViewRepresentable {
    let model: LandmarkModel

    func makeUIView(context: Context) -> SCNView {
        let view = SCNView()
        let scene = SCNScene()
        let background = UIColor(red: 0.90, green: 0.91, blue: 0.87, alpha: 1)
        scene.background.contents = background
        view.scene = scene
        view.autoenablesDefaultLighting = true
        view.allowsCameraControl = true
        view.antialiasingMode = .multisampling4X
        view.accessibilityLabel = model.title + "立体场景"
        if let data = NSDataAsset(name: model.rawValue)?.data,
           let faces = try? JSONDecoder().decode([PaintedFace].self, from: data) {
            let groups = Dictionary(grouping: faces, by: \.color)
            for (color, group) in groups {
                var positions: [SCNVector3] = []
                var normals: [SCNVector3] = []
                var triangles: [Int32] = []
                for face in group where face.vertices.count >= 3 {
                    let points = face.vertices
                    let a = points[0], b = points[1], c = points[2]
                    let normal = simd_normalize(simd_cross(SIMD3<Float>(b.x-a.x, b.y-a.y, b.z-a.z),
                                                         SIMD3<Float>(c.x-a.x, c.y-a.y, c.z-a.z)))
                    let start = Int32(positions.count)
                    positions.append(contentsOf: points)
                    normals.append(contentsOf: Array(repeating: SCNVector3(normal.x, normal.y, normal.z), count: points.count))
                    for i in 1..<(points.count - 1) {
                        triangles.append(contentsOf: [start, start + Int32(i), start + Int32(i + 1)])
                    }
                }
                let geometry = SCNGeometry(sources: [SCNGeometrySource(vertices: positions), SCNGeometrySource(normals: normals)],
                                           elements: [SCNGeometryElement(indices: triangles, primitiveType: .triangles)])
                let value = Int(color.dropFirst(), radix: 16) ?? 0
                let material = SCNMaterial()
                material.diffuse.contents = UIColor(red: CGFloat(value >> 16) / 255, green: CGFloat(value >> 8 & 255) / 255,
                                                    blue: CGFloat(value & 255) / 255, alpha: 1)
                material.isDoubleSided = true
                geometry.materials = [material]
                scene.rootNode.addChildNode(SCNNode(geometry: geometry))
            }
        }
        let camera = SCNNode()
        camera.camera = SCNCamera()
        camera.camera?.projectionDirection = .horizontal
        camera.camera?.fieldOfView = 41
        camera.position = SCNVector3(12, 11, 19)
        let target = SCNVector3(0, 2, 0)
        camera.look(at: target)
        scene.rootNode.addChildNode(camera)
        view.pointOfView = camera
        view.defaultCameraController.target = target
        return view
    }
    func updateUIView(_ view: SCNView, context: Context) {}
}

struct LandmarkScene: View {
    let model: LandmarkModel
    @State private var resetID = UUID()

    var body: some View {
        VStack(spacing: 0) {
            LandmarkViewport(model: model).id(resetID)
            HStack {
                Text("意象模型 · 拖动旋转，双指缩放").font(.footnote)
                Spacer()
                Button("复位") { resetID = UUID() }
            }.padding()
        }
        .navigationTitle(model.title).navigationBarTitleDisplayMode(.inline)
    }
}
