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
let assetNameToInfo: [String : String] = [
    "Angelfish_Animated": """
    There are over 80 angelfish species worldwide

    Unlike schooling fish, angelfish are often territorial and prefer to roam alone or in pairs, defending their feeding grounds from other reef fish.

    Angelfish are found in tropical and subtropical waters around coral reefs, including the Great Barrier Reef, the Indo-Pacific, and the Caribbean. They prefer shallow lagoons, reef walls, and deep coral structures, where they can find food and shelter.

    Angelfish come in various hues, from vibrant oranges and yellows to deep blues and purples. 

    They are a visual delight crucial to maintaining the delicate balance of the Great Barrier Reef’s ecosystem. As herbivores, they feed on algae that can otherwise overgrow and harm the coral. This makes them valuable caretakers of the reef, ensuring its health and vitality. They also feed on sponges, plankton, and small invertebrates

    Many angelfish species undergo dramatic colour changes as they mature. Juveniles often have completely different patterns from adults, which helps them blend into different parts of the reef as they grow.

    Most angelfish are territorial and independent, preferring to swim alone or in pairs rather than in large schools. Some species form monogamous pairs, defending their feeding areas together, while others establish hierarchies within small groups.
    """,
    "Clownfish_Animated": """
    Clownfish survive in a mutually assistive symbiotic relationship with anemone. The anemone protect the clownfish from predators and provide food scraps. In return, the clownfish uses its bright colours to lure fish into the anemone, where they are killed by the anemone’s poison and eaten. The clownfish also fertilises the anemone with its faeces.
    They’re included in the Great Barrier Reef’s “Great Eight”, an exclusive group reserved only for manta rays, giant cod, potato cod, Maori wrasse, sharks, turtles, whales and… the mighty clown fish.


    Female clownfish are the dominant sex of the species and are actually larger than males.

    Clownfish are a protandrous hermaphrodite – if the female clownfish dies, the male will change its sex to female and stay female for the rest of its life.

    Clownfish are aggressively territorial of their anemone, and have a symbiotic relationship with it. They will protect their home from prying fish that like to eat anemone tentacles. The anemone venom protects the clownfish from their predators, and the clownfish are protected from anemone stings by their mucus.

    Like penguins, male clownfish look after the fertilised eggs. They’ll spend their time gently fanning the eggs to move them around, ensuring that each one gets enough oxygen.

    """,
    "Moon_Jellyfish_Animated": "The moon jellyfish is almost entirely translucent, usually about 25–40 cm (10–16 in) in diameter. There are actually 28 subspecies, and they are hard to distinguish without genetic testing. Their sting has only a mild effect.",
    "Spotted_Jellyfish_Animated": "Instead of a single mouth, the spotted jellyfish has many small openings on its oral arms that capture small animal plankton",
    "Manta_Ray_Animated" : "Mantas are found in warm temperate, subtropical and tropical waters. Manta rays are members of the order Myliobatiformes which consists of stingrays and their relatives. The mouths of most rays lie on the underside of the head, while in mantas, they are right at the front."
]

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
}

struct GlidingComponent: Component {
    var stateDescriptor: StateDescriptor
    var timeOutsideRoom: Float
    var localUpward: SIMD3<Float>
    var localForward: SIMD3<Float>
    var speed: Float
    var inRoom: Bool
    var isTurning: Bool
}

struct RoomAnchorComponent: Component {
    var roomAnchor: RoomAnchor?
    
    init(anchor: RoomAnchor? = nil) {
        self.roomAnchor = anchor
    }
}

struct InfoComponent: Component {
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
        self.count = count
        self.scale = scale
        self.motion = motion
        self.heightBound = heightBound
        self.minStepSpeed = minStepSpeed
        self.maxStepSpeed = maxStepSpeed
        self.animSpeedScale = animSpeedScale
    }
}

func randomPointInside(anchor: RoomAnchor) -> SIMD3<Float> {
    while true {
        let x = Float.random(in: -5...5)
        let y = Float.random(in: -5...5)
        let z = Float.random(in: -5...5)
        
        let pt = SIMD3<Float>(x, y, z)
        
        if anchor.contains(pt) {
            return pt
        }
    }
}

func randomPointAround(originPoint: SIMD3<Float>, orbitRadius: Float) -> SIMD3<Float> {
    while true {
        let x = Float.random(in: -orbitRadius...orbitRadius)
        let y = Float.random(in: -orbitRadius/2...orbitRadius/2)
        let z = Float.random(in: -orbitRadius...orbitRadius)
        
        let pt = originPoint + SIMD3<Float>(x, y, z)
        
        if pt.y > originPoint.y && simd_distance(pt, originPoint) <= orbitRadius {
            return pt
        }
        print("REGENERATING POINT")
    }
}

