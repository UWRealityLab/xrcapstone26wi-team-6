//
//  PathManager.swift
//  CoARL
//
//  Created by catxjjin on 2/10/26.
//

import Foundation
import RealityKit
import RealityKitContent
import ARKit
import SwiftUI

struct PathDescriptor {
    var targetPoint: SIMD3<Float>
    let maxSpeed: Float
    let acceleration: Float
    let minTurnSpeed: Float
    let stopDistance: Float = 0.5
}

@Observable
@MainActor
final class PathManager {
    public var rootEntity: Entity
    private var appState: AppState?
    public let debug = false
    public let debugGazeRay = true

    // Room, World, and Scene Tracking
    private var currentRoomID: Optional<UUID> = nil
    // A dictionary that contains `RoomAnchor` structures.
    private var roomEntity: Optional<Entity> = nil
    // from tutorial:
    private var roomAnchors = [UUID: RoomAnchor]()

    // Hand + gaze grab tracking
    var worldTracking: WorldTrackingProvider?
    var handTracking: HandTrackingProvider?
    private var grabbedEntity: Entity?
    private var labeledFishEntity: Entity?
    private var gazeRayEntity: ModelEntity?
    
  
    init(appState: AppState?) {
        let root = Entity()
        self.rootEntity = root
        self.appState = appState
    }

