import Foundation
import RealityKit
import ARKit
import SwiftUI

struct ModelDescriptor {
    let fileName: String
    let displayName: String
    let minScale: Float
    let maxScale: Float
    let density: Float       // objects per m²
}

struct TrackedPlane {
    var anchor: PlaneAnchor
    var lastUpdateTime: TimeInterval
    var lastExtent: SIMD2<Float>
    var isStable: Bool = false
    var hasSpawned: Bool = false

    func area() -> Float {
        return lastExtent.x * lastExtent.y
    }
}

@Observable
@MainActor
final class PlacementManager {
    private var trackedPlanes: [UUID: TrackedPlane] = [:]
    private var spawnedCorals: [Entity] = []
    private var meshEntities: [UUID: ModelEntity] = [:]       // debug mesh visualization per MeshAnchor
    private var occlusionMeshEntities: [UUID: Entity] = [:]   // occlusion mesh per MeshAnchor
    public var rootEntity: Entity
    private var appState: AppState?
    private var bubbleGenerator: BubbleGenerator?

    public let debug: Bool

    private let minPlaneArea: Float = 1.0       // m² — ignore surfaces smaller than this
    private let stabilityThreshold: Float = 0.05
    private let stabilityTime: TimeInterval = 0.5
    private let planeTypeDensities: [SurfaceClassification : Float] = [
        .floor : 0.05,
        .table : 1.0
    ]

    init(appState: AppState?, debug: Bool = false) {
        let root = Entity()
        self.rootEntity = root
        self.appState = appState
        self.debug = debug

        if !debug {
            let generator = BubbleGenerator(origin: [0, -0.5, -1.5])
            self.bubbleGenerator = generator
            root.addChild(generator.rootEntity)
            generator.start()
        }
    }

    // MARK: - Debug overlay material

    private func makeOverlayMaterial(for classification: SurfaceClassification) -> UnlitMaterial {
        let tint: UIColor = classification == .floor ? .cyan : .green
        var material = UnlitMaterial()
        material.color = .init(tint: tint.withAlphaComponent(0.3))
        material.blending = .transparent(opacity: .init(floatLiteral: 0.3))
        return material
    }

    // MARK: - Plane updates

