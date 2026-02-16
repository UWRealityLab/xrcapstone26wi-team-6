//
//  AnimationView.swift
//  CoARL
//
//  Created by anayap on 2/16/26.
//

import SwiftUI
import RealityKit
import RealityKitContent
import ARKit
import OSLog

/// The white material that responds to lighting.
let whiteMaterial = SimpleMaterial(color: .white, isMetallic: false)

let roomSize = SIMD3<Float>(2.0, 1.5, 3.0)
let cubeMesh = MeshResource.generateBox(size: roomSize)
let material = SimpleMaterial(color: .cyan.withAlphaComponent(0.2), isMetallic: false)

let roomCube = ModelEntity(mesh: cubeMesh, materials: [material])

let logger = Logger(subsystem: "com.myapp", category: "network")

//let localForward = SIMD3<Float>(0, -1, 0) // change per asset if needed
//let speed = 10.0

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

func randomPointInside(cube: Entity) -> SIMD3<Float> {
    // Get cube bounds in its own local space
    let bounds = cube.visualBounds(relativeTo: cube)

    let x = Float.random(in: bounds.min.x...bounds.max.x)
    let y = Float.random(in: bounds.min.y...bounds.max.y)
    let z = Float.random(in: bounds.min.z...bounds.max.z)

    let localPoint = SIMD3<Float>(x, y, z)

    // Convert to world space
    return cube.convert(position: localPoint, to: nil)
}

func distance(point1: SIMD3<Float>, point2: SIMD3<Float>) -> Float {
    let x_diff = (point1.x - point2.x)
    let y_diff = (point1.y - point2.y)
    let z_diff = (point1.z - point2.z)
    return sqrt(pow(x_diff, 2) + pow(y_diff, 2) + pow(z_diff, 2))
}

func isPointInsideCube(point: SIMD3<Float>, entity: Entity) -> Bool {
    let near = distance(point1: point, point2: entity.position) < 2
    print(near)
    let localPoint = entity.convert(position: point, from: nil)
    let bounds = entity.visualBounds(relativeTo: entity)
    
    return near || (localPoint.x >= bounds.min.x && localPoint.x <= bounds.max.x &&
           localPoint.y >= bounds.min.y && localPoint.y <= bounds.max.y &&
           localPoint.z >= bounds.min.z && localPoint.z <= bounds.max.z)
}

struct RoomMotionView: View {
    @State private var subscription: EventSubscription?

    let localForward = SIMD3<Float>(0, 0, 1)
    let localUpward = SIMD3<Float>(0, 1, 0)
    let speed: Float = 1

    var body: some View {
        RealityView { content in
            do {
                
                let anchor = AnchorEntity(world: .zero)
                
                // 1. Create the Room
                let cube = ModelEntity(
                    mesh: .generateBox(size: SIMD3<Float>(3, 2, 1.5)),
                    materials: [SimpleMaterial(color: .cyan.withAlphaComponent(0.2), isMetallic: false)]
                )
                cube.position = [0, 1.5, -5]
                cube.name = "room" // Naming helps finding it later
                anchor.addChild(cube)
                
                let cubeMarker = ModelEntity(
                    mesh: .generateSphere(radius: 0.1),
                    materials: [SimpleMaterial(color: .white, isMetallic: false)]
                )
                cubeMarker.position = cube.position
                anchor.addChild(cubeMarker)
                
                // 2. Create the Sphere
                //            let cone = ModelEntity(
                //                mesh: .generateCone(height: 0.5, radius: 0.1),
                //                materials: [SimpleMaterial(color: .white, isMetallic: false)]
                //            )
                var turning = false
                let cone = try await Entity(named: "Clownfish_Animated", in: realityKitContentBundle)
                cone.scale = SIMD3<Float>(0.5, 0.5, 0.5)
//                cone.orientation = simd_quatf(angle: .pi / 2, axis: .init(x: 0, y: 0, z: 0))
                randomizeOrientation(entity: cone)
                cone.position = randomPointInside(cube: cube)
                cone.name = "sphere"
                anchor.addChild(cone)
                
                content.add(anchor)
                
                // 3. Subscribe to the per-frame update event
                subscription = content.subscribe(to: SceneEvents.Update.self) { event in
                    let deltaTime = Float(event.deltaTime)
    
                    // Move the sphere
                    let forward = worldForward(of: cone, localForward: localForward)
                    cone.position += forward * speed * deltaTime
                    
                    let inCube = isPointInsideCube(point: cone.position, entity: cube)
                    // Check bounds
                    if inCube && turning {
                        turning = false
                    } else if !inCube && !turning {
                        turning = true
//                        turnAround(entity: cone, localForward: localForward)
                        turnAround(entity: cone, localUpward: localUpward)
                    }
                }
            } catch {
                print(error)
            }
        } update: { content in
            // This closure now only takes ONE argument: content
            // Usually left empty unless updating entities based on @State
        }
    }
}



#Preview("RoomMotion", immersionStyle: .mixed) {
    RoomMotionView()
        .frame(width: 400, height: 300)
}

