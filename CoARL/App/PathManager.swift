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
    let maxSpeed: Float
}

@Observable
@MainActor
final class PathManager {
    public var rootEntity: Entity
    private var appState: AppState?

    // All active fish
    public var pathObjects = [MovingPathObject]()

    // Room, World, and Scene Tracking
    private var currentRoomID: Optional<UUID> = nil
    private var roomEntity: Optional<Entity> = nil
    private var roomAnchors = [UUID: RoomAnchor]()

    init(appState: AppState?) {
        let root = Entity()
        self.rootEntity = root
        self.appState = appState
    }

    func handleRoomUpdate(_ anchorUpdate: AnchorUpdate<RoomAnchor>) async throws {
        let anchor = anchorUpdate.anchor

        if self.currentRoomID == nil && anchor.isCurrentRoom {
            self.currentRoomID = anchor.id
        }

        guard anchor.id == currentRoomID else { return }

        switch anchorUpdate.event {
        case .added:
            roomAnchors[anchor.id] = anchor

            if let entity = try? await Entity(named: "Clownfish_Animated", in: realityKitContentBundle) {
                guard let spawnPos = randomPointInRoom() else { return }

                entity.position = spawnPos
                entity.scale = [0.1, 0.1, 0.1]

                if !entity.availableAnimations.isEmpty {
                    let swim = entity.playAnimation(entity.availableAnimations[0].repeat())
                    swim.speed = 2.0
                }

                self.rootEntity.addChild(entity)
            }

        case .updated:
            if let entity = self.roomEntity {
                self.updateEntityTransform(entity, to: anchor)
            }

        case .removed:
            self.roomEntity?.removeFromParent()
            self.currentRoomID = nil
        }
    }

    /// Generate a random point inside the current room.
    private func randomPointInRoom() -> SIMD3<Float>? {
        guard let roomID = currentRoomID, let room = roomAnchors[roomID] else { return nil }
        for _ in 0..<100 {
            let point = SIMD3<Float>(
                Float.random(in: -10.0...10.0),
                Float.random(in: -1.0...1.0),
                Float.random(in: -10.0...10.0)
            )
            if room.contains(point) { return point }
        }
        return nil
    }

    func pathUpdate(deltaTime: Float) {
        // No pathfinding — fish stays in place
    }

    private func updateEntityTransform(_ entity: Entity, to anchor: RoomAnchor) {
        let roomMatrix = anchor.originFromAnchorTransform
        let offset = simd_float4x4(translation: [0, 1.0, 0])
        entity.setTransformMatrix(roomMatrix * offset, relativeTo: nil)
    }

    func handleSceneMeshUpdate(_ anchorUpdate: AnchorUpdate<MeshAnchor>) async {
    }

    func handleWorldUpdate(_ anchorUpdate: AnchorUpdate<WorldAnchor>) async {
    }
}
