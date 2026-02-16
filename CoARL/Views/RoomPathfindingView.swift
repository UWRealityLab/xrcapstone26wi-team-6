import SwiftUI
import RealityKit
import RealityKitContent
import simd
import OSLog

// MARK: - Components
struct SwimmingComponent: Component {
    var p0, p1, p2, p3: SIMD3<Float>
    var t: Float = 0.0
    var minSpeed: Float = 0.05
    var maxSpeed: Float = 0.2
    var currentStepSpeed: Float = 0.3
}

struct FishConfigComponent: Component {
    // The direction the nose of the model points in its local space
    // If it's traveling backward, try [0, 0, 1] (Back) or [0, 0, -1] (Forward)
    var modelForward: SIMD3<Float> = [0, 0, -1]
    
    // The name of the animation from the USDZ file
    var swimAnimationName: String = "Swim_Cycle" // Check your file's animation names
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

func createPathMarker(at position: SIMD3<Float>, color: UIColor = .yellow) -> Entity {
    let marker = ModelEntity(
        mesh: .generateSphere(radius: 0.015), // Tiny sphere
        materials: [UnlitMaterial(color: color.withAlphaComponent(0.5))]
    )
    marker.position = position
    return marker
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
                
                let cone = ModelEntity(
                    mesh: .generateCone(height: 1, radius: 0.5),
                    materials: [whiteMaterial]
                )
                cone.position = [0, 2, -5]
                cone.orientation = simd_quatf(angle: .pi, axis: [1, 0, 0])
                cone.name = "room"
                anchor.addChild(cone)
                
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
                /*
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
                 */
                subscription = content.subscribe(to: SceneEvents.Update.self) { event in
                    let deltaTime = Float(event.deltaTime)
                    
                    guard var swim = fish.components[SwimmingComponent.self] as? SwimmingComponent else { return }
                    
                    // A. Advance t
                    swim.currentStepSpeed = Float.random(in: swim.minSpeed...swim.maxSpeed)
                    swim.t += swim.currentStepSpeed * deltaTime
                    
                    if swim.t >= 1.0 {
//                        fish.components[SwimmingComponent.self] = generateCubicPath(lastPath: swim, in: cube)
//                        return
                        // Clear old markers from the anchor
                                anchor.children.filter { $0.name == "pathMarker" }.forEach { $0.removeFromParent() }
                                
                                // Generate new path
                                let nextPath = generateCubicPath(lastPath: swim, in: cube)
                                fish.components[SwimmingComponent.self] = nextPath
                                
                                // --- VISUALIZE NEW PATH ---
                                // Create 20 dots along the new curve to see the future path
                                for i in 0...20 {
                                    let tempT = Float(i) / 20.0
                                    let pos = cubicBezier(t: tempT, p0: nextPath.p0, p1: nextPath.p1, p2: nextPath.p2, p3: nextPath.p3)
                                    let marker = createPathMarker(at: pos, color: i == 20 ? .green : .yellow)
                                    marker.name = "pathMarker"
                                    anchor.addChild(marker)
                                }
                                
                                // Also mark the Control Points (P1 and P2) in Red
                                let p1Marker = createPathMarker(at: nextPath.p1, color: .red)
                                p1Marker.name = "pathMarker"
                                anchor.addChild(p1Marker)
                                
                                let p2Marker = createPathMarker(at: nextPath.p2, color: .red)
                                p2Marker.name = "pathMarker"
                                anchor.addChild(p2Marker)
                                
                                return
                    }
                    
                    // B. Calculate Path Points
                    let currentPos = cubicBezier(t: swim.t, p0: swim.p0, p1: swim.p1, p2: swim.p2, p3: swim.p3)
                    let nextPos = cubicBezier(t: min(swim.t + 0.05, 1.0), p0: swim.p0, p1: swim.p1, p2: swim.p2, p3: swim.p3)
                    
                    // C. ZERO ROLL TRANSITION
                    let diff = nextPos - currentPos
                    
                    // 1. Calculate YAW (Left/Right)
                    let yaw = atan2(diff.x, diff.z)
                    let yawRotation = simd_quatf(angle: yaw, axis: [0, 1, 0])
                    
                    // 2. Calculate PITCH (Up/Down)
                    // We find the horizontal distance to calculate the angle of climb/dive
                    let horizontalDist = sqrt(diff.x * diff.x + diff.z * diff.z)
                    let pitch = -atan2(diff.y, horizontalDist)
                    let pitchRotation = simd_quatf(angle: pitch, axis: [1, 0, 0])
                    
                    // 3. Combine them (Yaw first, then Pitch)
                    // This ensures the fish stays upright relative to the world
                    fish.orientation = yawRotation * pitchRotation
                    fish.position = currentPos
                    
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
