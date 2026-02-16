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

//func getRandomPointInBox(size: SIMD3<Float>) -> SIMD3<Float> {
//    SIMD3<Float>(
//        (Float.random(in: 0..<size.x)),
//        (Float.random(in: 0..<size.y)),
//        (Float.random(in: 0..<size.z))
//    )
//}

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

struct RoomMotionView: View {
    var body: some View {
        RealityView { content in
            do {
                roomCube.position = SIMD3<Float>(0, 1.5, -5)
                let anchor = AnchorEntity(world: .zero)
                anchor.addChild(roomCube)
                content.add(anchor)
                
                let sphere = MeshResource.generateCone(height: 0.5, radius: 0.1)
                let sphereEntity = ModelEntity(mesh: sphere, materials: [whiteMaterial])
                sphereEntity.orientation = simd_quatf(angle: .pi / 2, axis: .init(x: 0, y: 0, z: 1))
                sphereEntity.position = randomPointInside(cube: roomCube)
                anchor.addChild(sphereEntity)
            } catch {
                print(error)
            }
        }
    }
}

#Preview("RoomMotion", immersionStyle: .mixed) {
    RoomMotionView()
        .frame(width: 400, height: 300)
}

