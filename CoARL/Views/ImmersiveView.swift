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

struct FishData {
    let text: String
}

func handOrientation() -> simd_quatf? {
    guard let hand = HandTrackingSystem.latestRightHand,
          let skeleton = hand.handSkeleton else { return nil }
    
    // get wrist rotation
    let wrist = skeleton.joint(.wrist)
    let jointMatrix =
        hand.originFromAnchorTransform *
        wrist.anchorFromJointTransform

    return simd_quatf(jointMatrix)
}

struct ImmersiveView: View {
    @State private var placementManager: PlacementManager?
    @State private var pathManager: PathManager?
    @State private var grabbedEntity: Entity? = nil
    @State private var showFishPanel: Bool = false
    @State private var panelEntity: Entity? = nil
    @State private var activeFishData: FishData? = nil
    @State private var activePanelData: InfoPanelData? = nil
    @State private var lastHandRotation: simd_quatf? = nil
    @State private var worldTracking: WorldTrackingProvider?
    
    // We keep a reference to a head anchor just to find the user's position
    @State private var headTransform: Transform = Transform();
    
    var appState: AppState
    @Environment(\.dismissImmersiveSpace) private var dismissImmersiveSpace

    var body: some View {
        RealityView { content, attachments in
            let placementManager = PlacementManager(appState: appState)
            self.placementManager = placementManager
            let pathManager = PathManager(appState: appState)
            self.pathManager = pathManager
            
            content.add(placementManager.rootEntity)
            content.add(pathManager.rootEntity)
            content.add(createUnderwaterFilter())

            // 1. Add the head tracker to the scene (it's invisible)\
            let headAnchor = AnchorEntity(.head)
            headAnchor.anchoring.trackingMode = .continuous
            content.add(headAnchor)

            // 2. Setup the fish panel in World Space
            if let fishPanelEntity = attachments.entity(for: "fishPanel") {
                content.add(fishPanelEntity)
                fishPanelEntity.components.set(BillboardComponent())
                fishPanelEntity.isEnabled = false
                self.panelEntity = fishPanelEntity
            }
            
            appState.immersiveSpaceOpened(with: placementManager, and: pathManager)
            
        } update: { content, attachments in
            guard let placementManager else { return }
            for panel in placementManager.activeInfoPanels {
                if let attachmentEntity = attachments.entity(for: panel.id) {
                    if attachmentEntity.parent == nil,
                       let coral = placementManager.coralEntityMap[panel.id] {
                        // Add to content (world space) so it isn't scaled by the coral
                        content.add(attachmentEntity)
                        // Always face the user
                        attachmentEntity.components.set(BillboardComponent())
                        // Position directly above the coral in world space
                        let coralWorldPos = coral.position(relativeTo: nil)
                        let bounds = coral.visualBounds(relativeTo: nil)
                        let topY = bounds.max.y
                        attachmentEntity.position = SIMD3<Float>(coralWorldPos.x, topY + 0.1, coralWorldPos.z)
//                        print("[CoralInfo] Placed panel '\(panel.modelFileName)' at world pos \(attachmentEntity.position)")
                    }
                }
            }
            // print("[CoralInfo] update: activeInfoPanels count = \(placementManager.activeInfoPanels.count)")
        } attachments: {
            Attachment(id: "fishPanel") {
                InfoPanelView(isShowing: $showFishPanel, data: activePanelData)
                    .opacity(showFishPanel ? 1.0 : 0.0)
                    .allowsHitTesting(showFishPanel)
            }
            
            if let placementManager {
                ForEach(placementManager.activeInfoPanels) { panel in
                    Attachment(id: panel.id) {
                        CoralPanelWrapper(panel: panel) {
                            placementManager.closeCoralInfo(id: panel.id)
                        }
                    }
                }
            }
        }
        .gesture(
            SpatialTapGesture()
                .targetedToAnyEntity()
                .onEnded { value in
                    placementManager?.handleCoralTap(value.entity)
                }
        )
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
        }
        .gesture(
            DragGesture()
                .targetedToAnyEntity()
                .onChanged { value in
                    let root = controlRoot(for: value.entity)
                    
                    // Only proceed if the entity has a fish related
                    guard root.components.has(InfoComponent.self) else { return }

                    if grabbedEntity == nil {
                        grabbedEntity = root
                        root.components.set(GrabbedComponent())
                        
                        if let hand = HandTrackingSystem.latestRightHand {
                            lastHandRotation = simd_quatf(hand.originFromAnchorTransform)
                        }
                        
                        // Build InfoPanelData from InfoComponent + assetNameToInfo lookup
                        if let infoComp = root.components[InfoComponent.self] {
                            let fishInfo = assetNameToInfo[infoComp.assetName]
                            self.activePanelData = InfoPanelData(
                                title: infoComp.displayName,
                                body: fishInfo?.body ?? infoComp.text,
                                type: .fish,
                                imagePaths: fishInfo?.imagePaths ?? []
                            )
                        }
                        
                        // Spawn in the fish panel
                        if let panel = panelEntity, let worldTracking = worldTracking {
                            panel.isEnabled = true
                            showFishPanel = true

                            // Snapshot head transform RIGHT NOW — don't parent to head
                            let deviceAnchor = worldTracking.queryDeviceAnchor(atTimestamp: CACurrentMediaTime())
                            if let matrix = deviceAnchor?.originFromAnchorTransform {
                                // Extract forward direction from the head transform
                                let forward = -SIMD3<Float>(matrix.columns.2.x, matrix.columns.2.y, matrix.columns.2.z)
                                let origin  =  SIMD3<Float>(matrix.columns.3.x, matrix.columns.3.y, matrix.columns.3.z)

                                // Place 1m in front of gaze, slightly down
                                let spawnPos = origin + forward * 1.0 - SIMD3<Float>(0, 0.2, 0)
                                panel.setPosition(spawnPos, relativeTo: nil)
                            }
                        }
                        
                        // (Pause fish animation logic...)
                        if var swim = root.components[SwimmingComponent.self] {
                            swim.animationController?.speed = 0
                            root.components[SwimmingComponent.self] = swim
                        }
                        
                        if var ptp = root.components[PointToPointComponent.self] {
                            ptp.animationController?.speed = 0
                            root.components[PointToPointComponent.self] = ptp
                        }
                    }

                    guard grabbedEntity == root else { return }

                    if let parent = root.parent {

                        // 1. Update rotation first
                        if let hand = HandTrackingSystem.latestRightHand {

                            let currentHandRot = simd_quatf(hand.originFromAnchorTransform)

                            if let lastRot = lastHandRotation {

                                let delta = currentHandRot * lastRot.inverse

                                root.orientation = delta * root.orientation
                            }

                            lastHandRotation = currentHandRot
                        }

                        // 2. Then update position
                        root.position = value.convert(value.location3D, from: .local, to: parent)
                    }
                }
                .onEnded { value in
                    // (Resume fish animation logic...)
                    let root = controlRoot(for: value.entity)
                    if var swim = root.components[SwimmingComponent.self] {
                        swim.animationController?.speed = 1
                        root.components[SwimmingComponent.self] = swim
                    }
                    
                    if var ptp = root.components[PointToPointComponent.self] {
                        ptp.animationController?.speed = 1
                        root.components[PointToPointComponent.self] = ptp
                    }
                    
                    root.components.remove(GrabbedComponent.self)
                    grabbedEntity = nil
                }
        )
        .task {
            // 3. Start the ARKit Session for Plane Detection
            let planeData = PlaneDetectionProvider(alignments: [.horizontal])
            let sceneReconstruction = SceneReconstructionProvider()
            let worldTracking = WorldTrackingProvider()
            let roomTracking = RoomTrackingProvider()
            self.worldTracking = worldTracking
            do {
                try await appState.arkitSession.run([
                    planeData,
                    worldTracking,
                    roomTracking,
                    sceneReconstruction
                ])
              
                Task {
                    for await update in planeData.anchorUpdates {
                        if ![.floor, .table, .seat].contains(update.anchor.surfaceClassification) {
                            continue
                        }
//                        print("Detected a plane")
                        await placementManager?.handlePlaneUpdate(update)
                    }
                }
                
                Task {
                    for await update in worldTracking.anchorUpdates {
                        // This is where you'd update your collision meshes
//                        let deviceAnchor = worldTracking.queryDeviceAnchor(atTimestamp: CACurrentMediaTime())
//                        self.headTransform = Transform(matrix: deviceAnchor?.originFromAnchorTransform ?? .identity)
                        await pathManager?.handleWorldUpdate(update);
                        
                    }
                }
                
                Task {
                    for await update in roomTracking.anchorUpdates {
                        // Update your "confines" logic
                        try await pathManager?.handleRoomUpdate(update)
                    }
                }

                Task {
                    for await update in sceneReconstruction.anchorUpdates {
                        // This is where you'd update your collision meshes
                        await pathManager?.handleSceneMeshUpdate(update)
                    }
                }


            } catch {
                print("ARKit Session failed: \(error)")
            }
        }
        
    }
    
}