    func handleRoomUpdate(_ anchorUpdate: AnchorUpdate<RoomAnchor>) async throws {
        // return
        let anchor = anchorUpdate.anchor
        
        // 1. Logic to lock onto the first valid "current" room
        if self.currentRoomID == nil && anchor.isCurrentRoom {
            self.currentRoomID = anchor.id
        }
        
        // TODO: add logic for switching rooms?
        // Would require assigning each fish to a specific room
        // And spawning new fish upon entering a new room
        
        guard anchor.id == currentRoomID else { return }

        switch anchorUpdate.event {
        case .added:
            // 2. Add anchor to roomAnchors
            roomAnchors[anchor.id] = anchor
            
            // test with one fish - later refine to do multiple different kinds of fish
//            if let entity = try? await Entity(named: "Clownfish_Animated", in: realityKitContentBundle) {
//                
//            }
            
            rootEntity.components.set(RoomAnchorComponent(anchor: anchor))
            
            // test with one fish - later refine to do multiple different kinds of fish
            for motionDescriptor in motionDescriptors {
                if let template = try? await Entity(named: motionDescriptor.assetName, in: realityKitContentBundle) {
                    for _ in 0..<motionDescriptor.count {
                        switch motionDescriptor.motion {
                        case .moving:
                            let fish = setUpMoving(template: template, motionDescriptor: motionDescriptor, anchor: anchor)
                            rootEntity.addChild(fish)
                        case .stationary:
                            let fish = setUpStationary(template: template, motionDescriptor: motionDescriptor, anchor: anchor)
                            rootEntity.addChild(fish)
                        case .ptp:
                            print("ptp case")
                            let fish = setUpPointToPoint(template: template, motionDescriptor: motionDescriptor, anchor: anchor)
                            rootEntity.addChild(fish)
                        default:
                            fatalError("Nope")
                        }
                        
                    }
                } else {
                    print("Could not load \( motionDescriptor.assetName )")
                }
            }
            

        case .updated:
            // 3. Keep the object synced with the room's refined position
            if let entity = self.roomEntity {
                rootEntity.components[RoomAnchorComponent.self]?.roomAnchor = anchor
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

    // MARK: - Gaze Fish Label

    func checkFishGaze() {
        if debugGazeRay { updateGazeRay() }

        let gazedFish = findGazedFish()

        // Same fish — nothing to do
        if gazedFish === labeledFishEntity { return }

        // Remove old label
        if let old = labeledFishEntity {
            removeFishLabel(from: old)
        }

        // Add new label
        if let fish = gazedFish {
            addFishLabel(to: fish)
        }

        labeledFishEntity = gazedFish
    }

    /// Returns (origin, direction) for the gaze ray based on head orientation.
    private func gazeRay() -> (origin: SIMD3<Float>, direction: SIMD3<Float>)? {
        guard let worldTracking else { return nil }
        let deviceAnchor = worldTracking.queryDeviceAnchor(atTimestamp: CACurrentMediaTime())
        guard let deviceAnchor, deviceAnchor.isTracked else { return nil }

        let headTransform = deviceAnchor.originFromAnchorTransform
        let headPos = SIMD3<Float>(headTransform.columns.3.x,
                                   headTransform.columns.3.y,
                                   headTransform.columns.3.z)
        let headForward = -SIMD3<Float>(headTransform.columns.2.x,
                                        headTransform.columns.2.y,
                                        headTransform.columns.2.z)
        return (headPos, headForward)
    }

    private func updateGazeRay() {
        guard let gaze = gazeRay() else { return }

        let rayLength: Float = 10.0

        // Create the ray entity lazily
        if gazeRayEntity == nil {
            let mesh = MeshResource.generateBox(width: 0.003, height: 0.003, depth: rayLength)
            let material = UnlitMaterial(color: .red.withAlphaComponent(0.5))
            let ray = ModelEntity(mesh: mesh, materials: [material])
            gazeRayEntity = ray
            rootEntity.addChild(ray)
        }

        guard let ray = gazeRayEntity else { return }

        // Position at midpoint of the ray
        let midpoint = gaze.origin + gaze.direction * (rayLength / 2)
        ray.position = midpoint

        // Orient so local Z aligns with gaze direction (box depth is along Z)
        ray.orientation = simd_quatf(from: SIMD3<Float>(0, 0, 1), to: gaze.direction)
    }

    private func addFishLabel(to fish: Entity) {
        let name = fish.name.isEmpty ? "Fish" : fish.name
        let textMesh = MeshResource.generateText(
            name,
            extrusionDepth: 0.001,
            font: .systemFont(ofSize: 0.04),
            containerFrame: .zero,
            alignment: .center,
            lineBreakMode: .byTruncatingTail
        )
        let material = UnlitMaterial(color: .white)
        let label = ModelEntity(mesh: textMesh, materials: [material])

        // Center the text horizontally (generateText anchors at bottom-left)
        let textBounds = textMesh.bounds
        let textWidth = textBounds.extents.x
        label.position.x = -textWidth / 2

        // Wrap in a parent so BillboardComponent rotates around the center
        let labelRoot = Entity()
        labelRoot.addChild(label)
        labelRoot.position = SIMD3<Float>(0, 0.15, 0)
        labelRoot.components.set(BillboardComponent())
        labelRoot.components.set(FishLabelComponent())

        fish.addChild(labelRoot)
    }

    private func removeFishLabel(from fish: Entity) {
        for child in fish.children {
            if child.components[FishLabelComponent.self] != nil {
                child.removeFromParent()
                return
            }
        }
    }

    // MARK: - Grab Fish with Gaze + Pinch

    func checkFishGrab() {
        guard let handTracking else { return }

        let anchors = handTracking.latestAnchors
        // Try to detect a pinch on either hand
        let pinchResult = detectPinch(left: anchors.leftHand, right: anchors.rightHand)

        if let midpoint = pinchResult {
            if let grabbed = grabbedEntity {
                // Already holding a fish — just update target position
                grabbed.components[GrabbedComponent.self]?.targetPosition = midpoint
            } else {
                // Not holding anything — try to find a fish under gaze
                if let fish = findGazedFish() {
                    grabFish(fish, at: midpoint)
                }
            }
        } else {
            // Not pinching — release if holding
            if grabbedEntity != nil {
                releaseFish()
            }
        }
    }

    /// Returns the pinch midpoint if thumb and index are close enough, nil otherwise.
    private func detectPinch(left: HandAnchor?, right: HandAnchor?) -> SIMD3<Float>? {
        for hand in [left, right] {
            guard let hand, hand.isTracked else { continue }
            guard let thumbTip = hand.handSkeleton?.joint(.thumbTip),
                  let indexTip = hand.handSkeleton?.joint(.indexFingerTip),
                  thumbTip.isTracked, indexTip.isTracked else { continue }

            let thumbWorld = hand.originFromAnchorTransform * thumbTip.anchorFromJointTransform
            let indexWorld = hand.originFromAnchorTransform * indexTip.anchorFromJointTransform

            let thumbPos = SIMD3<Float>(thumbWorld.columns.3.x, thumbWorld.columns.3.y, thumbWorld.columns.3.z)
            let indexPos = SIMD3<Float>(indexWorld.columns.3.x, indexWorld.columns.3.y, indexWorld.columns.3.z)

            let dist = simd_distance(thumbPos, indexPos)
            if dist < 0.025 {
                return (thumbPos + indexPos) / 2.0
            }
        }
        return nil
    }

    /// Raycasts along the eye gaze (or head forward) to find a fish entity.
    private func findGazedFish() -> Entity? {
        guard let gaze = gazeRay() else { return nil }

        guard let scene = rootEntity.scene else { return nil }
        let hits = scene.raycast(origin: gaze.origin,
                                 direction: gaze.direction,
                                 length: 10.0,
                                 query: .nearest,
                                 mask: CollisionGroup(rawValue: fishCollisionGroup.rawValue),
                                 relativeTo: nil)

        // Walk up the hierarchy to find an entity with a motion component
        if let hit = hits.first {
            var current: Entity? = hit.entity
            while let entity = current {
                if entity.components[SwimmingComponent.self] != nil ||
                   entity.components[PointToPointComponent.self] != nil ||
                   entity.components[StationaryComponent.self] != nil {
                    return entity
                }
                current = entity.parent
            }
        }
        return nil
    }

    private func grabFish(_ entity: Entity, at midpoint: SIMD3<Float>) {
        // Remove gaze label if present
        removeFishLabel(from: entity)
        if entity === labeledFishEntity { labeledFishEntity = nil }

        // Save previous motion type
        let previousMotion: PreviousMotionType
        if let swim = entity.components[SwimmingComponent.self] {
            previousMotion = .swimming(swim)
        } else if let ptp = entity.components[PointToPointComponent.self] {
            previousMotion = .pointToPoint(ptp)
        } else if let stat = entity.components[StationaryComponent.self] {
            previousMotion = .stationary(stat)
        } else {
            return
        }

        // Remove existing motion component so SwimmingSystem ignores it
        entity.components[SwimmingComponent.self] = nil
        entity.components[PointToPointComponent.self] = nil
        entity.components[StationaryComponent.self] = nil

        entity.components[GrabbedComponent.self] = GrabbedComponent(
            targetPosition: midpoint,
            previousMotion: previousMotion
        )
        grabbedEntity = entity
    }

    private func releaseFish() {
        guard let entity = grabbedEntity,
              let grabbed = entity.components[GrabbedComponent.self] else {
            grabbedEntity = nil
            return
        }

        entity.components[GrabbedComponent.self] = nil

        // Restore original motion, starting from current position
        switch grabbed.previousMotion {
        case .swimming(var swim):
            // Generate a fresh cubic path starting from current position
            if let roomAnchor = roomAnchors.values.first {
                let currentPos = entity.position
                let p1 = currentPos + SIMD3<Float>.random(in: -0.5...0.5)
                let p2 = randomPointInside(anchor: roomAnchor)
                let p3 = randomPointInside(anchor: roomAnchor)
                swim.p0 = currentPos
                swim.p1 = p1
                swim.p2 = p2
                swim.p3 = p3
                swim.t = 0
                swim.currentStepSpeed = Float.random(in: swim.minSpeed...swim.maxSpeed)
            }
            entity.components[SwimmingComponent.self] = swim

        case .pointToPoint(var ptp):
            // Set a new random target, reset speed
            if let roomAnchor = roomAnchors.values.first {
                ptp.targetPoint = randomPointInside(anchor: roomAnchor)
            }
            ptp.speed = 0
            entity.components[PointToPointComponent.self] = ptp

        case .stationary(let stat):
            entity.components[StationaryComponent.self] = stat
        }

        grabbedEntity = nil
    }
}

extension PathManager {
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