    func handlePlaneUpdate(_ anchorUpdate: AnchorUpdate<PlaneAnchor>) async {
        let now = CACurrentMediaTime()
        let anchor = anchorUpdate.anchor
        let area = anchor.geometry.extent.width * anchor.geometry.extent.height

        switch anchorUpdate.event {
        case .removed:
            trackedPlanes.removeValue(forKey: anchor.id)
            if let container = rootEntity.findEntity(named: "surface_\(anchor.id)") {
                container.removeFromParent()
            }
            return

        case .added where area >= minPlaneArea:
            let extent2D = SIMD2(anchor.geometry.extent.width, anchor.geometry.extent.height)
            let tracked = TrackedPlane(anchor: anchor,
                                       lastUpdateTime: now,
                                       lastExtent: extent2D)
            trackedPlanes[anchor.id] = tracked

            if debug {
                // Debug: create translucent cover overlay
                let planeContainer = Entity()
                planeContainer.name = "surface_\(anchor.id)"
                let extent = anchor.geometry.extent
                let worldTransform = anchor.originFromAnchorTransform * extent.anchorFromExtentTransform
                planeContainer.setTransformMatrix(worldTransform, relativeTo: nil)
                rootEntity.addChild(planeContainer)

                let mesh = MeshResource.generatePlane(width: 1, depth: 1)
                let material = makeOverlayMaterial(for: anchor.surfaceClassification)
                let coverModel = ModelEntity(mesh: mesh, materials: [material])
                coverModel.name = "coverModel"
                coverModel.scale = SIMD3<Float>(extent.width, 1.0, extent.height)
                coverModel.orientation = simd_quatf(angle: .pi / 2, axis: [1, 0, 0])
                planeContainer.addChild(coverModel)
            }
            fallthrough

        case .updated:
            let newExtent2D = SIMD2(anchor.geometry.extent.width, anchor.geometry.extent.height)
            if var plane = trackedPlanes[anchor.id] {
                plane.anchor = anchor
                plane.lastExtent = newExtent2D

                // Stability logic
                let oldArea = plane.lastExtent.x * plane.lastExtent.y
                let newArea = newExtent2D.x * newExtent2D.y
                let epsilon: Float = 0.0001
                let relativeChange = abs(newArea - oldArea) / max(oldArea, epsilon)

                if relativeChange < stabilityThreshold {
                    if now - plane.lastUpdateTime >= stabilityTime {
                        plane.isStable = true
                    }
                } else {
                    plane.isStable = false
                    plane.lastUpdateTime = now
                }

                plane.lastExtent = newExtent2D
                trackedPlanes[anchor.id] = plane
            } else {
                trackedPlanes[anchor.id] = TrackedPlane(anchor: anchor,
                                                        lastUpdateTime: now,
                                                        lastExtent: newExtent2D)
            }

            // Too small — remove cover if it existed, then skip
            if area < minPlaneArea {
                if let container = rootEntity.findEntity(named: "surface_\(anchor.id)") {
                    container.removeFromParent()
                }
                return
            }

            if debug {
                // Debug: update or create the surface cover
                let extent = anchor.geometry.extent
                let worldTransform = anchor.originFromAnchorTransform * extent.anchorFromExtentTransform

                if let container = rootEntity.findEntity(named: "surface_\(anchor.id)") {
                    container.setTransformMatrix(worldTransform, relativeTo: nil)
                    if let coverModel = container.findEntity(named: "coverModel") as? ModelEntity {
                        coverModel.scale = SIMD3<Float>(extent.width, 1.0, extent.height)
                        coverModel.orientation = simd_quatf(angle: .pi / 2, axis: [1, 0, 0])
                    }
                } else {
                    let planeContainer = Entity()
                    planeContainer.name = "surface_\(anchor.id)"
                    planeContainer.setTransformMatrix(worldTransform, relativeTo: nil)
                    rootEntity.addChild(planeContainer)

                    let mesh = MeshResource.generatePlane(width: 1, depth: 1)
                    let material = makeOverlayMaterial(for: anchor.surfaceClassification)
                    let coverModel = ModelEntity(mesh: mesh, materials: [material])
                    coverModel.name = "coverModel"
                    coverModel.scale = SIMD3<Float>(extent.width, 1.0, extent.height)
                    coverModel.orientation = simd_quatf(angle: .pi / 2, axis: [1, 0, 0])
                    planeContainer.addChild(coverModel)
                }
            } else {
                // Production: spawn corals once the plane is stable
                if var plane = trackedPlanes[anchor.id], plane.isStable && !plane.hasSpawned {
                    plane.hasSpawned = true
                    trackedPlanes[anchor.id] = plane
                    let planeSnapshot = plane
                    Task {
                        await placeObjectsSequentially(on: planeSnapshot)
                    }
                }
            }

        default:
            return
        }
    }

    // MARK: - Mesh updates

    func handleMeshUpdate(_ anchorUpdate: AnchorUpdate<MeshAnchor>) {
        let anchor = anchorUpdate.anchor

        switch anchorUpdate.event {
        case .added, .updated:
            updateOcclusionMesh(for: anchor)
            if debug {
                updateMeshVisualization(for: anchor)
            }
        case .removed:
            if let entity = occlusionMeshEntities.removeValue(forKey: anchor.id) {
                entity.removeFromParent()
            }
            if let entity = meshEntities.removeValue(forKey: anchor.id) {
                entity.removeFromParent()
            }
        default:
            break
        }
    }

    // MARK: - Occlusion mesh (production mode)

    private static let occlusionExcluded: Set<MeshAnchor.MeshClassification> = [
        .wall, .window, .ceiling
    ]

