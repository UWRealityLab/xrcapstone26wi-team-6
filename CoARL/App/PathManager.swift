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
                // Generate a valid starting position inside the room
                guard let startPos = randomPointInRoom() else { return }

                // Build 4 initial waypoints: start + 3 future targets
                var waypoints = [startPos]
                for _ in 0..<3 {
                    if let pt = randomPointInRoom() {
                        waypoints.append(pt)
                    }
                }
                guard waypoints.count == 4 else { return }

                let descriptor = PathDescriptor(maxSpeed: 1.0)
                let fish = MovingPathObject(
                    pathDescriptor: descriptor,
                    renderContentToClone: entity,
                    initialWaypoints: waypoints
                )
                pathObjects.append(fish)

                fish.renderContent.position = startPos
                fish.renderContent.scale = [0.1, 0.1, 0.1]

                if !fish.renderContent.availableAnimations.isEmpty {
                    let swim_anim = fish.renderContent.playAnimation(fish.renderContent.availableAnimations[0].repeat())
                    swim_anim.speed = 2.0
                }

                self.rootEntity.addChild(fish.renderContent)

                // Create debug cubes for the 4 spline control points
                let cubeColors: [UIColor] = [.blue, .green, .yellow, .red]
                for i in 0..<4 {
                    let cube = ModelEntity(
                        mesh: .generateBox(size: 0.05),
                        materials: [SimpleMaterial(color: cubeColors[i], isMetallic: false)]
                    )
                    cube.position = waypoints[i]
                    self.rootEntity.addChild(cube)
                    fish.debugCubes.append(cube)
                }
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

    // MARK: - Catmull-Rom Spline Helpers

    /// Evaluate a Catmull-Rom spline at parameter t (0...1) between p1 and p2.
    private func catmullRom(p0: SIMD3<Float>, p1: SIMD3<Float>, p2: SIMD3<Float>, p3: SIMD3<Float>, t: Float) -> SIMD3<Float> {
        let t2 = t * t
        let t3 = t2 * t
        let a = 2.0 * p1
        let b = (p2 - p0) * t
        let c0 = 2.0 * p0
        let c1 = 5.0 * p1
        let c2 = 4.0 * p2
        let c = (c0 - c1 + c2 - p3) * t2
        let d0 = 3.0 * p1
        let d1 = 3.0 * p2
        let d = (p3 - p0 + d0 - d1) * t3
        return 0.5 * (a + b + c + d)
    }

    /// Tangent (derivative) of the Catmull-Rom spline at parameter t.
    private func catmullRomTangent(p0: SIMD3<Float>, p1: SIMD3<Float>, p2: SIMD3<Float>, p3: SIMD3<Float>, t: Float) -> SIMD3<Float> {
        let t2 = t * t
        let a = p2 - p0
        let b0 = 4.0 * p0
        let b1 = 10.0 * p1
        let b2 = 8.0 * p2
        let b3 = 2.0 * p3
        let b = (b0 - b1 + b2 - b3) * t
        let c0 = 3.0 * p0
        let c1 = 9.0 * p1
        let c2 = 9.0 * p2
        let c3 = 3.0 * p3
        let c = (c1 - c0 - c2 + c3) * t2
        return 0.5 * (a + b + c)
    }

    // MARK: - Spline Path Update

    func pathUpdate(deltaTime: Float) {
        for object in pathObjects {
            guard object.waypoints.count >= 4 else { continue }

            // Ease speed toward maxSpeed
            object.speed += (object.pathDescriptor.maxSpeed - object.speed) * 3.0 * deltaTime

            // Estimate segment length to advance t at roughly constant world-space speed
            let segmentLength = simd_length(object.waypoints[2] - object.waypoints[1])
            guard segmentLength > 0.001 else {
                // Degenerate segment — skip forward
                object.waypoints.removeFirst()
                if let newPoint = randomPointInRoom() {
                    object.waypoints.append(newPoint)
                }
                object.t = 0
                continue
            }

            object.t += (object.speed * deltaTime) / segmentLength

            // Advance through segments as needed
            while object.t >= 1.0 {
                object.t -= 1.0
                object.waypoints.removeFirst()
                if let newPoint = randomPointInRoom() {
                    object.waypoints.append(newPoint)
                }
                if object.waypoints.count < 4 { break }
            }
            guard object.waypoints.count >= 4 else { continue }

            let p0 = object.waypoints[0]
            let p1 = object.waypoints[1]
            let p2 = object.waypoints[2]
            let p3 = object.waypoints[3]

            // Position from spline
            object.renderContent.position = catmullRom(p0: p0, p1: p1, p2: p2, p3: p3, t: object.t)

            // Orientation from spline tangent
            let tangent = catmullRomTangent(p0: p0, p1: p1, p2: p2, p3: p3, t: object.t)
            let tangentLen = simd_length(tangent)
            if tangentLen > 0.001 {
                let dir = tangent / tangentLen
                let targetRotation = simd_quatf(from: [0, 0, 1], to: dir)
                object.renderContent.orientation = simd_slerp(
                    object.renderContent.orientation, targetRotation,
                    min(8.0 * deltaTime, 1.0))
            }

            // Update debug cube positions and colors
            let cubeColors: [UIColor] = [.blue, .green, .yellow, .red]
            for i in 0..<min(object.debugCubes.count, object.waypoints.count) {
                object.debugCubes[i].position = object.waypoints[i]
                object.debugCubes[i].model?.materials = [SimpleMaterial(color: cubeColors[i], isMetallic: false)]
            }
        }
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
