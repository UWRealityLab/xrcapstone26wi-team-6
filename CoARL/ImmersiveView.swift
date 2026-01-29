//
//  ImmersiveView.swift
//  CoARL
//

import SwiftUI
import RealityKit
import RealityKitContent
import ARKit

struct ImmersiveView: View {

    @State private var scatterManager = SurfaceScatterManager(
        modelSpecs: [
            DispersedModelSpec(modelName: "Coral1",
                               percentage: 50,
                               heightRangeMeters: 0.8...1.2),
            DispersedModelSpec(modelName: "Coral2",
                               percentage: 30,
                               heightRangeMeters: 0.7...1.1),
            DispersedModelSpec(modelName: "Coral3",
                               percentage: 20,
                               heightRangeMeters: 0.9...1.3)
        ],
        surfaceConfigs: [
            SurfaceConfig(classification: .floor, density: .medium),
            SurfaceConfig(classification: .table, density: .low)
        ]
    )

    var body: some View {
        RealityView { content in

            // Add your immersive environment if desired
            if let immersiveContentEntity = try? await Entity(
                named: "Immersive",
                in: realityKitContentBundle
            ) {
                content.add(immersiveContentEntity)
            }

            // Enable horizontal plane detection
            scatterManager.setupPlaneDetection(content: content)

        } update: { content in

            for anchor in content.scene.anchors {
                if let planeAnchor = anchor.anchor as? PlaneAnchor {
                    Task {
                        await scatterManager.processPlaneAnchor(planeAnchor,
                                                                content: content)
                    }
                }
            }
        }
    }
}

#Preview(immersionStyle: .mixed) {
    ImmersiveView()
}