    private func updateOcclusionMesh(for anchor: MeshAnchor) {
        if let old = occlusionMeshEntities.removeValue(forKey: anchor.id) {
            old.removeFromParent()
        }

        let geometry = anchor.geometry
        let vertices = geometry.vertices.asSIMD3(ofType: Float.self)
        let faceCount = geometry.faces.count
        let indexCount = geometry.faces.primitive.indexCount
        let allIndices = geometry.faces.asInt32Array()

        var positions: [SIMD3<Float>] = []
        var triangleIndices: [UInt32] = []

        if let classifications = geometry.classifications {
            let classBuffer = classifications.buffer.contents()
                .advanced(by: classifications.offset)

            for faceIdx in 0..<faceCount {
                let classValue = classBuffer
                    .advanced(by: classifications.stride * faceIdx)
                    .assumingMemoryBound(to: UInt8.self).pointee
                let classification = MeshAnchor.MeshClassification(rawValue: Int(classValue)) ?? .none

                guard !Self.occlusionExcluded.contains(classification) else { continue }

                let baseIndex = UInt32(positions.count)
                for i in 0..<indexCount {
                    let vertIdx = Int(allIndices[faceIdx * indexCount + i])
                    positions.append(vertices[vertIdx])
                    triangleIndices.append(baseIndex + UInt32(i))
                }
            }
        } else {
            // No classification data — include all faces
            for faceIdx in 0..<faceCount {
                let baseIndex = UInt32(positions.count)
                for i in 0..<indexCount {
                    let vertIdx = Int(allIndices[faceIdx * indexCount + i])
                    positions.append(vertices[vertIdx])
                    triangleIndices.append(baseIndex + UInt32(i))
                }
            }
        }

        guard !positions.isEmpty else { return }

        var descriptor = MeshDescriptor(name: "occlusion_\(anchor.id)")
        descriptor.positions = MeshBuffers.Positions(positions)
        descriptor.primitives = .triangles(triangleIndices)

        guard let meshResource = try? MeshResource.generate(from: [descriptor]) else { return }

        let entity = ModelEntity(mesh: meshResource, materials: [OcclusionMaterial()])
        entity.setTransformMatrix(anchor.originFromAnchorTransform, relativeTo: nil)
        rootEntity.addChild(entity)
        occlusionMeshEntities[anchor.id] = entity
    }

    // MARK: - Classification-colored mesh visualization (debug mode)

    private static let classificationColors: [MeshAnchor.MeshClassification: UIColor] = [
        .floor:   .cyan,
        .wall:    .blue,
        .ceiling: .gray,
        .table:   .green,
        .seat:    .yellow,
        .door:    .brown,
        .window:  .purple,
        .none:    .red,
    ]

    private func updateMeshVisualization(for anchor: MeshAnchor) {
        // Remove old entity for this anchor
        if let old = meshEntities.removeValue(forKey: anchor.id) {
            old.removeFromParent()
        }

        let geometry = anchor.geometry
        let vertices = geometry.vertices.asSIMD3(ofType: Float.self)
        let normals = geometry.normals.asSIMD3(ofType: Float.self)
        let faceCount = geometry.faces.count
        let indexCount = geometry.faces.primitive.indexCount  // 3 for triangles
        let allIndices = geometry.faces.asInt32Array()

        // Group faces by classification
        var facesByClass: [MeshAnchor.MeshClassification: [Int]] = [:]

        if let classifications = geometry.classifications {
            let classBuffer = classifications.buffer.contents()
                .advanced(by: classifications.offset)

            for faceIdx in 0..<faceCount {
                let classValue = classBuffer
                    .advanced(by: classifications.stride * faceIdx)
                    .assumingMemoryBound(to: UInt8.self).pointee
                let classification = MeshAnchor.MeshClassification(rawValue: Int(classValue)) ?? .none
                facesByClass[classification, default: []].append(faceIdx)
            }
        } else {
            // No classification data — group all faces as .none
            facesByClass[.none] = Array(0..<faceCount)
        }

        // Container entity positioned at the mesh anchor's world transform
        let container = Entity()
        container.setTransformMatrix(anchor.originFromAnchorTransform, relativeTo: nil)

        // Build a separate ModelEntity per classification with its own colored material
        for (classification, faceIndices) in facesByClass {
            // Duplicate vertices per face for clean separation
            var positions: [SIMD3<Float>] = []
            var faceNormals: [SIMD3<Float>] = []
            var triangleIndices: [UInt32] = []

            for faceIdx in faceIndices {
                let baseIndex = UInt32(positions.count)
                for i in 0..<indexCount {
                    let vertIdx = Int(allIndices[faceIdx * indexCount + i])
                    positions.append(vertices[vertIdx])
                    faceNormals.append(normals[vertIdx])
                    triangleIndices.append(baseIndex + UInt32(i))
                }
            }

            var descriptor = MeshDescriptor(name: "class_\(classification.rawValue)")
            descriptor.positions = MeshBuffers.Positions(positions)
            descriptor.normals = MeshBuffers.Normals(faceNormals)
            descriptor.primitives = .triangles(triangleIndices)

            guard let meshResource = try? MeshResource.generate(from: [descriptor]) else { continue }

            let tint = Self.classificationColors[classification] ?? .red
            var material = UnlitMaterial()
            material.color = .init(tint: tint.withAlphaComponent(0.35))
            material.blending = .transparent(opacity: .init(floatLiteral: 0.35))

            let entity = ModelEntity(mesh: meshResource, materials: [material])
            container.addChild(entity)
        }

        // We store the container as a ModelEntity placeholder — use a dummy
        // Actually store as Entity and cast. For simplicity, wrap in a ModelEntity.
        let wrapper = ModelEntity()
        for child in container.children {
            wrapper.addChild(child)
        }
        wrapper.setTransformMatrix(anchor.originFromAnchorTransform, relativeTo: nil)

        rootEntity.addChild(wrapper)
        meshEntities[anchor.id] = wrapper
    }

