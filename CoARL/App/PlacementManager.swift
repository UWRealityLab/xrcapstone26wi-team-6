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
    var placedPositions: [SIMD3<Float>] = []
    
    func area() -> Float {
        return lastExtent.x * lastExtent.y
    }
}

@Observable
@MainActor
final class PlacementManager {
    private var trackedPlanes: [UUID: TrackedPlane] = [:]
    public var rootEntity: Entity
    private var appState: AppState?
    public let debug = false
    
    // Adjust these
    private let stabilityThreshold: Float = 0.05       // 5% change in size
    private let stabilityTime: TimeInterval = 0.5      // seconds
    private let placementOffset: Float = 0.01          // y-offset above plane
    private let planeTypeDensities: [SurfaceClassification : Float] = [
        .floor : 0.05,
        .table : 1.0
    ]
    
    init(appState: AppState?) {
        let root = Entity()
        self.rootEntity = root
        self.appState = appState
    }

    func handlePlaneUpdate(_ anchorUpdate: AnchorUpdate<PlaneAnchor>) async {
        let now = CACurrentMediaTime()
        let anchor = anchorUpdate.anchor

        switch anchorUpdate.event {
        case .removed:
            trackedPlanes.removeValue(forKey: anchor.id)
            return

        case .added:
            let extent2D = SIMD2(anchor.geometry.extent.width, anchor.geometry.extent.height)
            let tracked = TrackedPlane(anchor: anchor,
                                       lastUpdateTime: now,
                                       lastExtent: extent2D)
            trackedPlanes[anchor.id] = tracked

            if (debug) {
                let planeContainer = Entity()
                planeContainer.name = "debug_\(anchor.id)"
                planeContainer.setTransformMatrix(anchor.originFromAnchorTransform, relativeTo: nil)
                rootEntity.addChild(planeContainer)

                // Create a unit plane and scale it to the current extent
                let mesh = MeshResource.generatePlane(width: 1, depth: 1)
                let material = UnlitMaterial(color: .blue.withAlphaComponent(0.1))
                let debugModel = ModelEntity(mesh: mesh, materials: [material])
                
                debugModel.name = "debugModel"
                debugModel.scale = [extent2D.x, 1, extent2D.y]
                debugModel.orientation = simd_quatf(angle: .pi / 2, axis: [1, 0, 0])
                
                planeContainer.addChild(debugModel)
            }
            fallthrough

        case .updated:
            // 1) Get the current tracked plane
            guard var plane = trackedPlanes[anchor.id] else {
                // If we missed the add, initialize defensively
                let extent2D = SIMD2(anchor.geometry.extent.width, anchor.geometry.extent.height)
                trackedPlanes[anchor.id] = TrackedPlane(anchor: anchor,
                                                        lastUpdateTime: now,
                                                        lastExtent: extent2D)
                return
            }

            // 2) Update anchor transform AND extent
            plane.anchor = anchor
            let newExtent2D = SIMD2(anchor.geometry.extent.width, anchor.geometry.extent.height)

            // 3) Stability logic: compare old vs new area
            let oldArea = plane.lastExtent.x * plane.lastExtent.y
            let newArea = newExtent2D.x * newExtent2D.y
            let epsilon: Float = 0.0001 // avoid division by zero
            let relativeChange = abs(newArea - oldArea) / max(oldArea, epsilon)

            if relativeChange < stabilityThreshold {
                if now - plane.lastUpdateTime >= stabilityTime {
                    plane.isStable = true
                }
            } else {
                plane.isStable = false
                plane.lastUpdateTime = now
            }
            
            let extent = anchor.geometry.extent
            // Current width and height from the new Extent struct
            let currentWidth = extent.width
            let currentHeight = extent.height
            if (debug) {
                if let container = rootEntity.findEntity(named: "debug_\(anchor.id)") {
                    // 1. Calculate the 'True Center' transform
                    // We multiply the anchor's world transform by the extent's relative transform
                    let worldTransform = anchor.originFromAnchorTransform * extent.anchorFromExtentTransform
                    container.setTransformMatrix(worldTransform, relativeTo: nil)

                    if let modelEntity = container.findEntity(named: "debugModel") as? ModelEntity {
                        // 2. Scale the unit mesh (1x1) to the current width/height
                        // In visionOS planes, width is X and height is Z (depth)
                        modelEntity.scale = SIMD3<Float>(currentWidth, 1.0, currentHeight)
                        modelEntity.orientation = simd_quatf(angle: .pi / 2, axis: [1, 0, 0])
                    }
                }
            }

            // 4) Persist the new extent
            plane.lastExtent = newExtent2D

            // 5) Write back the mutated struct
            trackedPlanes[anchor.id] = plane

            // 6) Spawn once when stable
            if plane.isStable && !plane.hasSpawned {
                plane.hasSpawned = true
                trackedPlanes[anchor.id] = plane
                await placeObjects(on: plane)
            }
        default:
            return
        }
    }

