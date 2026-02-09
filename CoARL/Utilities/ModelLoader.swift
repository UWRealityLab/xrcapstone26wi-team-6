/*
See the LICENSE.txt file for this sample’s licensing information.

Abstract:
The class that loads available USDZs and reports loading progress.
*/

import Foundation
import RealityKit
import RealityKitContent
import SwiftUI

@MainActor
@Observable
final class ModelLoader {
    var didStartLoading = false
    private(set) var progress: Float = 0.0
    private var filesLoaded: Int = 0

    /// List of descriptors to load
    let descriptors: [ModelDescriptor]
    
    /// Loaded model entities mapped by file name
    private(set) var models: [String: StaticPlacedObject] = [:]
    
    init(descriptors: [ModelDescriptor]) {
        self.descriptors = descriptors
    }
    
    var didFinishLoading: Bool { progress >= 1.0 }
    
    /// Load all models in the descriptor list from the RealityKitContent bundle
    func loadObjects() async {
        filesLoaded = 0
        progress = 0.0
        didStartLoading = true
        models = [:]
        
        guard !descriptors.isEmpty else { return }
        
        await withTaskGroup(of: Void.self) { group in
            for descriptor in descriptors {
                group.addTask {
                    await self.loadModel(for: descriptor)
                    await self.updateProgress()
                }
            }
        }
    }
    
//    func loadModelEntity(named name: String) async throws -> ModelEntity {
//        return try await Model3D(named: name, bundle: RealityKitContent.realityKitContentBundle).toModelEntity()
//    }
    
    /// Load a single model for a given descriptor
    private func loadModel(for descriptor: ModelDescriptor) async {
        do {
            let entity = try await Entity(named: descriptor.fileName, in: RealityKitContent.realityKitContentBundle)
            entity.name = descriptor.fileName
            models[descriptor.fileName] = StaticPlacedObject(descriptor: descriptor, renderContentToClone: entity)
        } catch {
            print("Failed to load model \(descriptor.fileName): \(error)")
        }
    }
    
    /// Update progress after each model is loaded
    private func updateProgress() async {
        filesLoaded += 1
        progress = Float(filesLoaded) / Float(descriptors.count)
    }
}
