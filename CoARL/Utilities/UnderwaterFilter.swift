//
//  UnderwaterFilter.swift
//  CoARL
//

import UIKit
import RealityKit

func createUnderwaterFilter() -> Entity {
    let root = Entity()

    // 1. Main blue tint sphere (inverted normals so it renders inside)
    let tintSphere = Entity()
    let mesh = MeshResource.generateSphere(radius: 50)
    var tintMaterial = UnlitMaterial()
    tintMaterial.color = .init(tint: UIColor(red: 0.0, green: 0.03, blue: 0.15, alpha: 0.7))
    tintMaterial.blending = .transparent(opacity: 0.9)
    tintSphere.components.set(ModelComponent(mesh: mesh, materials: [tintMaterial]))
    tintSphere.scale = SIMD3<Float>(repeating: -1)
    root.addChild(tintSphere)

    // 2. Soft directional light from above (sun filtering through water surface)
    let sunlight = Entity()
    var sunComponent = DirectionalLightComponent()
    sunComponent.color = UIColor(red: 0.4, green: 0.7, blue: 0.9, alpha: 1.0)
    sunComponent.intensity = 800
    sunlight.components.set(sunComponent)
    // Angle slightly downward to simulate light from the surface
    sunlight.orientation = simd_quatf(angle: -.pi / 3, axis: SIMD3<Float>(1, 0, 0))
    root.addChild(sunlight)

    // 3. Faint caustic-like point lights to fake light ripples
    let causticPositions: [SIMD3<Float>] = [
        SIMD3<Float>(0, 2.5, -2),
        SIMD3<Float>(-1.5, 3.0, -1),
        SIMD3<Float>(1.5, 2.8, -3),
        SIMD3<Float>(0.5, 3.2, 0.5),
        SIMD3<Float>(-1.0, 2.6, -4),
    ]

    for (i, pos) in causticPositions.enumerated() {
        let caustic = Entity()
        var pointLight = PointLightComponent()
        pointLight.color = UIColor(red: 0.5, green: 0.8, blue: 1.0, alpha: 1.0)
        pointLight.intensity = 300
        pointLight.attenuationRadius = 4.0
        caustic.components.set(pointLight)
        caustic.position = pos
        caustic.name = "caustic_\(i)"
        root.addChild(caustic)
    }

    // 4. Dim ambient fill from below (scattered light from ocean floor)
    let ambientBelow = Entity()
    var ambientComponent = DirectionalLightComponent()
    ambientComponent.color = UIColor(red: 0.1, green: 0.25, blue: 0.35, alpha: 1.0)
    ambientComponent.intensity = 200
    ambientBelow.components.set(ambientComponent)
    ambientBelow.orientation = simd_quatf(angle: .pi / 4, axis: SIMD3<Float>(1, 0, 0))
    root.addChild(ambientBelow)

    return root
}
