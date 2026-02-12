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

@Observable
@MainActor
final class PathManager {
    public var rootEntity: Entity
    private var appState: AppState?
    public let debug = false
    
    // Room, World, and Scene Tracking
    private var currentRoomID: Optional<UUID> = nil
    /// A dictionary that contains `RoomAnchor` structures.
    private var roomEntity: Optional<Entity> = nil
    // from tutorial:
    private var roomAnchors = [UUID: RoomAnchor]()
    //    /// A dictionary that contains `WorldAnchor` structures.
    //    private var worldAnchors = [UUID: WorldAnchor]()
    //    /// A dictionary that contains `ModelEntity` structures for room anchors.
    //    private var roomEntities = [UUID: ModelEntity]()
    //    // Material the app applies to room entities to show occlusion effects.
    //    private let occlusionMaterial = OcclusionMaterial()
    
    
//    // Adjust these
//    private let stabilityThreshold: Float = 0.05       // 5% change in size
//    private let stabilityTime: TimeInterval = 0.5      // seconds
//    private let placementOffset: Float = 0.01          // y-offset above plane
//    private let planeTypeDensities: [SurfaceClassification : Float] = [
//        .floor : 0.05,
//        .table : 1.0
//    ]
    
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
        
        guard anchor.id == currentRoomID else { return }

        switch anchorUpdate.event {
        case .added:
            // 2. Add anchor to roomAnchors
            roomAnchors[anchor.id] = anchor
            
            // 2.5 Spawn the object for the first time
//            let entity = ModelEntity(mesh: .generateBox(size: 0.1), materials: [SimpleMaterial(color: .blue, isMetallic: true)])
//            entity.position =  SIMD3<Float>(Float.random(in: 0.5...10.0), Float.random(in: 0.0...5.0), Float.random(in: 0.5...10.0))
//            
//            // recalculate position until it's in the room
//            while(!roomAnchors[currentRoomID!]!.contains(entity.position)) {
//                entity.position =  SIMD3<Float>(Float.random(in: 0.5...10.0), Float.random(in: 0.0...5.0), Float.random(in: 0.5...10.0))
//            }
            
            if let entity = try? await Entity(named: "Clownfish_Animated", in: realityKitContentBundle) {
                entity.position =  SIMD3<Float>(Float.random(in: 0.5...10.0), Float.random(in: 0.0...5.0), Float.random(in: 0.5...10.0))
                entity.transform.scale = SIMD3<Float>(0.05, 0.05, 0.05)
                
                // recalculate position until it's in the room
                while(!roomAnchors[currentRoomID!]!.contains(entity.position)) {
                    entity.position =  SIMD3<Float>(Float.random(in: 0.5...10.0), Float.random(in: 0.0...5.0), Float.random(in: 0.5...10.0))
                }
                
                if (!entity.availableAnimations.isEmpty) {
                    let swim_anim = entity.playAnimation(entity.availableAnimations[0].repeat())
                    swim_anim.speed = 2.0 // play around with this!
                }
                
                self.rootEntity.addChild(entity)
                
                Task {
                    await pathfinding(entity)
                }
            }
            
//            self.rootEntity.addChild(entity)
//            
//            Task {
//                await pathfinding(entity)
//            }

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
    
    func pathfinding(_ entity: Entity) async {
        while (!Task.isCancelled) {
            var finalTransform = entity.transform
            // var initialRotation = entity.transform.rotation
            
            // calculate a random target position
            finalTransform = Transform(translation: SIMD3<Float>(Float.random(in: 0.5...5.0), finalTransform.translation.y, Float.random(in: 0.5...5.0)))
            
            // recalculate next point until it's within the room and the angle of rotation isn't too jarring
            while(!roomAnchors[currentRoomID!]!.contains(finalTransform.translation)) {
                finalTransform = entity.transform
                
                finalTransform = Transform(translation: SIMD3<Float>(Float.random(in: -5.0...5.0), finalTransform.translation.y, Float.random(in: -5.0...5.0)))
            }
            
            // unit vector pointing from current position to target position
            let direction = normalize(finalTransform.translation - entity.transform.translation)
            
            var rotatedTransform = entity.transform
            rotatedTransform.rotation = simd_quatf(from: SIMD3<Float>(0,0,1), to: direction)
            
            let rotateDuration = Double.random(in: 0.5...2.0)
            
            entity.move(to: rotatedTransform,
                        relativeTo: entity.parent,
                        duration: rotateDuration,
                        timingFunction: .easeIn)
            
            try? await Task.sleep(nanoseconds: UInt64(rotateDuration * 1_000_000_000))            
            
            finalTransform.rotation = rotatedTransform.rotation
            
            let moveDuration = Double.random(in: 1.0...8.0)
            
            entity.move(to: finalTransform,
                       relativeTo: entity.parent,
                       duration: moveDuration,
                       timingFunction: .easeOut)
            try? await Task.sleep(nanoseconds: UInt64(moveDuration * 1_000_000_000))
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
