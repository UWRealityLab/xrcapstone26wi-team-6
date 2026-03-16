import Foundation
import RealityKit
import RealityKitContent
import ARKit
import SwiftUI

struct ModelDescriptor {
    let fileName: String
    let displayName: String
    let minScale: Float
    let maxScale: Float
    let density: Float       // objects per m²
}

struct CoralInfo: Decodable {
    let name: String
    let assetName: String
    let funFacts: [String]
    let imagePaths: [String]?
}

struct CoralInfoData: Identifiable {
    let id: String
    let modelFileName: String
    let displayName: String
    let funFact: String
    let imagePaths: [String]

    init(id: String, modelFileName: String, descriptor: ModelDescriptor? = nil) {
        self.id = id
        self.modelFileName = modelFileName
        
        // Prefer assetNameToInfo as the source of truth
        if let info = assetNameToInfo[modelFileName] {
            self.displayName = descriptor?.displayName ?? modelFileName
            self.funFact = info.body
            self.imagePaths = info.imagePaths
        } else if let url = Bundle.main.url(forResource: modelFileName, withExtension: "json"),
                  let data = try? Data(contentsOf: url),
                  let info = try? JSONDecoder().decode(CoralInfo.self, from: data) {
            self.displayName = info.name
            self.funFact = info.funFacts.randomElement() ?? info.name
            self.imagePaths = info.imagePaths ?? []
        } else {
            self.displayName = descriptor?.displayName ?? modelFileName
            self.funFact = modelFileName
            self.imagePaths = []
        }
    }
}

struct TrackedPlane {
    var anchor: PlaneAnchor
    let entity = Entity()
    var lastUpdateTime: TimeInterval
    var lastExtent: SIMD2<Float>
    var isStable: Bool = false
    var hasSpawned: Bool = false
    var placedPositions: [SIMD3<Float>] = []
    
    func area() -> Float {
        return lastExtent.x * lastExtent.y
    }
}

@Observable
@MainActor
final class PlacementManager {
    private var trackedPlanes: [UUID: TrackedPlane] = [:]
    private var spawnedCorals: [Entity] = []
    public var rootEntity: Entity
    private var appState: AppState?
    public let debug = false
    private var bubbleGenerator: BubbleGenerator?

    var activeInfoPanels: [CoralInfoData] = []
    var coralEntityMap: [String: StaticPlacedObject] = [:]

    private let panelAutoCloseDuration: TimeInterval = 10.0

    // Adjust these
    private let stabilityThreshold: Float = 0.05       // 5% change in size
    private let stabilityTime: TimeInterval = 0.5      // seconds
    private let placementOffset: Float = 0.01          // y-offset above plane
    private let planeTypeDensities: [SurfaceClassification : Float] = [
        .floor : 0.05,
        .table : 1.0
    ]
    
    init(appState: AppState?) {
        let root = Entity()
        self.rootEntity = root
        self.appState = appState

        let generator = BubbleGenerator(origin: [0, -0.5, -1.5])
        self.bubbleGenerator = generator
        root.addChild(generator.rootEntity)
        generator.start()
    }

