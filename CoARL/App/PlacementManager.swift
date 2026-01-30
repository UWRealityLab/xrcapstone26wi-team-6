import Foundation
import RealityKit
import ARKit
import SwiftUI

struct ModelDescriptor {
    let fileName: String
    let displayName: String
    let percentage: Float    // 0-1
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
        
        // Temporary debug code inside handlePlaneUpdate (after .added)
        let debugPlane = ModelEntity(mesh: .generatePlane(width: extent.x, depth: extent.y),
                                     materials: [UnlitMaterial(color: .blue.withAlphaComponent(0.3))])
        debugPlane.position = anchor.originFromAnchorTransform.translation
        rootEntity.addChild(debugPlane)
        // end Debug
        
        if anchorUpdate.event == .added {
            let tracked = TrackedPlane(anchor: anchor,
                                               lastUpdateTime: now,
                                               lastExtent: extent)
                    trackedPlanes[anchor.id] = tracked
            trackedPlanes[anchor.id] = tracked
                
            // DEBUG VISUALIZER
            let mesh = MeshResource.generatePlane(width: extent.x, depth: extent.y)
            let material = UnlitMaterial(color: .blue.withAlphaComponent(0.3))
            let debugEntity = ModelEntity(mesh: mesh, materials: [material])
            debugEntity.name = "debug_\(anchor.id)" // Give it a name to find it later
            
            // Match the anchor's transform
            debugEntity.transform = Transform(matrix: anchor.originFromAnchorTransform)
            rootEntity.addChild(debugEntity)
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
//        if areaChange < stabilityThreshold {
//            if now - trackedPlane.lastUpdateTime >= stabilityTime {
//                trackedPlane.isStable = true
//            }
//        } else {
//            trackedPlane.isStable = false
//            trackedPlane.lastUpdateTime = now
//        }
//        trackedPlane.lastExtent = extent
//
//        if trackedPlane.isStable {
//            await placeObjects(on: trackedPlane)
//        }
    }

    
    private func placeObjects(on trackedPlane: TrackedPlane) async {
        guard let objects = appState?.models.values else { return }
        
        // Pull the trackedPlane from the dictionary to ensure we update the actual stored version
        guard var tracked = trackedPlanes[trackedPlane.anchor.id] else { return }

        let planeExtent = tracked.anchor.geometry.extent
        let planeArea = planeExtent.width * planeExtent.height // or your area() method
        let placementOffset: Float = 0.01 // small gap above plane

        for object in objects {
            let descriptor = object.descriptor
            let objectCount = Int(descriptor.density * planeArea * descriptor.percentage)
            
            for _ in 0..<objectCount {
                var attempts = 0
                var worldPosition: SIMD3<Float>
                
                repeat {
                    let x = Float.random(in: -planeExtent.width/2...planeExtent.width/2)
                    let z = Float.random(in: -planeExtent.height/2...planeExtent.height/2)
                    worldPosition = tracked.anchor.originFromAnchorTransform.translation + SIMD3(x, placementOffset, z)
                    attempts += 1
                } while tracked.placedPositions.contains(where: { distance($0, worldPosition) < 0.05 }) && attempts < 10

                // Skip if we failed to find a free spot after 10 tries
                if attempts >= 10 { continue }

                // Materialize the model entity
                guard let staticOject = appState?.models[descriptor.fileName] else {continue}
                
                let spawnedObject = StaticPlacedObject(descriptor: descriptor, renderContentToClone: staticOject.renderContent)
                spawnedObject.position = worldPosition
                spawnedObject.orientation = trackedPlane.anchor.originFromAnchorTransform.rotation
                rootEntity.addChild(spawnedObject)

                
                // Apply random scale
//                let scale = Float.random(in: descriptor.minScale...descriptor.maxScale)
//                object.scale = [scale, scale, scale]
                // Get the size of the model in meters along its largest axis
                let modelExtents = spawnedObject.renderContent.visualBounds(relativeTo: nil).extents
                let largestDimension = max(modelExtents.x, modelExtents.y, modelExtents.z)

                // Pick a random desired size in meters
                let targetSize = Float.random(in: descriptor.minScale...descriptor.maxScale)

                // Compute the uniform scale factor to reach that target size
                let scaleFactor = targetSize / largestDimension

                // Apply uniform scale
                spawnedObject.scale = [scaleFactor, scaleFactor, scaleFactor]

                
                spawnedObject.position = worldPosition
                spawnedObject.orientation = tracked.anchor.originFromAnchorTransform.rotation
                rootEntity.addChild(spawnedObject)
                
                // Track placement
                tracked.placedPositions.append(worldPosition)
            }
        }

        // Save updated trackedPlane back to dictionary
        trackedPlanes[tracked.anchor.id] = tracked
    }

}


