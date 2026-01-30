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
                    await placementManager?.handlePlaneUpdate(update)
                }
            } catch {
                print("ARKit Session failed: \(error)")
            }
        }
    }
}

//struct ImmersiveView: View {
//    var appState: AppState
//    let immersiveSpaceID = "Coral Reef"
//    
//    var body: some View {
//            RealityView { content in
//                // Add the initial RealityKit content
//                if let immersiveContentEntity = try? await Entity(named: "Immersive", in: realityKitContentBundle) {
//                    content.add(immersiveContentEntity)
//
//                    // Put skybox here.  See example in World project available at
//                    // https://developer.apple.com/
//                }
//            }
//        }
//}
