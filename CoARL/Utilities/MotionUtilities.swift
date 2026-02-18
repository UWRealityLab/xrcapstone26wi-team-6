//
//  MotionUtilities.swift
//  CoARL
//
//  Created by anayap on 2/16/26.
//

import SwiftUI
import RealityKit
import RealityKitContent
import ARKit
import simd

// MARK: - Components
struct SwimmingComponent: Component {
    var p0, p1, p2, p3: SIMD3<Float>
    var t: Float = 0.0
    var minSpeed: Float = 0.05
    var maxSpeed: Float = 0.25
    var currentStepSpeed: Float = 0.1
    var animationController: AnimationPlaybackController? = nil
}

struct StationaryComponent: Component {
    var t: Float = 0.0
    var minSpeed: Float // for animation
    var maxSpeed: Float // for animation
    var currentAnimationSpeed: Float = 0.1
    var animationController: AnimationPlaybackController? = nil
}

struct RoomAnchorComponent: Component {
    var roomAnchor: RoomAnchor?
    
    init(anchor: RoomAnchor? = nil) {
        self.roomAnchor = anchor
    }
}

//struct FishConfigComponent: Component {
//    // The direction the nose of the model points in its local space
//    // If it's traveling backward, try [0, 0, 1] (Back) or [0, 0, -1] (Forward)
//    var modelForward: SIMD3<Float> = [0, 0, -1]
//    
//    // The name of the animation from the USDZ file
//    var swimAnimationName: String = "Swim_Cycle" // Check your file's animation names
//}

struct CoralComponent: Component { }

enum MotionStyle {
    case stationary, moving, gliding
}

struct MotionDescriptor {
    let assetName: String
    let count: Int
    let targetLengthMeters: Float
    let motion: MotionStyle
    let heightBound: Range<Float>?
    let minStepSpeed: Float?
    let maxStepSpeed: Float?
    let animSpeedScale: Float?
    
    init(
        assetName: String,
        count: Int,
        targetLengthMeters: Float,
        motion: MotionStyle,
        heightBound: Range<Float>? = nil,
        minStepSpeed: Float? = nil,
        maxStepSpeed: Float? = nil,
        animSpeedScale: Float? = nil
    ) {
        self.assetName = assetName
        self.count = count
        self.targetLengthMeters = targetLengthMeters
        self.motion = motion
        self.heightBound = heightBound
        self.minStepSpeed = minStepSpeed
        self.maxStepSpeed = maxStepSpeed
        self.animSpeedScale = animSpeedScale
    }
}

//func randomPointInside(cube: Entity) -> SIMD3<Float> {
//    // Get cube bounds in its own local space
//    let bounds = cube.visualBounds(relativeTo: cube)
//
//    let x = Float.random(in: bounds.min.x...bounds.max.x)
//    let y = Float.random(in: bounds.min.y...bounds.max.y)
//    let z = Float.random(in: bounds.min.z...bounds.max.z)
//
//    let localPoint = SIMD3<Float>(x, y, z)
//
//    // Convert to world space
//    return cube.convert(position: localPoint, to: nil)
//}

func randomPointInside(anchor: RoomAnchor) -> SIMD3<Float> {
    while true {
        let x = Float.random(in: -10...10)
        let y = Float.random(in: -10...10)
        let z = Float.random(in: -10...10)
        
        let pt = SIMD3<Float>(x, y, z)
        if anchor.contains(pt) {
            return pt
        }
    }
}

func randomPointInSphere(radius: Float) -> SIMD3<Float> {
    while true {
        let p = SIMD3<Float>(
            Float.random(in: -radius...radius),
            Float.random(in: 0.1...radius),
            Float.random(in: -radius...radius)
        )
        if length(p) < radius {
            print(p)
            return p
        }
    }
}

/// Cubic Bezier formula:
/// B(t) = (1-t)³P0 + 3(1-t)²tP1 + 3(1-t)t²P2 + t³P3
func cubicBezier(t: Float, p0: SIMD3<Float>, p1: SIMD3<Float>, p2: SIMD3<Float>, p3: SIMD3<Float>) -> SIMD3<Float> {
    let tInv = 1.0 - t
    let term0 = tInv * tInv * tInv * p0
    let term1 = 3 * tInv * tInv * t * p1
    let term2 = 3 * tInv * t * t * p2
    let term3 = t * t * t * p3
    return term0 + term1 + term2 + term3
}

// MARK: - Helpers

