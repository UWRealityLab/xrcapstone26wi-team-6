//
//  AnimationView.swift
//  CoARL
//
//  Created by anayap on 2/8/26.
//

import SwiftUI
import RealityKit
import RealityKitContent

let yAxis: SIMD3<Float> = [0, 1, 0]

let orbit = OrbitAnimation(
    name: "orbit",
    duration: 5,
    axis: yAxis,
    spinClockwise: false,
    orientToPath: true,
    rotationCount: 1,
    bindTarget: .transform,
    isAdditive: true
)

struct AnimationView: View {
    var body: some View {
        RealityView { content in
            do {
                let orbitAnim = try AnimationResource.generate(with: orbit)
                if let entity = try? await Entity(named: "Fish_Animated", in: realityKitContentBundle) {
                    content.add(entity)
                    entity.scale = SIMD3<Float>(0.01, 0.01, 0.01)
                    entity.position = SIMD3<Float>(0, 0, -15)
                    entity.playAnimation(orbitAnim.repeat())
                    if (!entity.availableAnimations.isEmpty) {
                        entity.playAnimation(entity.availableAnimations[0].repeat())
                    }
                }
            } catch {
                print(error)
            }
        }
    }
}

#Preview("Animated", immersionStyle: .mixed) {
    AnimationView()
        .frame(width: 400, height: 300)
}