    func handlePlaneUpdate(_ anchorUpdate: AnchorUpdate<PlaneAnchor>) async {
        let now = CACurrentMediaTime()
        let anchor = anchorUpdate.anchor

        switch anchorUpdate.event {
        case .removed:
            trackedPlanes.removeValue(forKey: anchor.id)
            return

        case .added:
            let extent2D = SIMD2(anchor.geometry.extent.width, anchor.geometry.extent.height)
            let tracked = TrackedPlane(anchor: anchor,
                                       lastUpdateTime: now,
                                       lastExtent: extent2D)
            trackedPlanes[anchor.id] = tracked

            if (debug) {
                let planeContainer = Entity()
                planeContainer.name = "debug_\(anchor.id)"
                planeContainer.setTransformMatrix(anchor.originFromAnchorTransform, relativeTo: nil)
                rootEntity.addChild(planeContainer)

                // Create a unit plane and scale it to the current extent
                let mesh = MeshResource.generatePlane(width: 1, depth: 1)
                let material = UnlitMaterial(color: .red.withAlphaComponent(0.5))
                let debugModel = ModelEntity(mesh: mesh, materials: [material])
                
                debugModel.name = "debugModel"
                debugModel.scale = [extent2D.x, 1, extent2D.y]
                debugModel.orientation = simd_quatf(angle: .pi / 2, axis: [1, 0, 0])
                
                planeContainer.addChild(debugModel)
            }
            fallthrough

        case .updated:
            // 1) Get the current tracked plane
            guard var plane = trackedPlanes[anchor.id] else {
                // If we missed the add, initialize defensively
                let extent2D = SIMD2(anchor.geometry.extent.width, anchor.geometry.extent.height)
                trackedPlanes[anchor.id] = TrackedPlane(anchor: anchor,
                                                        lastUpdateTime: now,
                                                        lastExtent: extent2D)
                return
            }

            // 2) Update anchor transform AND extent
            plane.anchor = anchor
            let newExtent2D = SIMD2(anchor.geometry.extent.width, anchor.geometry.extent.height)

            // 3) Stability logic: compare old vs new area
            let oldArea = plane.lastExtent.x * plane.lastExtent.y
            let newArea = newExtent2D.x * newExtent2D.y
            let epsilon: Float = 0.0001 // avoid division by zero
            let relativeChange = abs(newArea - oldArea) / max(oldArea, epsilon)

            if relativeChange < stabilityThreshold {
                if now - plane.lastUpdateTime >= stabilityTime {
                    plane.isStable = true
                }
            } else {
                plane.isStable = false
                plane.lastUpdateTime = now
            }
            
            let extent = anchor.geometry.extent
            // Current width and height from the new Extent struct
            let currentWidth = extent.width
            let currentHeight = extent.height
            if (debug) {
                if let container = rootEntity.findEntity(named: "debug_\(anchor.id)") {
                    // 1. Calculate the 'True Center' transform
                    // We multiply the anchor's world transform by the extent's relative transform
                    let worldTransform = anchor.originFromAnchorTransform * extent.anchorFromExtentTransform
                    container.setTransformMatrix(worldTransform, relativeTo: nil)

                    if let modelEntity = container.findEntity(named: "debugModel") as? ModelEntity {
                        // 2. Scale the unit mesh (1x1) to the current width/height
                        // In visionOS planes, width is X and height is Z (depth)
                        modelEntity.scale = SIMD3<Float>(currentWidth, 1.0, currentHeight)
                        modelEntity.orientation = simd_quatf(angle: .pi / 2, axis: [1, 0, 0])
                    }
                }
            }

            // 4) Persist the new extent
            plane.lastExtent = newExtent2D

            // 5) Write back the mutated struct
            trackedPlanes[anchor.id] = plane

            // 6) Spawn once when stable
            if plane.isStable && !plane.hasSpawned {
                plane.hasSpawned = true
                trackedPlanes[anchor.id] = plane
                
                Task {
                    await placeObjectsSequentially(on: plane)
                }
                
                if plane.anchor.surfaceClassification == .table {
                    Task {
                        try? await Task.sleep(nanoseconds: 100_000_000)
                        await addFishToPlane(to: plane)
                    }
                }
            }

        default:
            return
        }
    }
    
    private func placeObjectsSequentially(on trackedPlane: TrackedPlane) async {
        print("PLACING OBJECTS SEQUENTIALLY")
        guard let objects = appState?.models.values else { return }
        let anchor = trackedPlane.anchor
        let extent = anchor.geometry.extent
        
        let anchorParent = Entity()
        // Align parent to the center of the actual mesh
        let trueCenter = anchor.originFromAnchorTransform * extent.anchorFromExtentTransform
        anchorParent.setTransformMatrix(trueCenter, relativeTo: nil)
        rootEntity.addChild(anchorParent)
        
        for object in objects {
            let descriptor = object.descriptor
            let planeDensity = planeTypeDensities[
                trackedPlane.anchor.surfaceClassification,
                default: 0.25
            ]
            let planeArea = trackedPlane.area()
            let finalCount = Int(planeArea * descriptor.density * planeDensity)
            
            for _ in 0..<finalCount {
                let x = Float.random(in: -extent.width / 2...extent.width / 2)
                let y = Float.random(in: -extent.height / 2...extent.height / 2)
                
                // In visionOS: X and Y are the surface, Z is 'Up'
                let localPos = SIMD3<Float>(x, y, 0.01)
                
                guard let staticObject = appState?.models[descriptor.fileName] else { continue }
                let coral = StaticPlacedObject(descriptor: descriptor, renderContentToClone: staticObject.renderContent)
                
                // SAFETY TAG: Pruner will ignore this name
                coral.name = UUID().uuidString
                
                // object occlusion component
                let blendingComponent = EnvironmentBlendingComponent(
                    preferredBlendingMode: .occluded(by: .surroundings)
                )
                coral.components[EnvironmentBlendingComponent.self] = blendingComponent
                
                coral.position = localPos
                anchorParent.addChild(coral)
                self.spawnedCorals.append(coral)
                
                
                let targetSizeInMeters = Float.random(in: descriptor.minScale...descriptor.maxScale)
                let modelExtents = coral.renderContent.visualBounds(relativeTo: nil).extents
                let largestDimension = max(modelExtents.x, modelExtents.y, modelExtents.z)
                let scaleFactor = targetSizeInMeters / largestDimension
                
                let finalRot = Float.random(in: 0...(2 * .pi))
                let _ = animateCoralGrowthWithRotation(coral, targetScale: scaleFactor, finalRotation: finalRot)

                // Store coral info for later use (panels start closed)
                coralEntityMap[coral.name] = coral

                // Wait 0.1 seconds before spawning the next one
                try? await Task.sleep(nanoseconds: 100_000_000)
                
            }
            
            if let entity = try? await Entity(named: "Shiny_Fish", in: realityKitContentBundle) {
                entity.position = [0, 0, 1]
            }
        }
    }
    
