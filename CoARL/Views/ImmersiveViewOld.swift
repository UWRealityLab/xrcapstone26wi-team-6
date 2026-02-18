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

let motionDescriptors: [MotionDescriptor] = [
    MotionDescriptor(
        assetName: "Angelfish_Animated",
        count: 10,
        targetLengthMeters: 0.1,
        motion: MotionStyle.moving,
        minStepSpeed: 0.1,
        maxStepSpeed: 0.6,
        animSpeedScale: 5.0
    ),
    MotionDescriptor(
        assetName: "Moon_Jellyfish_Animated",
        count: 5,
        targetLengthMeters: 0.1,
        motion: MotionStyle.stationary,
        minStepSpeed: 0.5,
        maxStepSpeed: 3,
        animSpeedScale: 5.0
    )
]

struct ImmersiveViewOld: View {
    @State private var placementManager: PlacementManager?
    @State private var pathManager: PathManager?
    @State private var didSpawn = false
    @State private var headAnchorRoot = Entity()
    var appState: AppState

    // Add the environment dismiss handler so we can close the immersive space
    @Environment(\.dismissImmersiveSpace) private var dismissImmersiveSpace

    var body: some View {
        RealityView { content in
            // 1. Initialize the manager
            let manager = PlacementManager(appState: appState)
            self.placementManager = manager
            
            // 2. Add the root entity where all fish will be placed
            // Note: You need to make 'rootEntity' internal or public in PlacementManager
            content.add(manager.rootEntity)

//            for motionDescriptor in motionDescriptors {
//                if let template = try? await Entity(named: motionDescriptor.assetName, in: realityKitContentBundle) {
//                    for _ in 0..<motionDescriptor.count {
//                        switch motionDescriptor.motion {
//                        case .moving:
//                            let fish = setUpMoving(template: template, motionDescriptor: motionDescriptor, bounds: headAnchorRoot)
//                            content.add(fish)
//                        case .stationary:
//                            let fish = setUpStationary(template: template, motionDescriptor: motionDescriptor, bounds: headAnchorRoot)
//                            content.add(fish)
//                        default:
//                            fatalError("Nope")
//                        }
//                        
//                    }
//                }
//            }
            
            // Tell AppState we are live
//            appState.immersiveSpaceOpened(with: manager, and: nil)
            
        }
        .overlay(alignment: .topTrailing) {
            // Provide an in-content exit button so the user can always exit the space
            Button {
                Task {
                    // Ask the system to dismiss the immersive space and update app state
                    await dismissImmersiveSpace()
                    appState.didLeaveImmersiveSpace()
                }
            } label: {
                // Keep the label simple and visible in immersive contexts
                Image(systemName: "xmark.circle.fill")
                    .font(.title)
                    .foregroundStyle(.white)
                    .shadow(radius: 2)
                    .padding(20)
            }
            .accessibilityLabel("Exit Immersive Space")
        }
        .onDisappear {
            // Ensure app state is cleaned up if the immersive space is dismissed by other means
            appState.didLeaveImmersiveSpace()
        }
        .task {
            // 3. Start the ARKit Session for Plane Detection
            let planeData = PlaneDetectionProvider(alignments: [.horizontal])
            let worldTracking = WorldTrackingProvider()
            let roomTracking = RoomTrackingProvider()
            
            do {
                try await appState.arkitSession.run([planeData])
                
                Task {
                    // 4. Feed the updates to your PlacementManager
                    for await update in planeData.anchorUpdates {
                        if ![.floor, .table, .seat].contains(update.anchor.surfaceClassification) {
                            continue
                        }
                        await placementManager?.handlePlaneUpdate(update)
                    }
                }
                
                Task {
                    for await update in roomTracking.anchorUpdates {
                        // Update your "confines" logic
                        try await pathManager?.handleRoomUpdate(update)
                    }
                }
            } catch {
                print("ARKit Session failed: \(error)")
            }
        }
    }
}
