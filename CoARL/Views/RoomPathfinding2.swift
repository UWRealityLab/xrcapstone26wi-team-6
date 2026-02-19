import SwiftUI
import RealityKit
import RealityKitContent
import simd

let animalDescriptors: [MotionDescriptor] = [
    MotionDescriptor(
        assetName: "Angelfish_Animated",
        count: 10,
        targetLengthMeters: 0.1,
        motion: MotionStyle.moving,
        minStepSpeed: 0.1,
        maxStepSpeed: 0.6,
        animSpeedScale: 5.0
    ),
    MotionDescriptor(
        assetName: "Moon_Jellyfish_Animated",
        count: 5,
        targetLengthMeters: 0.1,
        motion: MotionStyle.stationary,
        minStepSpeed: 0.5,
        maxStepSpeed: 3,
        animSpeedScale: 5.0
    )
]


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
            
            // 2. Setup Multiple Fish
//            for motionDescriptor in animalDescriptors {
//                if let template = try? await Entity(named: motionDescriptor.assetName, in: realityKitContentBundle) {
//                    for _ in 0..<motionDescriptor.count {
//                        switch motionDescriptor.motion {
//                        case .moving:
//                            let fish = setUpMoving(template: template, motionDescriptor: motionDescriptor, bounds: cube)
//                            anchor.addChild(fish)
//                        case .stationary:
//                            let fish = setUpStationary(template: template, motionDescriptor: motionDescriptor, bounds: cube)
//                            anchor.addChild(fish)
//                        default:
//                            fatalError("Nope")
//                        }
//                        
//                    }
//                }
//            }
            
            content.add(anchor)
        }
    }
}

#Preview(immersionStyle: .mixed) {
    RoomPathfindingView2()
}
