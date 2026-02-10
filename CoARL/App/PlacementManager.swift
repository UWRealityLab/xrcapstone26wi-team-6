import Foundation
import RealityKit
import RealityKitContent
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

let yAxis: SIMD3<Float> = [0, 1, 0]

let orbit = OrbitAnimation(
    name: "orbit",
    duration: 5,
    axis: yAxis,
    spinClockwise: false,
    orientToPath: true,
    rotationCount: 1,
    bindTarget: .transform,
    isAdditive: true
)

@Observable
@MainActor
final class PlacementManager {
    private var trackedPlanes: [UUID: TrackedPlane] = [:]
    private var spawnedCorals: [Entity] = []
    public var rootEntity: Entity
    private var appState: AppState?
    public let debug = false
    
    // Room, World, and Scene Tracking
    private var currentRoomID: Optional<UUID> = nil
    /// A dictionary that contains `RoomAnchor` structures.
    private var roomEntity: Optional<Entity> = nil
    // from tutorial:
    //    private var roomAnchors = [UUID: RoomAnchor]()
    //    /// A dictionary that contains `WorldAnchor` structures.
    //    private var worldAnchors = [UUID: WorldAnchor]()
    //    /// A dictionary that contains `ModelEntity` structures for room anchors.
    //    private var roomEntities = [UUID: ModelEntity]()
    //    // Material the app applies to room entities to show occlusion effects.
    //    private let occlusionMaterial = OcclusionMaterial()
    
    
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
        return // TODO: REMOVE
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
                
                Task {
                    await placeObjectsSequentially(on: plane)
                }
            }

        default:
            return
        }
    }
    
    func handleRoomUpdate(_ anchorUpdate: AnchorUpdate<RoomAnchor>) async throws {
            let anchor = anchorUpdate.anchor
            
            // 1. Logic to lock onto the first valid "current" room
            if self.currentRoomID == nil && anchor.isCurrentRoom {
                self.currentRoomID = anchor.id
            }
            
            guard anchor.id == currentRoomID else { return }

            switch anchorUpdate.event {
            case .added:
//                throw fatalError("FOUND ROOM")
                // 2. Spawn the object for the first time
//                let entity = ModelEntity(mesh: .generateSphere(radius: 1), materials: [SimpleMaterial(color: .blue, isMetallic: true)])
                let orbitAnim = try AnimationResource.generate(with: orbit)
                if let entity = try? await Entity(named: "Fish_Animated", in: realityKitContentBundle) {
                    self.rootEntity.addChild(entity)
                    self.roomEntity = entity
                    entity.scale = SIMD3<Float>(0.00001, 0.00001, 0.00001)
                    entity.position = SIMD3<Float>(0, 1.0, 0)
                    // Set the initial transform based on the anchor
                    self.updateEntityTransform(entity, to: anchor)
                    entity.playAnimation(orbitAnim.repeat())
                    if (!entity.availableAnimations.isEmpty) {
                        entity.playAnimation(entity.availableAnimations[0].repeat())
                    }
                }
            case .updated:
                // 3. Keep the object synced with the room's refined position
                if let entity = self.roomEntity {
                    self.updateEntityTransform(entity, to: anchor)
                }
                
            case .removed:
                self.roomEntity?.removeFromParent()
                self.currentRoomID = nil
            }
        }

    private func updateEntityTransform(_ entity: Entity, to anchor: RoomAnchor) {
            // The room anchor's transform in world space
            let roomMatrix = anchor.originFromAnchorTransform
            
            // We want to keep our 1.0m offset on the Y axis
            let offset = simd_float4x4(translation: [0, 1.0, 0])
            
            // Combine them: New World Transform = Room World Transform * Local Offset
            entity.setTransformMatrix(roomMatrix * offset, relativeTo: nil)
        }
    
    func handleSceneMeshUpdate(_ anchorUpdate: AnchorUpdate<MeshAnchor>) async {
        
    }
    
    func handleWorldUpdate(_ anchorUpdate: AnchorUpdate<WorldAnchor>) async {
        
    }
    
    private func placeObjectsSequentially(on trackedPlane: TrackedPlane) async {
        guard let objects = appState?.models.values else { return }
        let anchor = trackedPlane.anchor
        let extent = anchor.geometry.extent
        
        let anchorParent = Entity()
        // Align parent to the center of the actual mesh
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
                
                // In visionOS: X and Y are the surface, Z is 'Up'
                let localPos = SIMD3<Float>(x, y, 0.01)
                
                guard let staticObject = appState?.models[descriptor.fileName] else { continue }
                let coral = StaticPlacedObject(descriptor: descriptor, renderContentToClone: staticObject.renderContent)
                
                // SAFETY TAG: Pruner will ignore this name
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
                
                // Wait 0.1 seconds before spawning the next one
                try? await Task.sleep(nanoseconds: 100_000_000)
                
            }
        }
    }
    
    /*
    func pruneOrphanedCorals() {
        let allPlanes = Array(trackedPlanes.values.map { $0.anchor })
        
        // We iterate backwards to safely remove from the array
        for i in (0..<spawnedCorals.count).reversed() {
            let coral = spawnedCorals[i]
            
            // 1. Get the coral's current world position
            let worldTransform = coral.transformMatrix(relativeTo: nil)
            
            // 2. Use your PlaneProjector to see if it still sits on a plane
            // MaxDistance 0.05 (5cm) allows for slight tracking jitter
            let projectedTransform = PlaneProjector.project(
                point: worldTransform,
                ontoHorizontalPlaneIn: allPlanes,
                withMaxDistance: 0.05
            )
            
            // 3. If project returns nil, the coral is no longer on a valid mesh triangle
            if projectedTransform == nil {
                coral.removeFromParent()
                spawnedCorals.remove(at: i)
                print("Deleting coral: no longer supported by plane geometry.")
            }
        }
    }
     */
    
    private func animateCoralGrowthWithRotation(_ coral: Entity, targetScale: Float, finalRotation: Float) {
        // 1. The "Stand Up" rotation: Convert Y-up model to Z-up anchor
        let standUpRotation = simd_quatf(angle: .pi / 2, axis: [1, 0, 0])
        
        // 2. The "Random Spin": Rotate around the Z-axis (the table's normal)
        let spinRotation = simd_quatf(angle: finalRotation, axis: [0, 0, 1])
        
        // Combine them: First stand up, then spin
        let combinedFinalRotation = spinRotation * standUpRotation
        
        // 3. Set the Initial State (Scale 0, and maybe a bit of "pre-spin")
        let preSpin = simd_quatf(angle: finalRotation - .pi/2, axis: [0, 0, 1]) * standUpRotation
        coral.transform.scale = .zero
        coral.transform.rotation = preSpin
        
        // 4. Define the Final State
        var finalTransform = coral.transform
        finalTransform.scale = [targetScale, targetScale, targetScale]
        finalTransform.rotation = combinedFinalRotation
        
        // 5. Animate
        coral.move(to: finalTransform,
                   relativeTo: coral.parent,
                   duration: Double.random(in: 1.0...2.0),
                   timingFunction: .easeInOut)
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