/// Calculates a point on a Quadratic Bezier curve at time t.
/// $$B(t) = (1 - t)^2 P_0 + 2(1 - t)t P_1 + t^2 P_2$$
func bezierPoint(t: Float, p0: SIMD3<Float>, p1: SIMD3<Float>, p2: SIMD3<Float>) -> SIMD3<Float> {
    let tInv = 1.0 - t
    return (tInv * tInv * p0) + (2 * tInv * t * p1) + (t * t * p2)
}

func generateCubicPath(lastPath: SwimmingComponent?, in anchor: RoomAnchor) -> SwimmingComponent {
    let p0: SIMD3<Float>
    let p1: SIMD3<Float>
    
    if let last = lastPath {
        p0 = last.p3 // Start where we ended
        // Reflect the last control point (last.p2) over the end point (last.p3)
        // This ensures the entry tangent matches the exit tangent
        p1 = p0 + (last.p3 - last.p2)
    } else {
        // Initial path generation
        p0 = randomPointInside(anchor: anchor)
        p1 = p0 + SIMD3<Float>.random(in: -0.5...0.5)
    }
    
    let p2 = randomPointInside(anchor: anchor)
    let p3 = randomPointInside(anchor: anchor)
    
    return SwimmingComponent(p0: p0, p1: p1, p2: p2, p3: p3, t: 0)
}

func createPathMarker(at position: SIMD3<Float>, color: UIColor = .yellow) -> Entity {
    let marker = ModelEntity(
        mesh: .generateSphere(radius: 0.015), // Tiny sphere
        materials: [UnlitMaterial(color: color.withAlphaComponent(0.5))]
    )
    marker.position = position
    return marker
}

// MARK: - 3. The Modular System
class SwimmingSystem: System {
    static let swimQuery = EntityQuery(where: .has(SwimmingComponent.self))
    static let stationaryQuery = EntityQuery(where: .has(StationaryComponent.self))
    static let coralQuery = EntityQuery(where: .has(CoralComponent.self))
    static let roomAnchorQuery = EntityQuery(where: .has(RoomAnchorComponent.self))
    
    required init(scene: RealityKit.Scene) { }
    
