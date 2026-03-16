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

struct StateDescriptor {
    // var opacity: Float
    let originPoint: SIMD3<Float>?
    let orbitRadius: Float?
}

// MARK: - Components
struct SwimmingComponent: Component {
    var stateDescriptor: StateDescriptor
    var p0, p1, p2, p3: SIMD3<Float>
    var t: Float = 0.0
    var minSpeed: Float = 0.05
    var maxSpeed: Float = 0.1
    var currentStepSpeed: Float = 0.1
    var animationController: AnimationPlaybackController? = nil
}

struct StationaryComponent: Component {
    var stateDescriptor: StateDescriptor
    var t: Float = 0.0
    var minSpeed: Float // for animation
    var maxSpeed: Float // for animation
    var currentAnimationSpeed: Float = 0.1
    var animationController: AnimationPlaybackController? = nil
}

struct PointToPointComponent: Component {
    var stateDescriptor: StateDescriptor
    var targetPoint: SIMD3<Float>
    let maxSpeed: Float
    let acceleration: Float
    let minTurnSpeed: Float
    let stopDistance: Float = 0.5
    var speed: Float
    var turnSpeed: Float
    var animationController: AnimationPlaybackController? = nil
    let assetName: String
}

struct GlidingComponent: Component {
    var stateDescriptor: StateDescriptor
    var timeOutsideRoom: Float
    var localUpward: SIMD3<Float>
    var localForward: SIMD3<Float>
    var speed: Float
    var inRoom: Bool
    var isTurning: Bool
    var animationController: AnimationPlaybackController? = nil
}

struct RoomAnchorComponent: Component {
    var roomAnchor: RoomAnchor?
    
    init(anchor: RoomAnchor? = nil) {
        self.roomAnchor = anchor
    }
}

struct InfoComponent: Component {
    var assetName: String // The display name of the fish / coral to interact with
    var displayName: String // The display name of the fish / coral to interact with
    var text: String
}

struct CoralComponent: Component { }

struct GrabbedComponent: Component {} // if an obj has this, then it's actively grabbed

/// A component that handles gesture logic for an entity.
public struct GestureComponent: Component, Codable {
    
    /// A Boolean value that indicates whether a gesture can drag the entity.
    public var canDrag: Bool = true
    
    /// ...
    
    /// A Boolean value that indicates whether a gesture can scale the entity.
    public var canScale: Bool = true
    
    /// A Boolean value that indicates whether a gesture can rotate the entity.
    public var canRotate: Bool = true
    
    /// A Boolean value that indicates whether the drag gesture can move the object in an arc, similar to dragging windows or moving the keyboard.
    public var pivotOnDrag: Bool = true
    
    /// A Boolean value that indicates whether a pivot drag keeps the orientation toward the
    /// viewer throughout the drag gesture.
    ///
    /// The property only applies when `pivotOnDrag` is `true`.
    public var preserveOrientationOnPivotDrag: Bool = true
}

enum MotionStyle {
    case stationary, moving, ptp, gliding
}

struct MotionDescriptor {
    let assetName: String
    let displayName: String
    let info: String
    let count: Int
    let scale: Float
    let motion: MotionStyle
    let heightBound: Range<Float>?
    let minStepSpeed: Float?
    let maxStepSpeed: Float?
    let animSpeedScale: Float?

    init(
        assetName: String,
        displayName: String = "",
        info: String = "",
        count: Int,
        scale: Float,
        motion: MotionStyle,
        heightBound: Range<Float>? = nil,
        minStepSpeed: Float? = nil,
        maxStepSpeed: Float? = nil,
        animSpeedScale: Float? = nil
    ) {
        self.assetName = assetName
        self.displayName = displayName.isEmpty ? assetName : displayName
        self.info = info
        self.count = count
        self.scale = scale
        self.motion = motion
        self.heightBound = heightBound
        self.minStepSpeed = minStepSpeed
        self.maxStepSpeed = maxStepSpeed
        self.animSpeedScale = animSpeedScale
    }
}

func randomPointInside(anchor: RoomAnchor, maxAttempts: Int = 100) -> SIMD3<Float> {
    var pt = SIMD3<Float>(0.0, 1.0, 0.0)
    for _ in 0..<maxAttempts {
        pt = SIMD3<Float>(
            Float.random(in: -5...5),
            Float.random(in: -5...5),
            Float.random(in: -5...5)
        )

        if anchor.contains(pt) {
            return pt
        }
    }
    // Fallback: return a point near the room origin
    return pt
}

