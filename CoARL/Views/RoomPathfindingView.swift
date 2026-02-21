//import SwiftUI
//import RealityKit
//import RealityKitContent
//import simd
//import OSLog
//
//
//
//// MARK: - View
//
//struct RoomPathfindingView: View {
//    @State private var subscription: EventSubscription?
//
//    var body: some View {
//        RealityView { content in
//            do {
//                let anchor = AnchorEntity(world: .zero)
//                
//                // 1. Setup Room Cube
//                let cube = ModelEntity(
//                    mesh: .generateBox(size: SIMD3<Float>(2, 1.5, 3)),
//                    materials: [SimpleMaterial(color: .cyan.withAlphaComponent(0.1), isMetallic: false)]
//                )
//                cube.position = [0, 1.5, -5]
//                cube.name = "room"
//                anchor.addChild(cube)
//                
//                let cone = ModelEntity(
//                    mesh: .generateCone(height: 1, radius: 0.5),
//                    materials: [whiteMaterial]
//                )
//                cone.position = [0, 2, -5]
//                cone.orientation = simd_quatf(angle: .pi, axis: [1, 0, 0])
//                cone.name = "room"
//                anchor.addChild(cone)
//                
//                // 2. Setup Fish
//                let fish = try await Entity(named: "Angelfish_Animated", in: realityKitContentBundle)
//                fish.scale = SIMD3<Float>(0.01, 0.01, 0.01)
//                fish.name = "fish"
//                
//                // Initialize the first cubic path
////                let initialPath = generateCubicPath(lastPath: nil, in: cube)
//                fish.components[SwimmingComponent.self] = initialPath
//                fish.position = initialPath.p0
//                
//                anchor.addChild(fish)
//                content.add(anchor)
//                
//                // 3. Update Loop
//                /*
//                subscription = content.subscribe(to: SceneEvents.Update.self) { event in
//                    let deltaTime = Float(event.deltaTime)
//                    
//                    guard var swim = fish.components[SwimmingComponent.self] as? SwimmingComponent else { return }
//                    
//                    // A. Per-step speed variation
//                    swim.currentStepSpeed = Float.random(in: swim.minSpeed...swim.maxSpeed)
//                    
//                    // B. Advance t
//                    swim.t += swim.currentStepSpeed * deltaTime
//                    
//                    // C. Check for Handoff
//                    if swim.t >= 1.0 {
//                        // Pass the CURRENT swim component to generate the NEXT smooth path
//                        fish.components[SwimmingComponent.self] = generateCubicPath(lastPath: swim, in: cube)
//                        return
//                    }
//                    
//                    // D. Calculate Cubic Position and Look Ahead
//                    let currentPos = cubicBezier(t: swim.t, p0: swim.p0, p1: swim.p1, p2: swim.p2, p3: swim.p3)
//                    // Look a bit further ahead (0.05) for smoother rotation tracking
//                    let nextPos = cubicBezier(t: min(swim.t + 0.05, 1.0), p0: swim.p0, p1: swim.p1, p2: swim.p2, p3: swim.p3)
//                    
//                    // E. Apply Transform (Locks Roll with [0, 1, 0])
//                    fish.look(at: nextPos, from: currentPos, upVector: [0, 1, 0], relativeTo: nil)
//                    fish.position = currentPos
//                    
//                    // Save state back to component
//                    fish.components[SwimmingComponent.self] = swim
//                }
//                 */
//                subscription = content.subscribe(to: SceneEvents.Update.self) { event in
//                    let deltaTime = Float(event.deltaTime)
//                    
//                    guard var swim = fish.components[SwimmingComponent.self] as? SwimmingComponent else { return }
//                    
//                    // A. Advance t
//                    swim.currentStepSpeed = Float.random(in: swim.minSpeed...swim.maxSpeed)
//                    swim.t += swim.currentStepSpeed * deltaTime
//                    
//                    if swim.t >= 1.0 {
////                        fish.components[SwimmingComponent.self] = generateCubicPath(lastPath: swim, in: cube)
////                        return
//                        // Clear old markers from the anchor
//                                anchor.children.filter { $0.name == "pathMarker" }.forEach { $0.removeFromParent() }
//                                
//                                // Generate new path
//                                let nextPath = generateCubicPath(lastPath: swim, in: cube)
//                                fish.components[SwimmingComponent.self] = nextPath
//                                
//                                // --- VISUALIZE NEW PATH ---
//                                // Create 20 dots along the new curve to see the future path
//                                for i in 0...10 {
//                                    let tempT = Float(i) / 10.0
//                                    let pos = cubicBezier(t: tempT, p0: nextPath.p0, p1: nextPath.p1, p2: nextPath.p2, p3: nextPath.p3)
//                                    let marker = createPathMarker(at: pos, color: i == 20 ? .green : .yellow)
//                                    marker.name = "pathMarker"
//                                    anchor.addChild(marker)
//                                }
//                                
//                                // Also mark the Control Points (P1 and P2) in Red
//                                let p1Marker = createPathMarker(at: nextPath.p1, color: .red)
//                                p1Marker.name = "pathMarker"
//                                anchor.addChild(p1Marker)
//                                
//                                let p2Marker = createPathMarker(at: nextPath.p2, color: .red)
//                                p2Marker.name = "pathMarker"
//                                anchor.addChild(p2Marker)
//                                
//                                return
//                    }
//                    
//                    // B. Calculate Path Points
//                    let currentPos = cubicBezier(t: swim.t, p0: swim.p0, p1: swim.p1, p2: swim.p2, p3: swim.p3)
//                    let nextPos = cubicBezier(t: min(swim.t + 0.1, 1.0), p0: swim.p0, p1: swim.p1, p2: swim.p2, p3: swim.p3)
//                    
//                    // C. ZERO ROLL TRANSITION
//                    let diff = nextPos - currentPos
//                    
//                    // 1. Calculate YAW (Left/Right)
//                    let yaw = atan2(diff.x, diff.z)
//                    let yawRotation = simd_quatf(angle: yaw, axis: [0, 1, 0])
//                    
//                    // 2. Calculate PITCH (Up/Down)
//                    // We find the horizontal distance to calculate the angle of climb/dive
//                    let horizontalDist = sqrt(diff.x * diff.x + diff.z * diff.z)
//                    let pitch = -atan2(diff.y, horizontalDist)
//                    let pitchRotation = simd_quatf(angle: pitch, axis: [1, 0, 0])
//                    
//                    // 3. Combine them (Yaw first, then Pitch)
//                    // This ensures the fish stays upright relative to the world
//                    fish.orientation = yawRotation * pitchRotation
//                    fish.position = currentPos
//                    
//                    fish.components[SwimmingComponent.self] = swim
//                }
//            } catch {
//                print("Error loading fish asset: \(error)")
//            }
//        }
//    }
//}
//
//#Preview(immersionStyle: .mixed) {
//    RoomPathfindingView()
//}