// Helper to find the root fish entity
private func controlRoot(for entity: Entity) -> Entity {
    var current: Entity? = entity
    while let e = current {
        if e.components.has(SwimmingComponent.self) || e.components.has(PointToPointComponent.self) || e.components.has(StationaryComponent.self) {
            return e
        }
        current = e.parent
    }
    return entity
}

private struct FishInfoPanel: View {
    @Binding var isShowing: Bool
//    @Binding var data: FishData?
    let data: FishData?

    var body: some View {
        VStack(spacing: 12) {
            HStack {
                Text("What am I??")
                    .font(.title2).bold()
                Spacer()
                Button {
                    isShowing = false
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.title2)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 16)
            .padding(.top, 12)

            Divider().opacity(0.3)

            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
//                    Text("While you’re dragging, the fish’s AI is paused. Drop it anywhere to resume.")
//                    Text("Tips")
//                        .font(.headline)
//                    Text("• Drag to reposition\n• Release to set a new path\n• Avoid colliding with coral")
                    Text(data?.text ?? "No fish data lolll")
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(16)
            }
            .frame(maxHeight: 240)

            HStack {
                Spacer()
                Button("Dismiss") {
                    isShowing = false
                }
                .buttonStyle(.borderedProminent)
            }
            .padding(16)
        }
        .frame(width: 500)
        .background(.ultraThinMaterial)
        .glassBackgroundEffect()
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .padding(.bottom, 24)
    }
}

private struct CoralPanelWrapper: View {
    let panel: CoralInfoData
    let onDissmiss: () -> Void
    @State private var isShowing: Bool = true

    var body: some View {
        InfoPanelView(
            isShowing: $isShowing,
            data: InfoPanelData(
                id: UUID(uuidString: panel.id) ?? UUID(),
                title: panel.displayName,
                body: panel.funFact,
                type: .coral,
                imagePaths: panel.imagePaths
            )
        )
        .onChange(of: isShowing ) {_, newValue in
            if !newValue { onDissmiss() }
        }
    }
}
