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
    let anchor: PlaneAnchor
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
    
    // Adjust these
    private let stabilityThreshold: Float = 0.02       // 2cm change in area
    private let stabilityTime: TimeInterval = 1.0      // seconds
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
        
        if anchorUpdate.event == .removed {
            trackedPlanes.removeValue(forKey: anchor.id)
            return
        }
        
        let extent = SIMD2(anchor.geometry.extent.width, anchor.geometry.extent.height)
        
        
        if anchorUpdate.event == .added {
            let tracked = TrackedPlane(anchor: anchor,
                                           lastUpdateTime: now,
                                           lastExtent: extent)
                trackedPlanes[anchor.id] = tracked

                // 1. Create a container that sits exactly at the Anchor's origin
                let planeContainer = Entity()
                planeContainer.name = "debug_\(anchor.id)"
                
                // Using the matrix ensures the container is rotated exactly like the floor
                planeContainer.setTransformMatrix(anchor.originFromAnchorTransform, relativeTo: nil)
                rootEntity.addChild(planeContainer)

                // 2. Generate the mesh using the anchor's extent
//                let mesh = MeshResource.generatePlane(width: extent.x, depth: extent.y)
//                let material = UnlitMaterial(color: .blue.withAlphaComponent(0.3))
//                let debugModel = ModelEntity(mesh: mesh, materials: [material])
                
                // IMPORTANT: Add the model as a child of the container.
                // Do NOT give the model a position or rotation; it should stay at [0,0,0]
                // relative to the container so it aligns with the anchor origin.
//                planeContainer.addChild(debugModel)
                
                return
        }
        
        let planeArea = anchor.geometry.extent.width * anchor.geometry.extent.height
        var trackedPlane = trackedPlanes[anchor.id]!;
        
        let areaChange = abs(planeArea - trackedPlane.area())
        // ... inside the update logic
        if areaChange < stabilityThreshold {
            if now - trackedPlane.lastUpdateTime >= stabilityTime {
                trackedPlane.isStable = true
            }
        } else {
            trackedPlane.isStable = false
            trackedPlane.lastUpdateTime = now
        }
        
        // ONLY spawn if it's stable and we haven't spawned here yet
        if trackedPlane.isStable && !trackedPlane.hasSpawned {
            trackedPlane.hasSpawned = true
            trackedPlanes[anchor.id] = trackedPlane // Save state immediately
            
            await placeObjects(on: trackedPlane)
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
            let finalCount = Int(descriptor.density * planeArea * planeDensity)
            
            for _ in 0..<finalCount {
                var attempts = 0
                var localPos: SIMD3<Float> = .zero
                
                repeat {
                    // Randomize within the 2D bounds of the plane
                    let x = Float.random(in: -extent.width/2...extent.width/2)
                    let z = Float.random(in: -extent.height/2...extent.height/2)
                    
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
