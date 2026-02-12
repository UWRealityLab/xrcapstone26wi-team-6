import Foundation
import RealityKit
import UIKit

@MainActor
class BubbleGenerator {
    let rootEntity: Entity
    private let origin: SIMD3<Float>
    private var spawnTask: Task<Void, Never>?
    private var activeBubbles: [(entity: Entity, startY: Float)] = []

    init(origin: SIMD3<Float>) {
        self.origin = origin
        self.rootEntity = Entity()
    }

    func start() {
        stop()
        spawnTask = Task {
            while !Task.isCancelled {
                spawnBubble()
                removeExpiredBubbles()

                let delay = Double.random(in: 0.3...0.5)
                do {
                    try await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
                } catch {
                    return
                }
            }
        }
    }

    func stop() {
        spawnTask?.cancel()
        spawnTask = nil
        for (bubble, _) in activeBubbles {
            bubble.removeFromParent()
        }
        activeBubbles.removeAll()
    }

    private func spawnBubble() {
        let radius = Float.random(in: 0.01...0.04)
        let mesh = MeshResource.generateSphere(radius: radius)

        var material = UnlitMaterial()
        material.color = .init(
            tint: UIColor(white: 1.0, alpha: 0.35)
        )
        material.blending = .transparent(opacity: .init(floatLiteral: 0.35))

        let bubble = ModelEntity(mesh: mesh, materials: [material])

        let xDrift = Float.random(in: -0.3...0.3)
        let zDrift = Float.random(in: -0.3...0.3)
        bubble.position = origin + SIMD3<Float>(xDrift, 0, zDrift)

        rootEntity.addChild(bubble)
        activeBubbles.append((entity: bubble, startY: bubble.position.y))

        // Animate upward
        let riseHeight: Float = 4.0
        let duration = Double.random(in: 6.0...10.0)
        let lateralDrift = Float.random(in: -0.2...0.2)

        var target = bubble.transform
        target.translation.y += riseHeight
        target.translation.x += lateralDrift

        bubble.move(to: target, relativeTo: bubble.parent, duration: duration, timingFunction: .linear)
    }

    private func removeExpiredBubbles() {
        let maxRise: Float = 4.0
        activeBubbles.removeAll { pair in
            let currentY = pair.entity.position(relativeTo: rootEntity).y
            if currentY - pair.startY >= maxRise {
                pair.entity.removeFromParent()
                return true
            }
            return false
        }
    }
}