    func update(context: SceneUpdateContext) {
        
        let fishEntities = context.entities(matching: Self.swimQuery, updatingSystemWhen: .rendering)
        let stationaryEntities = context.entities(matching: Self.stationaryQuery, updatingSystemWhen: .rendering)
        let coralEntities = context.entities(matching: Self.coralQuery, updatingSystemWhen: .rendering)
        let roomAnchorEntities = Array(context.entities(matching: Self.roomAnchorQuery, updatingSystemWhen: .rendering))
//        guard let room = context.scene.findEntity(named: "room") else { return }
        
        guard let roomAnchor = roomAnchorEntities.first?.components[RoomAnchorComponent.self]?.roomAnchor else { return }
        
        print("Updating!")
        
        for entity in fishEntities {
            guard var swim = entity.components[SwimmingComponent.self] else { continue }
            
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
                swim = generateCubicPath(lastPath: swim, in: roomAnchor)
                swim.currentStepSpeed = Float.random(in: swim.minSpeed...swim.maxSpeed)
                    return
            }
            
            // Calculate Position
            var currentPos = cubicBezier(t: swim.t, p0: swim.p0, p1: swim.p1, p2: swim.p2, p3: swim.p3)
            let nextPos = cubicBezier(t: min(swim.t + 0.05, 1.0), p0: swim.p0, p1: swim.p1, p2: swim.p2, p3: swim.p3)
            
            // Basic Avoidance
            // Each fish checks other fish to avoid collisions
            var avoidanceVector: SIMD3<Float> = .zero
            for other in fishEntities where other != entity {
                let dist = distance(other.position, entity.position)
                if dist < 0.2 { // Avoidance radius
                    avoidanceVector += normalize(entity.position - other.position) * (0.2 - dist)
                }
            }
            
            // Avoid coral
            let avoidanceRadius: Float = 0.3 // Slightly larger for coral
            for coral in coralEntities {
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
        
        for entity in stationaryEntities {
            guard var stationary = entity.components[StationaryComponent.self] else { continue }
            
            if stationary.animationController != nil {
                let controller = stationary.animationController!
                stationary.t += Float(context.deltaTime)
                // Path Handoff to next set of points
                if stationary.t >= 5.0 {
                    stationary.currentAnimationSpeed = Float.random(in: stationary.minSpeed...stationary.maxSpeed)
                    controller.speed = stationary.currentAnimationSpeed
                    stationary.t = 0.0
                }
                entity.components[StationaryComponent.self] = stationary
            }
//            
        }
    }
}

func setUpMoving(template: Entity, motionDescriptor: MotionDescriptor, anchor: RoomAnchor) -> Entity {
    let fish = template.clone(recursive: true)
    
    // Assign individual starting paths
    var initialPath = generateCubicPath(lastPath: nil, in: anchor)
    // Optional: Start their individual animations
    
    if let animation = fish.availableAnimations.first {
        let controller = fish.playAnimation(animation.repeat())
        // Store it back in the component
        initialPath.animationController = controller
    }
    
    initialPath.minSpeed = motionDescriptor.minStepSpeed! // required for moving
    initialPath.maxSpeed = motionDescriptor.maxStepSpeed! // required for moving
   
    fish.components[SwimmingComponent.self] = initialPath
    fish.position = initialPath.p0
    return fish
}

func setUpStationary(template: Entity, motionDescriptor: MotionDescriptor, anchor: RoomAnchor) -> Entity {
    let fish = template.clone(recursive: true)
    
    // Assign individual starting paths
    var stationaryComponent = StationaryComponent(
        minSpeed: motionDescriptor.minStepSpeed!,
        maxSpeed: motionDescriptor.maxStepSpeed!
    )
    
    if let animation = fish.availableAnimations.first {
        let controller = fish.playAnimation(animation.repeat())
        // Store it back in the component
        stationaryComponent.animationController = controller
        controller.speed = Float.random(in: stationaryComponent.minSpeed...stationaryComponent.maxSpeed)
    }
    
    fish.components[StationaryComponent.self] = stationaryComponent
    fish.position = randomPointInside(anchor: anchor)
    let roll = simd_quatf(angle: Float.random(in: 0...(2 * .pi)), axis: [1, 0, 0])
    let pitch = simd_quatf(angle: Float.random(in: 0...(2 * .pi)), axis: [0, 1, 0])
    let yaw = simd_quatf(angle: Float.random(in: 0...(2 * .pi)), axis: [0, 0, 1])
    fish.orientation = roll * pitch * yaw
    fish.scale = [0.001, 0.001, 0.001]
    return fish
}


//func setUpMoving(template: Entity, motionDescriptor: MotionDescriptor, bounds: Entity) -> Entity {
//    let fish = template.clone(recursive: true)
//    
//    // Assign individual starting paths
//    var initialPath = generateCubicPath(lastPath: nil, in: bounds)
//    // Optional: Start their individual animations
//    
//    if let animation = fish.availableAnimations.first {
//        let controller = fish.playAnimation(animation.repeat())
//        // Store it back in the component
//        initialPath.animationController = controller
//    }
//    
//    initialPath.minSpeed = motionDescriptor.minStepSpeed! // required for moving
//    initialPath.maxSpeed = motionDescriptor.maxStepSpeed! // required for moving
//   
//    fish.components[SwimmingComponent.self] = initialPath
//    fish.position = initialPath.p0
//    return fish
//}
//
//func setUpStationary(template: Entity, motionDescriptor: MotionDescriptor, bounds: Entity) -> Entity {
//    let fish = template.clone(recursive: true)
//    
//    // Assign individual starting paths
//    var stationaryComponent = StationaryComponent(
//        minSpeed: motionDescriptor.minStepSpeed!,
//        maxSpeed: motionDescriptor.maxStepSpeed!
//    )
//    
//    if let animation = fish.availableAnimations.first {
//        let controller = fish.playAnimation(animation.repeat())
//        // Store it back in the component
//        stationaryComponent.animationController = controller
//        controller.speed = Float.random(in: stationaryComponent.minSpeed...stationaryComponent.maxSpeed)
//    }
//    
//    fish.components[StationaryComponent.self] = stationaryComponent
//    fish.position = randomPointInside(cube: bounds)
//    let roll = simd_quatf(angle: Float.random(in: 0...(2 * .pi)), axis: [1, 0, 0])
//    let pitch = simd_quatf(angle: Float.random(in: 0...(2 * .pi)), axis: [0, 1, 0])
//    let yaw = simd_quatf(angle: Float.random(in: 0...(2 * .pi)), axis: [0, 0, 1])
//    fish.orientation = roll * pitch * yaw
//    fish.scale = [0.001, 0.001, 0.001]
//    return fish
//}