func randomPointInSphere(radius: Float, maxAttempts: Int = 100) -> SIMD3<Float> {
    var pt = SIMD3<Float>(0.0, 1.0, 0.0)
    for _ in 0..<maxAttempts {
        pt = SIMD3<Float>(
            Float.random(in: -radius...radius),
            Float.random(in: 0.1...radius),
            Float.random(in: -radius...radius)
        )
        
        if length(pt) < radius {
            return pt
        }
    }
    // Fallback: return a point at half radius upward
    return SIMD3<Float>(0, radius * 0.5, 0)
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

func randomPointAround(originPoint: SIMD3<Float>, orbitRadius: Float, maxAttempts: Int = 100) -> SIMD3<Float> {
    for _ in 0..<maxAttempts {
        let x = Float.random(in: -orbitRadius...orbitRadius)
        let y = Float.random(in: -orbitRadius/2...orbitRadius/2)
        let z = Float.random(in: -orbitRadius...orbitRadius)

        let pt = originPoint + SIMD3<Float>(x, y, z)

        if pt.y > originPoint.y && simd_distance(pt, originPoint) <= orbitRadius {
            return pt
        }
    }
    // Fallback: return a point directly above the origin
    return originPoint + SIMD3<Float>(0, orbitRadius * 0.25, 0)
}

func generateCubicPath(lastPath: SwimmingComponent?, in anchor: RoomAnchor) -> SwimmingComponent {
    let p0: SIMD3<Float>
    let p1: SIMD3<Float>
    
    var minSpeed: Float = 0.05
    var maxSpeed: Float = 0.1
    let stateDescriptor: StateDescriptor
    if let last = lastPath {
        p0 = last.p3 // Start where we ended
        // Reflect the last control point (last.p2) over the end point (last.p3)
        // This ensures the entry tangent matches the exit tangent
        p1 = p0 + (last.p3 - last.p2)
        
        minSpeed = lastPath!.minSpeed
        maxSpeed = lastPath!.maxSpeed
        stateDescriptor = lastPath!.stateDescriptor
    } else {
        // Initial path generation
        p0 = randomPointInside(anchor: anchor)
        p1 = p0 + SIMD3<Float>.random(in: -0.5...0.5)
        stateDescriptor = StateDescriptor(originPoint: nil, orbitRadius: nil)
    }
    
    let p2 = randomPointInside(anchor: anchor)
    let p3 = randomPointInside(anchor: anchor)
    
    return SwimmingComponent(stateDescriptor: stateDescriptor, p0: p0, p1: p1, p2: p2, p3: p3, t: 0, minSpeed: minSpeed, maxSpeed: maxSpeed)
}

func generateCubicPath(lastPath: SwimmingComponent?, around originPoint: SIMD3<Float>, radius: Float) -> SwimmingComponent {
    let p0: SIMD3<Float>
    let p1: SIMD3<Float>
    
    var minSpeed: Float = 0.05
    var maxSpeed: Float = 0.1
    let stateDescriptor: StateDescriptor
    if let last = lastPath {
        p0 = last.p3 // Start where we ended
        // Reflect the last control point (last.p2) over the end point (last.p3)
        // This ensures the entry tangent matches the exit tangent
        p1 = p0 + (last.p3 - last.p2)
        
        minSpeed = lastPath!.minSpeed
        maxSpeed = lastPath!.maxSpeed
        stateDescriptor = lastPath!.stateDescriptor
    } else {
        // Initial path generation
        p0 = randomPointAround(originPoint: originPoint, orbitRadius: radius)
        p1 = p0 + SIMD3<Float>.random(in: -0.5...0.5)
        stateDescriptor = StateDescriptor(originPoint: originPoint, orbitRadius: radius)
    }
    
    let p2 = randomPointAround(originPoint: originPoint, orbitRadius: radius)
    let p3 = randomPointAround(originPoint: originPoint, orbitRadius: radius)
    
    return SwimmingComponent(stateDescriptor: stateDescriptor, p0: p0, p1: p1, p2: p2, p3: p3, t: 0, minSpeed: minSpeed, maxSpeed: maxSpeed)
}

func createPathMarker(at position: SIMD3<Float>, color: UIColor = .yellow) -> Entity {
    let marker = ModelEntity(
        mesh: .generateSphere(radius: 0.015), // Tiny sphere
        materials: [UnlitMaterial(color: color.withAlphaComponent(0.5))]
    )
    marker.position = position
    return marker
}

func worldForward(of entity: Entity, localForward: SIMD3<Float>) -> SIMD3<Float> {
    let rotated = entity.orientation.act(localForward)
    return normalize(rotated)
}

func randomizeOrientation(entity: Entity) {
    // Generate a random rotation
    let randomTilt = simd_quatf(
        angle: .random(in: 0...(0.2 * .pi)),
        axis: normalize(SIMD3<Float>(1, 0, 0))
    )
    
    let randomRotation = simd_quatf(
        angle: .random(in: 0...(2 * .pi)),
        axis: normalize(SIMD3<Float>(0, 1, 0))
    )
    
    // Apply it to the entity
    entity.orientation = randomRotation * randomTilt
}


func turnAround(entity: Entity, localUpward: SIMD3<Float>) {
    // Rotate 180 degrees around its own local X-axis
    // (Assuming Y is forward, rotating around X flips it)
    let flip = simd_quatf(angle: .pi, axis: [0, 1, 0])
    
    entity.setOrientation(flip, relativeTo: entity)
}

func updateOpacity(entities: QueryResult<Entity>, deltaTime: Float) {
    for entity in entities {
        guard var opacityComponent = entity.components[OpacityComponent.self] else { continue }
        
        if opacityComponent.opacity < 1 {
            var opacity = opacityComponent.opacity
            opacity += deltaTime * 0.5
            opacity = min(opacity, 1)
            opacityComponent.opacity = opacity
            entity.components[OpacityComponent.self] = opacityComponent
        }
    }
}

// MARK: - 3. The Modular System
class SwimSystem: System {
    static let query = EntityQuery(where: .has(SwimmingComponent.self))
    static let coralQuery = EntityQuery(where: .has(CoralComponent.self))
    static let roomAnchorQuery = EntityQuery(where: .has(RoomAnchorComponent.self))
    
    required init(scene: RealityKit.Scene) { }
    
    func update(context: SceneUpdateContext) {
        let roomAnchorEntities = Array(context.entities(matching: Self.roomAnchorQuery, updatingSystemWhen: .rendering))
        
        guard let roomAnchor = roomAnchorEntities.first?.components[RoomAnchorComponent.self]?.roomAnchor else { return }
        
        let entities = context.entities(matching: Self.query, updatingSystemWhen: .rendering)
        let coralEntities = context.entities(matching: Self.coralQuery, updatingSystemWhen: .rendering)
        updateOpacity(entities: entities, deltaTime: Float(context.deltaTime))
        
        for entity in entities {
            guard !entity.components.has(GrabbedComponent.self) else {
                continue
            }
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
            }
            
            // Calculate Position
            var currentPos = cubicBezier(t: swim.t, p0: swim.p0, p1: swim.p1, p2: swim.p2, p3: swim.p3)
            
            // If the fish is far from the Bezier start (p0), lerp it over a few frames
            if simd_distance_squared(entity.position, currentPos) > 0.01 {
                // This 'mix' prevents the snap by sliding the fish to the path over ~10 frames
                currentPos = simd_mix(entity.position, currentPos, [0.1, 0.1, 0.1])
            }
            
            let nextPos = cubicBezier(t: min(swim.t + 0.05, 1.0), p0: swim.p0, p1: swim.p1, p2: swim.p2, p3: swim.p3)
            
            // Basic Avoidance
            // Each fish checks other fish to avoid collisions
            var avoidanceVector: SIMD3<Float> = .zero
            for other in entities where other != entity {
                let dist = simd_distance_squared(other.position, entity.position)
                if dist < 0.04 { // Avoidance radius
                    avoidanceVector += normalize(entity.position - other.position) * (0.2 - dist)
                }
            }
            
            // Avoid coral
            let avoidanceRadius: Float = 0.3 // Slightly larger for coral
            for coral in coralEntities {
                let dist = simd_distance_squared(coral.position, entity.position)
                if dist < pow(avoidanceRadius, 2) {
                    // Stronger push from static entitys like coral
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

class PtpSystem: System {
    static let query = EntityQuery(where: .has(PointToPointComponent.self))
    static let roomAnchorQuery = EntityQuery(where: .has(RoomAnchorComponent.self))
    
    required init(scene: RealityKit.Scene) { }
    
    func update(context: SceneUpdateContext) {
        let roomAnchorEntities = Array(context.entities(matching: Self.roomAnchorQuery, updatingSystemWhen: .rendering))
        guard let roomAnchor = roomAnchorEntities.first?.components[RoomAnchorComponent.self]?.roomAnchor else { return }
        
        let entities = context.entities(matching: Self.query, updatingSystemWhen: .rendering)
        updateOpacity(entities: entities, deltaTime: Float(context.deltaTime))
        
        for entity in entities {
            guard !entity.components.has(GrabbedComponent.self) else {
                continue
            }
            guard var ptp = entity.components[PointToPointComponent.self] else { continue }
            
            let position = entity.position
            
            // calculate distance to target
            let toTarget = ptp.targetPoint - position
            let distance = simd_length(toTarget)
            
            if distance <= ptp.stopDistance {
                var finalPosition: SIMD3<Float>
                if ptp.stateDescriptor.originPoint == nil && ptp.stateDescriptor.orbitRadius == nil {
                    finalPosition = randomPointInside(anchor: roomAnchor)
                    if (ptp.assetName == "Manta_Ray_Animated" || ptp.assetName == "Tiger_Shark_Animated") { // manta ray or shark
                        finalPosition.y = Float.random(in: 2.5...4)
                    }
                } else {
                    finalPosition = randomPointAround(originPoint: ptp.stateDescriptor.originPoint!, orbitRadius: ptp.stateDescriptor.orbitRadius!)
                }
                
                
                ptp.targetPoint = finalPosition
                //ptp.speed = 0
                ptp.turnSpeed = ptp.minTurnSpeed
                entity.components[PointToPointComponent.self] = ptp
                continue
            }
            
            // initial forward vector
            let forward = normalize(entity.transform.matrix.columns.2.xyz)
            // vector to target
            let direction = normalize(toTarget)
            // calculate angle difference
            let dotProduct = simd_dot(forward, direction)
            let angleError = acos(simd_clamp(dotProduct, -1.0, 1.0))
            
            // increase turn speed
            if angleError > 0.75 || angleError < -0.75 {
                ptp.turnSpeed += angleError * Float(context.deltaTime)
            }
            
            let targetRotation = simd_quatf(from: [0,0,1], to: direction)
            entity.orientation = simd_slerp(entity.orientation, targetRotation,
                                            min(ptp.turnSpeed * Float(context.deltaTime), 1.0))
            
            // ease in acceleration
            ptp.speed += (ptp.maxSpeed - ptp.speed) * ptp.acceleration * Float(context.deltaTime)
            
            // move forward based on new rotation and velocity
            let newForward = normalize(entity.transform.matrix.columns.2.xyz)
            entity.position += newForward * ptp.speed * Float(context.deltaTime)
            
            entity.components[PointToPointComponent.self] = ptp
        }
    }
}

class StationarySystem: System {
    static let query = EntityQuery(where: .has(StationaryComponent.self))
    static let roomAnchorQuery = EntityQuery(where: .has(RoomAnchorComponent.self))
    
    required init(scene: RealityKit.Scene) { }
    
    func update(context: SceneUpdateContext) {
        let roomAnchorEntities = Array(context.entities(matching: Self.roomAnchorQuery, updatingSystemWhen: .rendering))
        guard let roomAnchor = roomAnchorEntities.first?.components[RoomAnchorComponent.self]?.roomAnchor else { return }
        
        let entities = context.entities(matching: Self.query, updatingSystemWhen: .rendering)
        updateOpacity(entities: entities, deltaTime: Float(context.deltaTime))
        
        for entity in entities {
            guard !entity.components.has(GrabbedComponent.self) else {
                continue
            }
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
        }
    }
}

class GlidingSystem: System {
    static let query = EntityQuery(where: .has(GlidingComponent.self))
    static let roomAnchorQuery = EntityQuery(where: .has(RoomAnchorComponent.self))
    
    required init(scene: RealityKit.Scene) { }
    
    func update(context: SceneUpdateContext) {
        let roomAnchorEntities = Array(context.entities(matching: Self.roomAnchorQuery, updatingSystemWhen: .rendering))
        guard let roomAnchor = roomAnchorEntities.first?.components[RoomAnchorComponent.self]?.roomAnchor else { return }
        
        let entities = context.entities(matching: Self.query, updatingSystemWhen: .rendering)
        updateOpacity(entities: entities, deltaTime: Float(context.deltaTime))
        
        for entity in entities {
            guard !entity.components.has(GrabbedComponent.self) else {
                continue
            }
            guard var gliding = entity.components[GlidingComponent.self] else { continue }
            
            let deltaTime = Float(context.deltaTime)

            // Move the sphere
            let forward = worldForward(of: entity, localForward: gliding.localForward)
            entity.position += forward * gliding.speed * deltaTime
            
            let inRoom = roomAnchor.contains(entity.position)
            // Check bounds
            if !inRoom && !gliding.isTurning {
                gliding.timeOutsideRoom += deltaTime
            }
            
            if gliding.inRoom && gliding.isTurning  {
                gliding.isTurning = false
            } else if !inRoom && !gliding.isTurning && gliding.timeOutsideRoom > 2.0 {
                gliding.isTurning = true
                gliding.timeOutsideRoom = 0.0
                turnAround(entity: entity, localUpward: gliding.localUpward)
            }
            
            entity.components[GlidingComponent.self] = gliding
        }
    }
}

func setUpCommon(
    template: Entity,
    motionDescriptor: MotionDescriptor
) -> (entity: Entity, animationController: AnimationPlaybackController?) {
    let fish = template.clone(recursive: true)
    
    fish.scale = [motionDescriptor.scale, motionDescriptor.scale, motionDescriptor.scale]
    
    // set up Interaction on the parent
    // allow indirect interaction type
    fish.components.set(InputTargetComponent(allowedInputTypes: .indirect))

    // Use a simple bounding box collision shape instead of recursive mesh traversal
    let bounds = fish.visualBounds(relativeTo: fish)
    let boxSize = bounds.extents
    let boxCenter = bounds.center
    let shape = ShapeResource.generateBox(size: boxSize)
        .offsetBy(translation: boxCenter)
    fish.components.set(CollisionComponent(shapes: [shape]))
    
    fish.name = motionDescriptor.displayName
    
    let fishInfo = assetNameToInfo[motionDescriptor.assetName] // TODO: come back to this... highly suspicious
    fish.components.set(InfoComponent(
        assetName: motionDescriptor.assetName,
        displayName: motionDescriptor.displayName,
        text: fishInfo?.body ?? "Cool fish!"
    ))
    
    if let animation = fish.availableAnimations.first {
        let controller = fish.playAnimation(animation.repeat())
        if let animSpeed = motionDescriptor.animSpeedScale {
            controller.speed = animSpeed
        }
        return (fish, controller)
    }
    
    fish.components.set(OpacityComponent(opacity: 0))
    
    return (fish, nil)
}

func setUpMoving(template: Entity, motionDescriptor: MotionDescriptor, anchor: RoomAnchor) -> Entity {
    let (fish, controller) = setUpCommon(template: template, motionDescriptor: motionDescriptor)
    
    // Assign individual starting paths
    var initialPath = generateCubicPath(lastPath: nil, in: anchor)
    
    initialPath.animationController = controller
    
    initialPath.minSpeed = motionDescriptor.minStepSpeed! // required for moving
    initialPath.maxSpeed = motionDescriptor.maxStepSpeed! // required for moving
   
    fish.components[SwimmingComponent.self] = initialPath
    fish.position = initialPath.p0

    return fish
}

func setUpMoving(template: Entity, motionDescriptor: MotionDescriptor, originPoint: SIMD3<Float>, orbitRadius: Float) -> Entity {
    let (fish, controller) = setUpCommon(template: template, motionDescriptor: motionDescriptor)
    
    // Assign individual starting paths
    var initialPath = generateCubicPath(lastPath: nil, around: originPoint, radius: orbitRadius)
    
    initialPath.minSpeed = motionDescriptor.minStepSpeed! // required for moving
    initialPath.maxSpeed = motionDescriptor.maxStepSpeed! // required for moving
   
    fish.components[SwimmingComponent.self] = initialPath
    fish.position = initialPath.p0

    return fish
}


func setUpStationary(template: Entity, motionDescriptor: MotionDescriptor, anchor: RoomAnchor) -> Entity {
    let (fish, controller) = setUpCommon(template: template, motionDescriptor: motionDescriptor)

    // Assign individual starting paths
    var stationaryComponent = StationaryComponent(
        stateDescriptor: StateDescriptor(originPoint: nil, orbitRadius: nil),
        minSpeed: motionDescriptor.minStepSpeed!,
        maxSpeed: motionDescriptor.maxStepSpeed!
    )
    
    stationaryComponent.animationController = controller
    
    fish.components[StationaryComponent.self] = stationaryComponent
    fish.position = randomPointInside(anchor: anchor)
    let roll = simd_quatf(angle: Float.random(in: 0...(2 * .pi)), axis: [1, 0, 0])
    let pitch = simd_quatf(angle: Float.random(in: 0...(2 * .pi)), axis: [0, 1, 0])
    let yaw = simd_quatf(angle: Float.random(in: 0...(2 * .pi)), axis: [0, 0, 1])
    fish.orientation = roll * pitch * yaw
    fish.scale = [motionDescriptor.scale, motionDescriptor.scale, motionDescriptor.scale]
    return fish
}

func setUpPointToPoint(template: Entity, motionDescriptor: MotionDescriptor, anchor: RoomAnchor) -> Entity {
    let (fish, controller) = setUpCommon(template: template, motionDescriptor: motionDescriptor)
    
    var startPosition = randomPointInside(anchor: anchor)
    if (motionDescriptor.assetName == "Manta_Ray_Animated" || motionDescriptor.assetName == "Tiger_Shark_Animated") { // manta ray or shark
        startPosition.y = Float.random(in: 2.5...4)
    }
    fish.position = startPosition
    
    let componentDescriptor = PointToPointComponent(
        stateDescriptor: StateDescriptor(originPoint: nil, orbitRadius: nil),
        targetPoint: startPosition,
        maxSpeed: motionDescriptor.maxStepSpeed ?? 1.0,
        acceleration: (motionDescriptor.maxStepSpeed ?? 1.0) * 10.0,
        minTurnSpeed: 0.1,
        speed: motionDescriptor.maxStepSpeed ?? 1.0,
        turnSpeed: 0.1,
        animationController: nil,
        assetName: motionDescriptor.assetName
    )
    
    fish.components[PointToPointComponent.self] = componentDescriptor
    
    let bounds = fish.visualBounds(relativeTo: nil)
    let uiOrigin = Entity()
    fish.addChild(uiOrigin)
    
    return fish
}

func setUpPointToPoint(template: Entity, motionDescriptor: MotionDescriptor, originPoint: SIMD3<Float>, orbitRadius: Float) -> Entity {
    let (fish, controller) = setUpCommon(template: template, motionDescriptor: motionDescriptor)
    let startPosition = randomPointAround(originPoint: originPoint, orbitRadius: orbitRadius)
    fish.position = startPosition
    
    let stateDescriptor = StateDescriptor(originPoint: originPoint, orbitRadius: orbitRadius)
    
    let componentDescriptor = PointToPointComponent(
        stateDescriptor: StateDescriptor(originPoint: originPoint, orbitRadius: orbitRadius),
        targetPoint: startPosition,
        maxSpeed: motionDescriptor.maxStepSpeed ?? 1.0,
        acceleration: 1.2,
        minTurnSpeed: 0.1,
        speed: motionDescriptor.maxStepSpeed ?? 0.5,
        turnSpeed: 0.5,
        animationController: nil,
        assetName: motionDescriptor.assetName
    )
    
    fish.components[PointToPointComponent.self] = componentDescriptor
    
    let bounds = fish.visualBounds(relativeTo: nil)
    let uiOrigin = Entity()
    fish.addChild(uiOrigin)
    return fish
}



func setUpGliding(template: Entity, motionDescriptor: MotionDescriptor, anchor: RoomAnchor) -> Entity{
    let (fish, controller) = setUpCommon(template: template, motionDescriptor: motionDescriptor)
    
    var startPosition = randomPointInside(anchor: anchor)
    startPosition.y = 2
    
    fish.components[GlidingComponent.self] = GlidingComponent(
        stateDescriptor: StateDescriptor(originPoint: nil, orbitRadius: nil),
        timeOutsideRoom: 0,
        localUpward: SIMD3<Float>(0, 1, 0),
        localForward: SIMD3<Float>(0, 0, 1),
        speed: 0.6,
        inRoom: true,
        isTurning: false,
        animationController: controller
    )
    
    fish.position = startPosition
    
    return fish
}
