//
//  FishOrbitView.swift
//  CoARL
//
//  Created by Benito Correa on 2/20/26.
//

import SwiftUI
import RealityKit
import Combine

struct FishOrbitView: View {

    struct Fish {
        let entity: ModelEntity
        let radius: Float
        let speed: Float
        let yOffset: Float
    }

    @State private var fishes: [Fish] = []
    @State private var timer: AnyCancellable?

    var body: some View {

        RealityView { content in

            // ✅ Root entity (REAL scene root)
            let root = Entity()
            content.add(root)

            // Anchor positioned in world
            let coralAnchor = AnchorEntity(world: [0,0,0])
            root.addChild(coralAnchor)

            // Coral visualization
            let coral = ModelEntity(
                mesh: .generateBox(size: 0.05),
                materials: [SimpleMaterial(color: .orange, isMetallic: false)]
            )
            coralAnchor.addChild(coral)

            // ---- Create fish ----
            var createdFish: [Fish] = []

            for _ in 0..<10 {

                let fishEntity = ModelEntity(
                    mesh: .generateSphere(radius: 0.05),
                    materials: [SimpleMaterial(color: .cyan, isMetallic: false)]
                )

                coralAnchor.addChild(fishEntity)

                createdFish.append(
                    Fish(
                        entity: fishEntity,
                        radius: Float.random(in: 0.15...0.25),
                        speed: Float.random(in: 0.8...1.5),
                        yOffset: Float.random(in: -0.02...0.02)
                    )
                )
            }

            fishes = createdFish

            // ---- Orbit update loop ----
            var time: Float = 0

            timer = Timer
                .publish(every: 1.0/60.0, on: .main, in: .common)
                .autoconnect()
                .sink { _ in

                    time += 1.0/60.0

                    for fish in fishes {

                        let angle = time * fish.speed

                        let x = fish.radius * cos(angle)
                        let z = fish.radius * sin(angle)
                        let y =
                            0.02 * sin(time * fish.speed)
                            + fish.yOffset

                        fish.entity.position = [x, y, z]

                        fish.entity.look(
                            at: .zero,
                            from: fish.entity.position,
                            relativeTo: coralAnchor
                        )
                    }
                }
        }
        .ignoresSafeArea()
    }
}

struct FishOrbitViewPreview: PreviewProvider {
    static var previews: some View {
        FishOrbitView()
    }
}
