import SwiftUI
import RealityKit
import RealityKitContent
import OSLog

// MARK: - Components

//struct SwimmingComponent: Component {
//    var p0: SIMD3<Float>      // Start point
//    var p1: SIMD3<Float>      // Control point
//    var p2: SIMD3<Float>      // End point
//    var t: Float = 0.0        // Progress (0.0 to 1.0)
//    
//    // Speed range for "per-step" variation
//    var minSpeed: Float = 0.2
//    var maxSpeed: Float = 0.5
//    var currentStepSpeed: Float = 0.3
//}

struct SwimmingComponent: Component {
    var p0, p1, p2, p3: SIMD3<Float>
    var t: Float = 0.0
    var minSpeed: Float = 0.2
    var maxSpeed: Float = 0.4
    var currentStepSpeed: Float = 0.3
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

//func generateNewPath(from currentEnd: SIMD3<Float>, in cube: Entity) -> SwimmingComponent {
//    let p0 = currentEnd
//    let p2 = randomPointInside(cube: cube)
//    
//    // Control point: mid-point with a random offset to create an arc
//    let midPoint = (p0 + p2) / 2
//    let offset = SIMD3<Float>.random(in: -0.8...0.8)
//    let p1 = midPoint + offset
//    
//    let minS: Float = 0.15
//    let maxS: Float = 0.45
//    
//    return SwimmingComponent(
//        p0: p0, p1: p1, p2: p2, t: 0,
//        minSpeed: minS, maxSpeed: maxS,
//        currentStepSpeed: Float.random(in: minS...maxS)
//    )
//}

func generateCubicPath(lastPath: SwimmingComponent?, in cube: Entity) -> SwimmingComponent {
    let p0: SIMD3<Float>
    let p1: SIMD3<Float>
    
    if let last = lastPath {
        p0 = last.p3 // Start where we ended
        // Reflect the last control point (last.p2) over the end point (last.p3)
        // This ensures the entry tangent matches the exit tangent
        p1 = p0 + (last.p3 - last.p2)
    } else {
        // Initial path generation
        p0 = randomPointInside(cube: cube)
        p1 = p0 + SIMD3<Float>.random(in: -0.5...0.5)
    }
    
    let p2 = randomPointInside(cube: cube)
    let p3 = randomPointInside(cube: cube)
    
    return SwimmingComponent(p0: p0, p1: p1, p2: p2, p3: p3, t: 0)
}

// MARK: - View

struct RoomPathfindingView: View {
    @State private var subscription: EventSubscription?

    var body: some View {
        RealityView { content in
            do {
                let anchor = AnchorEntity(world: .zero)
                
                // 1. Setup Room Cube
                let cube = ModelEntity(
                    mesh: .generateBox(size: SIMD3<Float>(2, 1.5, 3)),
                    materials: [SimpleMaterial(color: .cyan.withAlphaComponent(0.1), isMetallic: false)]
                )
                cube.position = [0, 1.5, -5]
                cube.name = "room"
                anchor.addChild(cube)
                
                // 2. Setup Fish
                let fish = try await Entity(named: "Clownfish_Animated", in: realityKitContentBundle)
                fish.scale = SIMD3<Float>(0.25, 0.25, 0.25)
                fish.name = "fish"
                
                // Initialize the first cubic path
                let initialPath = generateCubicPath(lastPath: nil, in: cube)
                fish.components[SwimmingComponent.self] = initialPath
                fish.position = initialPath.p0
                
                anchor.addChild(fish)
                content.add(anchor)
                
                // 3. Update Loop
                subscription = content.subscribe(to: SceneEvents.Update.self) { event in
                    let deltaTime = Float(event.deltaTime)
                    
                    guard var swim = fish.components[SwimmingComponent.self] as? SwimmingComponent else { return }
                    
                    // A. Per-step speed variation
                    swim.currentStepSpeed = Float.random(in: swim.minSpeed...swim.maxSpeed)
                    
                    // B. Advance t
                    swim.t += swim.currentStepSpeed * deltaTime
                    
                    // C. Check for Handoff
                    if swim.t >= 1.0 {
                        // Pass the CURRENT swim component to generate the NEXT smooth path
                        fish.components[SwimmingComponent.self] = generateCubicPath(lastPath: swim, in: cube)
                        return
                    }
                    
                    // D. Calculate Cubic Position and Look Ahead
                    let currentPos = cubicBezier(t: swim.t, p0: swim.p0, p1: swim.p1, p2: swim.p2, p3: swim.p3)
                    // Look a bit further ahead (0.05) for smoother rotation tracking
                    let nextPos = cubicBezier(t: min(swim.t + 0.05, 1.0), p0: swim.p0, p1: swim.p1, p2: swim.p2, p3: swim.p3)
                    
                    // E. Apply Transform (Locks Roll with [0, 1, 0])
                    fish.look(at: nextPos, from: currentPos, upVector: [0, 1, 0], relativeTo: nil)
                    fish.position = currentPos
                    
                    // Save state back to component
                    fish.components[SwimmingComponent.self] = swim
                }
            } catch {
                print("Error loading fish asset: \(error)")
            }
        }
    }
}

#Preview(immersionStyle: .mixed) {
    RoomPathfindingView()
}