//func randomPointInSphere(radius: Float) -> SIMD3<Float> {
//    while true {
//        let p = SIMD3<Float>(
//            Float.random(in: -radius...radius),
//            Float.random(in: 0.1...radius),
//            Float.random(in: -radius...radius)
//        )
//        if length(p) < radius {
//            print(p)
//            return p
//        }
//    }
//}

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

func distance(point1: SIMD3<Float>, point2: SIMD3<Float>) -> Float {
    let x_diff = (point1.x - point2.x)
    let y_diff = (point1.y - point2.y)
    let z_diff = (point1.z - point2.z)
    return sqrt(pow(x_diff, 2) + pow(y_diff, 2) + pow(z_diff, 2))
}

// MARK: - 3. The Modular System
class SwimmingSystem: System {
    static let swimQuery = EntityQuery(where: .has(SwimmingComponent.self))
    static let stationaryQuery = EntityQuery(where: .has(StationaryComponent.self))
    static let ptpQuery = EntityQuery(where: .has(PointToPointComponent.self))
    static let glidingQuery = EntityQuery(where: .has(GlidingComponent.self))
    static let coralQuery = EntityQuery(where: .has(CoralComponent.self))
    static let roomAnchorQuery = EntityQuery(where: .has(RoomAnchorComponent.self))
    required init(scene: RealityKit.Scene) { }
    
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
    