    private func placeObjects(on trackedPlane: TrackedPlane) async {
        guard let objects = appState?.models.values else { return }
        let anchor = trackedPlane.anchor
        
        // 1. Create a parent entity and align it to the anchor's world transform.
        // We use the full matrix to ensure it's positioned and rotated correctly in the room.
        let anchorParent = Entity()
        anchorParent.setTransformMatrix(anchor.originFromAnchorTransform, relativeTo: nil)
        rootEntity.addChild(anchorParent)
        
        // 2. Calculate the center manually since .center isn't available.
        // The geometry.extent is a SIMD3 where x and z are the plane surface.
        // The center of the plane in local space is (0,0,0) IF the anchor is centered,
        // but usually, we need to look at the geometry's bounding box.
        // For most visionOS PlaneAnchors, the extent is centered on the anchor's local origin.
        let extent = anchor.geometry.extent
        
        let planeArea = extent.width * extent.height
        
        for object in objects {
            let descriptor = object.descriptor
            let planeDensity = planeTypeDensities[
                trackedPlane.anchor.surfaceClassification,
                default: 0.5
            ]
            let finalCount = Int(planeArea * descriptor.density * planeDensity)
            
            for _ in 0..<finalCount {
                var attempts = 0
                var localPos: SIMD3<Float> = .zero
                
                repeat {
                    // Randomize within the 2D bounds of the plane
                    let x = Float.random(in: -extent.width / 2...extent.width / 2)
                    let z = Float.random(in: -extent.height / 2...extent.height / 2)
                    
                    // On Vision Pro planes, Y is the "up" axis relative to the anchor
                    localPos = SIMD3(x, 0, z)
                    attempts += 1
                } while trackedPlane.placedPositions.contains(where: { distance($0, localPos) < 0.1 }) && attempts < 10
                
                if attempts >= 10 { continue }
                
                guard let staticObject = appState?.models[descriptor.fileName] else { continue }
                let spawnedObject = StaticPlacedObject(descriptor: descriptor,
                                                       renderContentToClone: staticObject.renderContent)
                
                // Scaling logic
                // Get the size of the model in meters
                let modelExtents = spawnedObject.renderContent.visualBounds(relativeTo: nil).extents
                let largestDimension = max(modelExtents.x, modelExtents.y, modelExtents.z)

                // Use the descriptor's min/max scale (e.g., 0.1 to 0.3 meters)
                let targetSizeInMeters = Float.random(in: descriptor.minScale...descriptor.maxScale)

                // If the model is 10m tall and we want it 0.2m, scaleFactor is 0.02
                let scaleFactor = targetSizeInMeters / largestDimension
                spawnedObject.scale = [scaleFactor, scaleFactor, scaleFactor]
                
                // Position with the Apple-recommended 1cm gap to prevent Z-fighting
                spawnedObject.position = localPos + [0, 0.01, 0]
                
                // Random Y-axis rotation
                let randomRotation = Float.random(in: 0...(2 * .pi))
                spawnedObject.orientation = simd_quatf(angle: randomRotation, axis: [0, 1, 0])
                
                // Add directly to the anchorParent
                anchorParent.addChild(spawnedObject)
                
                await Task.yield()
            }
        }
    }
}

extension PlacementManager {
    /// Run a given function at an approximate frequency.
    ///
    /// > Note: This method doesn’t take into account the time it takes to run the given function itself.
    @MainActor
    func run(function: () async -> Void, withFrequency hz: UInt64) async {
        while true {
            if Task.isCancelled {
                return
            }
            
            // Sleep for 1 s / hz before calling the function.
            let nanoSecondsToSleep: UInt64 = NSEC_PER_SEC / hz
            do {
                try await Task.sleep(nanoseconds: nanoSecondsToSleep)
            } catch {
                // Sleep fails when the Task is cancelled. Exit the loop.
                return
            }
            
            await function()
        }
    }
}
