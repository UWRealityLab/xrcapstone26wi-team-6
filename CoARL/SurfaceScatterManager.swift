//
//  SurfaceScatterManager.swift
//  CoARL
//
//  Created on 1/29/26.
//

import RealityKit
import RealityKitContent
import Foundation
import ARKit

// MARK: - Model Spec

struct DispersedModelSpec {
    let modelName: String
    let percentage: Float           // must sum to 100
    let heightRangeMeters: ClosedRange<Float>
}

// MARK: - Density Enum

enum SurfaceDensity {
    case none
    case low
    case medium
    case high

    var modelsPerSquareMeter: Float {
        switch self {
        case .none: return 0
        case .low: return 2
        case .medium: return 4
        case .high: return 7
        }
    }
}

// MARK: - Surface Config

struct SurfaceConfig {
    let classification: SurfaceClassification
    let density: SurfaceDensity
}

// MARK: - Manager

@MainActor
final class SurfaceScatterManager {

    private let modelSpecs: [DispersedModelSpec]
    private let surfaceConfigs: [SurfaceConfig]

    private var hasPlacedModels = false
    private var placedPositions: [SIMD3<Float>] = []

    // Tuning parameters
    private let minimumSpacing: Float = 0.25
    private let jitterAmount: Float = 0.15

    init(modelSpecs: [DispersedModelSpec],
         surfaceConfigs: [SurfaceConfig]) {
        self.modelSpecs = modelSpecs
        self.surfaceConfigs = surfaceConfigs
    }

    // MARK: - Setup plane detection

    func setupPlaneDetection(content: RealityViewContent) {
        let anchor = AnchorEntity(.plane(.horizontal,
                                         classification: .any,
                                         minimumBounds: [0.3, 0.3]))
        content.add(anchor)
    }

    // MARK: - Handle detected plane

    func processPlaneAnchor(_ planeAnchor: PlaneAnchor,
                            content: RealityViewContent) async {

        guard !hasPlacedModels else { return }

        guard let config = surfaceConfigs.first(where: {
            $0.classification == planeAnchor.classification
        }) else { return }

        let extent = planeAnchor.extent
        let area = extent.x * extent.z
        let count = Int(area * config.density.modelsPerSquareMeter)

        guard count > 0 else { return }

        let anchorEntity = AnchorEntity(anchor: planeAnchor)
        content.add(anchorEntity)

        let positions = generatePositions(count: count,
                                          extent: extent)

        for position in positions {
            let spec = chooseWeightedModelSpec()
            let scale = Float.random(in: spec.scaleRange)

            guard let entity = try? await Entity(named: spec.modelName,
                                                 in: realityKitContentBundle)
            else { continue }

            // Apply scale
            entity.scale = SIMD3<Float>(repeating: scale)

            // Initial position on plane
            entity.position = position

            // Ensure object rests on surface by bottom
            entity.generateCollisionShapes(recursive: true)
            let bounds = entity.visualBounds(relativeTo: nil)
            let yOffset = bounds.extents.y / 2
            entity.position.y += yOffset

            anchorEntity.addChild(entity)
        }

        hasPlacedModels = true
    }

    // MARK: - Generate evenly spaced positions with jitter + no overlap

    private func generatePositions(count: Int,
                                   extent: SIMD3<Float>) -> [SIMD3<Float>] {

        var results: [SIMD3<Float>] = []

        let gridSize = Int(ceil(sqrt(Float(count))))
        let stepX = extent.x / Float(gridSize)
        let stepZ = extent.z / Float(gridSize)

        for i in 0..<gridSize {
            for j in 0..<gridSize {
                if results.count >= count { break }

                var x = (-extent.x / 2) + Float(i) * stepX
                var z = (-extent.z / 2) + Float(j) * stepZ

                x += Float.random(in: -jitterAmount...jitterAmount)
                z += Float.random(in: -jitterAmount...jitterAmount)

                let candidate = SIMD3<Float>(x, 0, z)

                if isFarEnough(candidate) {
                    results.append(candidate)
                    placedPositions.append(candidate)
                }
            }
        }

        return results
    }

    private func isFarEnough(_ candidate: SIMD3<Float>) -> Bool {
        for pos in placedPositions {
            if distance(candidate, pos) < minimumSpacing {
                return false
            }
        }
        return true
    }

    // MARK: - Weighted random model selection

    private func chooseWeightedModelSpec() -> DispersedModelSpec {
        let total = modelSpecs.reduce(0) { $0 + $1.percentage }
        let r = Float.random(in: 0..<total)

        var cumulative: Float = 0
        for spec in modelSpecs {
            cumulative += spec.percentage
            if r < cumulative {
                return spec
            }
        }
        return modelSpecs.last!
    }
}
