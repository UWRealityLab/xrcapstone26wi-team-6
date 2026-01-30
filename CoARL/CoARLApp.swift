/*
See the LICENSE.txt file for this sample’s licensing information.

Abstract:
The app’s entry point.
*/

import SwiftUI

private enum UIIdentifier {
    static let immersiveSpace = "Coral Reef"
}

let modelDescriptors = [
    ModelDescriptor(
        fileName: "Fish_Animated",
        displayName: "Animated Fish",
        percentage: 0.5,
        minScale: 0.25,
        maxScale: 0.5,
        density: 5
    ),
    ModelDescriptor(
        fileName: "Shiny_Fish",
        displayName: "Shiny Fish",
        percentage: 0.5,
        minScale: 0.25,
        maxScale: 0.5,
        density: 5
    ),
]

@main
@MainActor
struct CoARLApp: App {
    @State private var appState = AppState()
    @State private var modelLoader = ModelLoader(descriptors: modelDescriptors)
    
    @Environment(\.dismissImmersiveSpace) private var dismissImmersiveSpace
    @Environment(\.scenePhase) private var scenePhase

    var body: some SwiftUI.Scene {
        WindowGroup {
            HomeView(
                appState: appState,
                modelLoader: modelLoader,
                immersiveSpaceIdentifier: UIIdentifier.immersiveSpace
            )
            // Keep the loading task here - it's specific to the main window
            .task {
                if !modelLoader.didStartLoading {
                    await modelLoader.loadObjects()
                    appState.models = modelLoader.models
                }
            }
        }
        .windowResizability(.contentSize)
        .windowStyle(.plain)

        // Keep the ImmersiveSpace simple.
        // Logic for dismissing it is already inside HomeView's onChange.
        ImmersiveSpace(id: UIIdentifier.immersiveSpace) {
            ImmersiveView(appState: appState)
        }
    }
}


//@main
//@MainActor
//struct CoARLApp: App {
//
//    @State private var appState = AppState()
//    @State private var modelLoader = ModelLoader(descriptors: modelDescriptors)
//
//    @Environment(\.dismissImmersiveSpace) private var dismissImmersiveSpace
//    @Environment(\.scenePhase) private var scenePhase
//
//    var body: some SwiftUI.Scene {
//        WindowGroup {
//            HomeView(
//                appState: appState,
//                modelLoader: modelLoader,
//                immersiveSpaceIdentifier: UIIdentifier.immersiveSpace
//            )
//            .task {
//                if (!modelLoader.didStartLoading) {
//                    await modelLoader.loadObjects()
//                }
//
//                appState.models = modelLoader.models
//
//                await appState.requestWorldSensingAuthorization()
//            }
//        }
//        .windowResizability(.contentSize)
//        .windowStyle(.plain)
//
//        ImmersiveSpace(id: UIIdentifier.immersiveSpace) {
//            ImmersiveView(appState: appState)
//        }
//
////        .onChange(of: scenePhase, initial: true) {
////            if scenePhase != .active {
////                if appState.immersiveSpaceOpened {
////                    Task {
////                        await dismissImmersiveSpace()
////                        appState.didLeaveImmersiveSpace()
////                    }
////                }
////            }
////        }
//    }
//}
