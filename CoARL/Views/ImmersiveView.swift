//
//  ImmersiveView.swift
//  CoARL
//
//  Created by anayap on 1/29/26.
//

import SwiftUI
import ARKit
import RealityKit
import RealityKitContent

struct ImmersiveView: View {
    @State private var placementManager: PlacementManager?
    var appState: AppState

    var body: some View {
        RealityView { content in
            // 1. Initialize the manager
            let manager = PlacementManager(appState: appState)
            self.placementManager = manager
            
            // 2. Add the root entity where all fish will be placed
            // Note: You need to make 'rootEntity' internal or public in PlacementManager
             content.add(manager.rootEntity)
            
            // Tell AppState we are live
            appState.immersiveSpaceOpened(with: manager)
            
        }
        .task {
            // 3. Start the ARKit Session for Plane Detection
            let planeData = PlaneDetectionProvider(alignments: [.horizontal])
            
            do {
                try await appState.arkitSession.run([planeData])
                
                // 4. Feed the updates to your PlacementManager
                for await update in planeData.anchorUpdates {
                    if ![.floor, .table, .seat].contains(update.anchor.surfaceClassification) {
                        continue
                    }
                    await placementManager?.handlePlaneUpdate(update)
                }
            } catch {
                print("ARKit Session failed: \(error)")
            }
        }
    }
}
