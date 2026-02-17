import SwiftUI
import RealityKit
import RealityKitContent
import simd

struct CoralComponent: Component { }

// MARK: - 3. The Modular System
class SwimmingSystem: System {
    static let swimQuery = EntityQuery(where: .has(SwimmingComponent.self))
    static let coralQuery = EntityQuery(where: .has(CoralComponent.self))
    
    required init(scene: RealityKit.Scene) { }
    
    func update(context: SceneUpdateContext) {
        let fishEntities = context.entities(matching: Self.swimQuery, updatingSystemWhen: .rendering)
        let coralEntities = context.entities(matching: Self.coralQuery, updatingSystemWhen: .rendering)
        guard let room = context.scene.findEntity(named: "room") else { return }
        
        
        let entityArray = Array(fishEntities)
        
        let coralArray = Array(coralEntities)
        
        for entity in fishEntities {
            guard var swim = entity.components[SwimmingComponent.self] as? SwimmingComponent else { continue }
            
            // A. Progress along path
            swim.t += swim.currentStepSpeed * Float(context.deltaTime)
            
            // Modulate animation speed
            // Map path speed to a natural flapping frequency.
            // If currentStepSpeed is 0.05, maybe flap at 1.0x speed.
            if swim.animationController != nil {
                let baseSpeed: Float = 5.0 // Adjust this multiplier until it looks natural
                let flapSpeed = swim.currentStepSpeed * baseSpeed
                swim.animationController?.speed = flapSpeed
            }
            
            // Path Handoff to next set of points
            if swim.t >= 1.0 {
                swim = generateCubicPath(lastPath: swim, in: room)
                swim.currentStepSpeed = Float.random(in: swim.minSpeed...swim.maxSpeed)
            }
            
            // Calculate Position
            var currentPos = cubicBezier(t: swim.t, p0: swim.p0, p1: swim.p1, p2: swim.p2, p3: swim.p3)
            let nextPos = cubicBezier(t: min(swim.t + 0.05, 1.0), p0: swim.p0, p1: swim.p1, p2: swim.p2, p3: swim.p3)
            
            // Basic Avoidance
            // Each fish checks other fish to avoid collisions
            var avoidanceVector: SIMD3<Float> = .zero
            for other in entityArray where other != entity {
                let dist = distance(other.position, entity.position)
                if dist < 0.2 { // Avoidance radius
                    avoidanceVector += normalize(entity.position - other.position) * (0.2 - dist)
                }
            }
            
            // Avoid coral
            let avoidanceRadius: Float = 0.3 // Slightly larger for coral
            for coral in coralArray {
                let dist = distance(coral.position, entity.position)
                if dist < avoidanceRadius {
                    // Stronger push from static objects like coral
                    avoidanceVector += normalize(entity.position - coral.position) * (avoidanceRadius - dist) * 2.0
                }
            }
            
            currentPos += avoidanceVector * 0.5 // Apply a small push
            
            // Orientation Logic (Preventing roll)
            let diff = nextPos - currentPos
            let yaw = atan2(diff.x, diff.z)
            let horizontalDist = length(SIMD2<Float>(diff.x, diff.z))
            let pitch = -atan2(diff.y, horizontalDist)
            
            entity.orientation = simd_quatf(angle: yaw, axis: [0, 1, 0]) * simd_quatf(angle: pitch, axis: [1, 0, 0])
            entity.position = currentPos
            
            // F. Save updated component back to entity
            entity.components[SwimmingComponent.self] = swim
        }
    }
}

// MARK: - 4. View
struct RoomPathfindingView2: View {
    init() {
        // Registers the system so it runs every frame
        SwimmingSystem.registerSystem()
    }
    
    var body: some View {
        RealityView { content in
            let anchor = AnchorEntity(world: .zero)
            
            // 1. Setup Room Cube
            var material = SimpleMaterial(
                color: .cyan.withAlphaComponent(0.2),
                isMetallic: false
            )
            
            material.writesDepth = false

            let cube = ModelEntity(
                mesh: .generateBox(size: [2, 1.5, 2]),
                materials: [material]
            )
            cube.position = [0, 1.5, -5]
            cube.name = "room"
            anchor.addChild(cube)
            
            if let coral = try? await Entity(named: "Blue_Coral", in: realityKitContentBundle) {
                coral.scale = [0.004, 0.004, 0.004]
                coral.position = [0, 1, -6]
                coral.name = "coral"
                coral.components[CoralComponent.self] = CoralComponent()
                anchor.addChild(coral)
            }
            
            // 2. Setup Multiple Fishh
            if let fishTemplate = try? await Entity(named: "Angelfish_Animated", in: realityKitContentBundle) {
                for _ in 0..<16 { // Spawn 8 fish
                    let fish = fishTemplate.clone(recursive: true)
                    
                    // Assign individual starting paths
                    var initialPath = generateCubicPath(lastPath: nil, in: cube)
                    // Optional: Start their individual animations
                    
                    for anim in fish.availableAnimations {
                        print(anim.name)
                    }
                    if let animation = fish.availableAnimations.first {
                        let controller = fish.playAnimation(animation.repeat())
                        // Store it back in the component so we never do this again
                        initialPath.animationController = controller
                        
                    }
                    
                    fish.components[SwimmingComponent.self] = initialPath
                    fish.position = initialPath.p0
                    
                    anchor.addChild(fish)
                    
                    
                }
            }
            
            content.add(anchor)
        }
    }
}

#Preview(immersionStyle: .mixed) {
    RoomPathfindingView2()
}