    func update(context: SceneUpdateContext) {
        let fishEntities = context.entities(matching: Self.swimQuery, updatingSystemWhen: .rendering)
        let ptpEntities = context.entities(matching: Self.ptpQuery, updatingSystemWhen: .rendering)
        let stationaryEntities = context.entities(matching: Self.stationaryQuery, updatingSystemWhen: .rendering)
        let glidingEntities = context.entities(matching: Self.glidingQuery, updatingSystemWhen: .rendering)
        let coralEntities = context.entities(matching: Self.coralQuery, updatingSystemWhen: .rendering)
        let roomAnchorEntities = Array(context.entities(matching: Self.roomAnchorQuery, updatingSystemWhen: .rendering))
        
        updateOpacity(entities: fishEntities, deltaTime: Float(context.deltaTime))
        updateOpacity(entities: ptpEntities, deltaTime: Float(context.deltaTime))
        updateOpacity(entities: stationaryEntities, deltaTime: Float(context.deltaTime))
        updateOpacity(entities: glidingEntities, deltaTime: Float(context.deltaTime))
        
        guard let roomAnchor = roomAnchorEntities.first?.components[RoomAnchorComponent.self]?.roomAnchor else { return }

        for entity in fishEntities {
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
                if swim.stateDescriptor.originPoint == nil {
                    // no origin point - just swims around the room
                    swim = generateCubicPath(lastPath: swim, in: roomAnchor)
                } else {
                    // origin point - orbits that point
                    swim = generateCubicPath(lastPath: swim, around: swim.stateDescriptor.originPoint!, radius: swim.stateDescriptor.orbitRadius!)
                }
                
                swim.currentStepSpeed = Float.random(in: swim.minSpeed...swim.maxSpeed)
            }
            
            // Calculate Position
            var currentPos = cubicBezier(t: swim.t, p0: swim.p0, p1: swim.p1, p2: swim.p2, p3: swim.p3)
            
            // 2. SMOOTHING: If 't' is very low (just started), blend the position
//            var currentPos = cubicBezier(t: swim.t, p0: swim.p0, p1: swim.p1, p2: swim.p2, p3: swim.p3)
            
            // If the fish is far from the Bezier start (p0), lerp it over a few frames
            if distance(entity.position, currentPos) > 0.01 {
                // This 'mix' prevents the snap by sliding the fish to the path over ~10 frames
                currentPos = simd_mix(entity.position, currentPos, [0.1, 0.1, 0.1])
            }
            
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
        
        for entity in ptpEntities {
            guard !entity.components.has(GrabbedComponent.self) else {
                continue
            }
            guard var ptp = entity.components[PointToPointComponent.self] else { continue }
            
            let position = entity.position
            
            // calculate distance to target
            let toTarget = ptp.targetPoint - position
            let distance = simd_length(toTarget)
            
            if distance <= ptp.stopDistance {
                let finalPosition: SIMD3<Float>
                if ptp.stateDescriptor.originPoint == nil && ptp.stateDescriptor.orbitRadius == nil {
                    finalPosition = randomPointInside(anchor: roomAnchor)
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
            ptp.speed += (ptp.maxSpeed - ptp.speed) * 3.0 * Float(context.deltaTime)
            
            // move forward based on new rotation and velocity
            let newForward = normalize(entity.transform.matrix.columns.2.xyz)
            entity.position += newForward * ptp.speed * Float(context.deltaTime)
            
            entity.components[PointToPointComponent.self] = ptp
        }
        
        for entity in stationaryEntities {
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
//            
        }
        
        for entity in glidingEntities {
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

func setUpMoving(template: Entity, motionDescriptor: MotionDescriptor, anchor: RoomAnchor) -> Entity {
    let fish = template.clone(recursive: true)
    
    fish.scale = [motionDescriptor.scale, motionDescriptor.scale, motionDescriptor.scale]
    
    // set up Interaction on the parent
    // allow indirect interaction type
    fish.components.set(InputTargetComponent(allowedInputTypes: .indirect))

    // generate collisions shape matches the visual size you expect
    fish.generateCollisionShapes(recursive: true)
    
    fish.components.set(InfoComponent(text: assetNameToInfo[motionDescriptor.assetName, default: "Cool fish!"]))
    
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
    
    // set initial opacity to 0
    fish.components.set(OpacityComponent(opacity: 0))

    return fish
}

func setUpMoving(template: Entity, motionDescriptor: MotionDescriptor, originPoint: SIMD3<Float>, orbitRadius: Float) -> Entity {
    let fish = template.clone(recursive: true)
    
    fish.scale = [motionDescriptor.scale, motionDescriptor.scale, motionDescriptor.scale]
    
    // set up Interaction on the parent
    // allow indirect interaction type
    fish.components.set(InputTargetComponent(allowedInputTypes: .indirect))

    // generate collisions shape matches the visual size you expect
    fish.generateCollisionShapes(recursive: true)
    
    fish.components.set(InfoComponent(text: assetNameToInfo[motionDescriptor.assetName, default: "Cool fish!"]))
    
    // Assign individual starting paths
    var initialPath = generateCubicPath(lastPath: nil, around: originPoint, radius: orbitRadius)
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
    
    // set initial opacity to 0
    fish.components.set(OpacityComponent(opacity: 0))

    return fish
}

func setUpStationary(template: Entity, motionDescriptor: MotionDescriptor, anchor: RoomAnchor, originPoint: SIMD3<Float>? = nil) -> Entity {
    let fish = template.clone(recursive: true)
    
    let stateDescriptor = StateDescriptor(originPoint: originPoint, orbitRadius: nil)

    // set up Interaction on the parent
    // allow indirect interaction type
    fish.components.set(InputTargetComponent(allowedInputTypes: .indirect))

    // generate collisions shape matches the visual size you expect
    fish.generateCollisionShapes(recursive: true)

    fish.components.set(InfoComponent(text: assetNameToInfo[motionDescriptor.assetName, default: "Cool fish!"]))

    fish.name = motionDescriptor.displayName

    // Assign individual starting paths
    var stationaryComponent = StationaryComponent(
        stateDescriptor: stateDescriptor,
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
    fish.scale = [motionDescriptor.scale, motionDescriptor.scale, motionDescriptor.scale]
    
    // set initial opacity to 0
    fish.components.set(OpacityComponent(opacity: 0))
    
    return fish
}

func setUpPointToPoint(template: Entity, motionDescriptor: MotionDescriptor, anchor: RoomAnchor) -> Entity {
    print("Setting up clownfish")
    let fish = template.clone(recursive: true)
    fish.name = motionDescriptor.displayName
    
    // set up Interaction on the parent
    // allow indirect interaction type
    fish.components.set(InputTargetComponent(allowedInputTypes: .indirect))

    // generate collisions shape matches the visual size you expect
    fish.generateCollisionShapes(recursive: true)
    
    fish.components.set(InfoComponent(text: assetNameToInfo[motionDescriptor.assetName, default: "Cool fish!"]))
    
    let startPosition = randomPointInside(anchor: anchor)
    fish.position = startPosition
    
    let stateDescriptor = StateDescriptor(originPoint: nil, orbitRadius: nil)
    
    var componentDescriptor: PointToPointComponent? = nil
    if motionDescriptor.assetName == "Manta_Ray_Animated" {
        componentDescriptor = PointToPointComponent(
            stateDescriptor: stateDescriptor,
            targetPoint: startPosition,
            maxSpeed: 0.1,
            acceleration: 0.3,
            minTurnSpeed: 0.1,
            speed: 0.05,
            turnSpeed: 0.1
        )
    } else {
        componentDescriptor = PointToPointComponent(
            stateDescriptor: stateDescriptor,
            targetPoint: startPosition,
            maxSpeed: 1.0,
            acceleration: 1.2,
            minTurnSpeed: 0.5,
            speed: 1.0,
            turnSpeed: 0.5
        )
    }
    
    fish.components[PointToPointComponent.self] = componentDescriptor
    
    fish.scale = [motionDescriptor.scale, motionDescriptor.scale, motionDescriptor.scale]
    
    if let animation = fish.availableAnimations.first {
        let controller = fish.playAnimation(animation.repeat())
        // Store it back in the component
        componentDescriptor!.animationController = controller
        controller.speed = 1.0
    }
    
//    let physicsMaterial = PhysicsMaterialResource.generate(restitution: 0.0)
    let bounds = fish.visualBounds(relativeTo: nil)
    let uiOrigin = Entity()
    fish.addChild(uiOrigin)
    
    // set initial opacity to 0
    fish.components.set(OpacityComponent(opacity: 0))
    
    return fish
}

func setUpPointToPoint(template: Entity, motionDescriptor: MotionDescriptor, originPoint: SIMD3<Float>, orbitRadius: Float) -> Entity {
    print("setting up orbital clownfish")
    let fish = template.clone(recursive: true)
    fish.name = motionDescriptor.displayName
    
    // set up Interaction on the parent
    // allow indirect interaction type
    fish.components.set(InputTargetComponent(allowedInputTypes: .indirect))

    // generate collisions shape matches the visual size you expect
    fish.generateCollisionShapes(recursive: true)
    
    fish.components.set(InfoComponent(text: assetNameToInfo[motionDescriptor.assetName, default: "Cool fish!"]))
    
    let startPosition = randomPointAround(originPoint: originPoint, orbitRadius: orbitRadius)
    fish.position = startPosition
    
    let stateDescriptor = StateDescriptor(originPoint: originPoint, orbitRadius: orbitRadius)
    
    var componentDescriptor: PointToPointComponent? = nil
    componentDescriptor = PointToPointComponent(
        stateDescriptor: stateDescriptor,
        targetPoint: startPosition,
        maxSpeed: 1.0,
        acceleration: 1.2,
        minTurnSpeed: 0.5,
        speed: 1.0,
        turnSpeed: 0.5
    )
    
    fish.components[PointToPointComponent.self] = componentDescriptor
    
    fish.scale = [motionDescriptor.scale, motionDescriptor.scale, motionDescriptor.scale]
    
    if let animation = fish.availableAnimations.first {
        let controller = fish.playAnimation(animation.repeat())
        // Store it back in the component
        componentDescriptor!.animationController = controller
        controller.speed = 1.0
    }
    
//    let physicsMaterial = PhysicsMaterialResource.generate(restitution: 0.0)
    let bounds = fish.visualBounds(relativeTo: nil)
    let uiOrigin = Entity()
    fish.addChild(uiOrigin)
    
    // set initial opacity to 0
    fish.components.set(OpacityComponent(opacity: 0))
    
    return fish
}

func setUpGliding(template: Entity, motionDescriptor: MotionDescriptor, anchor: RoomAnchor) -> Entity{
    let fish = template.clone(recursive: true)
    fish.scale = [motionDescriptor.scale, motionDescriptor.scale, motionDescriptor.scale]
    
    // set up Interaction on the parent
    // allow indirect interaction type
    fish.components.set(InputTargetComponent(allowedInputTypes: .indirect))

    // generate collisions shape matches the visual size you expect
    fish.generateCollisionShapes(recursive: true)
    
    var startPosition = randomPointInside(anchor: anchor)
    startPosition.y = 2
    
    let stateDescriptor = StateDescriptor(originPoint: nil, orbitRadius: nil)
    
    fish.components.set(InfoComponent(text: assetNameToInfo[motionDescriptor.assetName, default: "Cool fish!"]))
    
    fish.components[GlidingComponent.self] = GlidingComponent(
        stateDescriptor: stateDescriptor,
        timeOutsideRoom: 0,
        localUpward: SIMD3<Float>(0, 1, 0),
        localForward: SIMD3<Float>(0, 0, 1),
        speed: 0.6,
        inRoom: true,
        isTurning: false
    )
    
    if let animation = fish.availableAnimations.first {
        let controller = fish.playAnimation(animation.repeat())
        controller.speed = 1.0
    }
    
    fish.position = startPosition
    
    // set initial opacity to 0
    fish.components.set(OpacityComponent(opacity: 0))
    
    return fish
}
