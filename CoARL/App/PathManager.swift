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
    
    // Room, World, and Scene Tracking
    private var currentRoomID: Optional<UUID> = nil
    // A dictionary that contains `RoomAnchor` structures.
    private var roomEntity: Optional<Entity> = nil
    // from tutorial:
    private var roomAnchors = [UUID: RoomAnchor]()
    
    // All active paths
    // TODO: Account for different rooms?
    public var pathObjects = [MovingPathObject]()
  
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
            if let entity = try? await Entity(named: "Clownfish_Animated", in: realityKitContentBundle) {
                entity.position = SIMD3<Float>(Float.random(in: -15.0...15.0), Float.random(in: 0.0...5.0), Float.random(in: -15.0...15.0))
                entity.transform.scale = SIMD3<Float>(0.05, 0.05, 0.05)
                
                // recalculate position until it's in the room
                while(!roomAnchors[currentRoomID!]!.contains(entity.position)) {
                    entity.position =  SIMD3<Float>(Float.random(in: -15.0...15.0), Float.random(in: 0.0...5.0), Float.random(in: -15.0...15.0))
                }
                
                let descriptor = PathDescriptor(targetPoint: entity.position, maxSpeed: 1.0, acceleration: 1.2, minTurnSpeed: 0.5)
                
                let fish = MovingPathObject(pathDescriptor: descriptor, renderContentToClone: entity)
                pathObjects.append(fish)
                
                fish.renderContent.position = entity.position
                fish.renderContent.scale = [0.1,0.1,0.1]
                
                if (!fish.renderContent.availableAnimations.isEmpty) {
                    let swim_anim = fish.renderContent.playAnimation(fish.renderContent.availableAnimations[0].repeat())
                    swim_anim.speed = 2.0 // play around with this!
                }
                
                self.rootEntity.addChild(fish.renderContent)
            }
            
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
                        default:
                            fatalError("Nope")
                        }
                        
                    }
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
    
    func pathUpdate(deltaTime: Float) {
        
        // FIX ROTATION
        // Point to Point:
        // - initial phase where it's moving forward AND rotating, then just move
        // - speed up animation when turning
        // Arc movement:
        // - continuosly moving and rotating in increments
        // SLOW DOWN THE MOVEMENT
        // Periods of time wher a fish is just drifting
        // Gravitating toward coral behavior?
        // scale speed of animation based on movement distance
        
        for object in pathObjects {
            let position = object.renderContent.position
            
            // calculate distance to target
            let toTarget = object.pathDescriptor.targetPoint - position
            let distance = simd_length(toTarget)
            
            if distance <= object.pathDescriptor.stopDistance {
                // generate new random point
                var finalTransform = object.transform

                // calculate a random target position
                finalTransform = Transform(translation: SIMD3<Float>(Float.random(in: -10.0...10.0), Float.random(in: -1.0...1.0), Float.random(in: -10.0...10.0)))
                
                // recalculate position until it's in the room
                // TODO ERROR: CoARL/PathManager.swift:154: Fatal error: Unexpectedly found nil while unwrapping an Optional value
                while(!roomAnchors[currentRoomID!]!.contains(finalTransform.translation)) {
                    finalTransform = object.transform
                    finalTransform = Transform(translation: SIMD3<Float>(Float.random(in: -10.0...10.0), Float.random(in: -1.0...1.0), Float.random(in: -10.0...10.0)))
                }
                
                let entity = ModelEntity(mesh: .generateBox(size: 0.1), materials: [SimpleMaterial(color: .blue, isMetallic: true)])
                entity.position = finalTransform.translation
                self.rootEntity.addChild(entity)
                
                object.pathDescriptor.targetPoint = finalTransform.translation
                object.speed = 0
                object.turnSpeed = object.pathDescriptor.minTurnSpeed
                return
            }
            
            // initial forward vector
            let forward = normalize(object.renderContent.transform.matrix.columns.2.xyz)
            // vector to target
            let direction = normalize(toTarget)
            // calculate angle difference
            let dotProduct = simd_dot(forward, direction)
            let angleError = acos(simd_clamp(dotProduct, -1.0, 1.0))
            
            // increase turn speed
            if angleError > 0.75 || angleError < -0.75 {
                object.turnSpeed += angleError * deltaTime
            }
            
            let targetRotation = simd_quatf(from: [0,0,1], to: direction)
            object.renderContent.orientation = simd_slerp(object.renderContent.orientation, targetRotation,
                                            min(object.turnSpeed * deltaTime, 1.0))
            
            // ease in acceleration
            object.speed += (object.pathDescriptor.maxSpeed - object.speed) * 3.0 * deltaTime
            
            // move forward based on new rotation and velocity
            let newForward = normalize(object.renderContent.transform.matrix.columns.2.xyz)
            object.renderContent.position += newForward * object.speed * deltaTime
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