    private func addFishToPlane(to trackedPlane: TrackedPlane) async {
        print("ADDING FISH TO PLANE")
        let anchor = trackedPlane.anchor
        let trueCenter = anchor.originFromAnchorTransform.translation
        let extent = anchor.geometry.extent
        
        let originPoint = SIMD3<Float>(trueCenter.x, trueCenter.y, trueCenter.z)
        
        let orbitRadius = Float(extent.width / 2)
        
        // initially just testing with clownfish
        await appState!.pathManager!.spawnFishOrbitPlane(originPoint: originPoint, orbitRadius: orbitRadius)
    }
    
    // MARK: - Coral Info Panel

    /// Called when the user taps a coral via system eye tracking + tap gesture.
    func handleCoralTap(_ entity: Entity) {
        // Walk up hierarchy to find the StaticPlacedObject
        var current: Entity? = entity
        while let e = current {
            if let coral = e as? StaticPlacedObject,
               coralEntityMap.values.contains(where: { $0 === coral }) {
                let coralId = coral.name
                // Toggle: close if already open, otherwise open
                if activeInfoPanels.contains(where: { $0.id == coralId }) {
                    closeCoralInfo(id: coralId)
                } else {
                    let data = CoralInfoData(id: coralId, modelFileName: coral.descriptor.fileName, descriptor: coral.descriptor)
                    openCoralInfo(data)
                }
                return
            }
            current = e.parent
        }
    }

    func openCoralInfo(_ data: CoralInfoData) {
        activeInfoPanels.append(data)
        // print("[CoralInfo] Opened panel for '\(data.modelFileName)', total active: \(activeInfoPanels.count)")
        // Auto-close after 30 seconds
        let panelId = data.id
        Task {
            try? await Task.sleep(nanoseconds: UInt64(panelAutoCloseDuration * 1_000_000_000))
            closeCoralInfo(id: panelId)
        }
    }

    func closeCoralInfo(id: String) {
        activeInfoPanels.removeAll { $0.id == id }
    }

    @discardableResult
    private func animateCoralGrowthWithRotation(_ coral: Entity, targetScale: Float, finalRotation: Float) -> Double {
        // 1. The "Stand Up" rotation: Convert Y-up model to Z-up anchor
        let standUpRotation = simd_quatf(angle: .pi / 2, axis: [1, 0, 0])
        
        // 2. The "Random Spin": Rotate around the Z-axis (the table's normal)
        let spinRotation = simd_quatf(angle: finalRotation, axis: [0, 0, 1])
        
        // Combine them: First stand up, then spin
        let combinedFinalRotation = spinRotation * standUpRotation
        
        // 3. Set the Initial State (Scale 0, and maybe a bit of "pre-spin")
        let preSpin = simd_quatf(angle: finalRotation - .pi/2, axis: [0, 0, 1]) * standUpRotation
        coral.transform.scale = .zero
        coral.transform.rotation = preSpin
        
        // 4. Define the Final State
        var finalTransform = coral.transform
        finalTransform.scale = [targetScale, targetScale, targetScale]
        finalTransform.rotation = combinedFinalRotation

        // 5. Animate
        let duration = Double.random(in: 1.0...2.0)
        coral.move(to: finalTransform,
                   relativeTo: coral.parent,
                   duration: duration,
                   timingFunction: .easeInOut)
        return duration
    }
}

extension PlacementManager {
    /// Run a given function at an approximate frequency.
    ///
    /// > Note: This method doesn’t take into account the time it takes to run the given function itself.
    @MainActor
    func run(function: () async -> Void, withFrequency hz: UInt64) async {
        while true {
            if Task.isCancelled {
                return
            }
            
            // Sleep for 1 s / hz before calling the function.
            let nanoSecondsToSleep: UInt64 = NSEC_PER_SEC / hz
            do {
                try await Task.sleep(nanoseconds: nanoSecondsToSleep)
            } catch {
                // Sleep fails when the Task is cancelled. Exit the loop.
                return
            }
            
            await function()
        }
    }
}