    // MARK: - Coral placement (production mode)

    private func placeObjectsSequentially(on trackedPlane: TrackedPlane) async {
        guard let objects = appState?.models.values else { return }
        let anchor = trackedPlane.anchor
        let extent = anchor.geometry.extent

        let anchorParent = Entity()
        let trueCenter = anchor.originFromAnchorTransform * extent.anchorFromExtentTransform
        anchorParent.setTransformMatrix(trueCenter, relativeTo: nil)
        rootEntity.addChild(anchorParent)

        for object in objects {
            let descriptor = object.descriptor
            let planeDensity = planeTypeDensities[
                trackedPlane.anchor.surfaceClassification,
                default: 0.5
            ]
            let planeArea = trackedPlane.area()
            let finalCount = Int(planeArea * descriptor.density * planeDensity)

            for _ in 0..<finalCount {
                let x = Float.random(in: -extent.width / 2...extent.width / 2)
                let y = Float.random(in: -extent.height / 2...extent.height / 2)
                let localPos = SIMD3<Float>(x, y, 0.01)

                guard let staticObject = appState?.models[descriptor.fileName] else { continue }
                let coral = StaticPlacedObject(descriptor: descriptor, renderContentToClone: staticObject.renderContent)
                coral.name = UUID().uuidString
                coral.position = localPos
                anchorParent.addChild(coral)
                self.spawnedCorals.append(coral)

                let targetSizeInMeters = Float.random(in: descriptor.minScale...descriptor.maxScale)
                let modelExtents = coral.renderContent.visualBounds(relativeTo: nil).extents
                let largestDimension = max(modelExtents.x, modelExtents.y, modelExtents.z)
                let scaleFactor = targetSizeInMeters / largestDimension

                let finalRot = Float.random(in: 0...(2 * .pi))
                animateCoralGrowthWithRotation(coral, targetScale: scaleFactor, finalRotation: finalRot)

                try? await Task.sleep(nanoseconds: 100_000_000)
            }
        }
    }

    private func animateCoralGrowthWithRotation(_ coral: Entity, targetScale: Float, finalRotation: Float) {
        let standUpRotation = simd_quatf(angle: .pi / 2, axis: [1, 0, 0])
        let spinRotation = simd_quatf(angle: finalRotation, axis: [0, 0, 1])
        let combinedFinalRotation = spinRotation * standUpRotation

        let preSpin = simd_quatf(angle: finalRotation - .pi/2, axis: [0, 0, 1]) * standUpRotation
        coral.transform.scale = .zero
        coral.transform.rotation = preSpin

        var finalTransform = coral.transform
        finalTransform.scale = [targetScale, targetScale, targetScale]
        finalTransform.rotation = combinedFinalRotation

        coral.move(to: finalTransform,
                   relativeTo: coral.parent,
                   duration: Double.random(in: 1.0...2.0),
                   timingFunction: .easeInOut)
    }
}

extension PlacementManager {
    @MainActor
    func run(function: () async -> Void, withFrequency hz: UInt64) async {
        while true {
            if Task.isCancelled {
                return
            }
            let nanoSecondsToSleep: UInt64 = NSEC_PER_SEC / hz
            do {
                try await Task.sleep(nanoseconds: nanoSecondsToSleep)
            } catch {
                return
            }
            await function()
        }
    }
}
