//
//  AnimationView.swift
//  CoARL
//
//  Created by anayap on 2/8/26.
//

import SwiftUI
import RealityKit
import RealityKitContent

let yAxis: SIMD3<Float> = [0, 0, 1]
let startingPosition: SIMD3<Float> = [1 , 0, 0]

let orbit = OrbitAnimation(
    name: "orbit",
    duration: 5,
    axis: yAxis,
    startTransform: Transform(translation: startingPosition),
    spinClockwise: true,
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
                if let entity = try? await Entity(named: "animated_cardinalfish", in: realityKitContentBundle) {
                    print()
                    content.add(entity)
                    entity.position = SIMD3<Float>(0, 0, -10)
                    entity.playAnimation(orbitAnim.repeat())
                    if (!entity.availableAnimations.isEmpty) {
                        let swim_anim = entity.playAnimation(entity.availableAnimations[0].repeat())
                        swim_anim.speed = 2.0 // play around with this!
                    }
                    entity.position = SIMD3<Float>(0, 0, -10)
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

