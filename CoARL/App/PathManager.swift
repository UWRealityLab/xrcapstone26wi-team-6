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
            
            rootEntity.components.set(RoomAnchorComponent(anchor: anchor))
            // Spawn fish in a separate task, staggered to avoid blocking the render loop
            let rootEntity = self.rootEntity
            Task { @MainActor in
                for (name, motionDescriptor) in motionDescriptors {
                    if name == "Clownfish" { continue }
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
                                let fish = setUpPointToPoint(template: template, motionDescriptor: motionDescriptor, anchor: anchor)
                                rootEntity.addChild(fish)
                            case .gliding:
                                let fish = setUpGliding(template: template, motionDescriptor: motionDescriptor, anchor: anchor)
                                rootEntity.addChild(fish)
                            default:
                                fatalError("Nope")
                            }
                            // Yield to the render loop between each fish spawn
                            try? await Task.sleep(nanoseconds: 50_000_000) // 50ms
                        }
                    } else {
                        print("Could not load \( motionDescriptor.assetName )")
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
    
    public func spawnFishOrbitPlane(originPoint: SIMD3<Float>, orbitRadius: Float) async {
        print("SPAWNFISHORBITPLANE CALLED")
        // initially just testing with clownfish
        guard let motionDescriptor = motionDescriptors["Clownfish"] else {
            print("Could not find Clownfish")
            return}
        
        if let template = try? await Entity(named: motionDescriptor.assetName, in: realityKitContentBundle) {
            for _ in 0..<motionDescriptor.count/2 {
                switch motionDescriptor.motion {
                    case .moving:
                        let fish = setUpMoving(template: template, motionDescriptor: motionDescriptor, originPoint: originPoint, orbitRadius: orbitRadius)
                        rootEntity.addChild(fish)
                    case .ptp:
                        let fish = setUpPointToPoint(template: template, motionDescriptor: motionDescriptor, originPoint: originPoint, orbitRadius: orbitRadius)
                        rootEntity.addChild(fish)
                    default:
                        fatalError("Nope")
                    }
                try? await Task.sleep(nanoseconds: 1_000_000_000)
            }
        } else {
            print("Could not load \( motionDescriptor.assetName )")
        }
        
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
