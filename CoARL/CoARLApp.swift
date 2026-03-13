/*
See the LICENSE.txt file for this sample’s licensing information.

Abstract:
The app’s entry point.
*/

import SwiftUI
import RealityKit

private enum UIIdentifier {
    static let immersiveSpace = "Coral Reef"
}

let modelDescriptors = [
    ModelDescriptor(
        fileName: "Low_Poly_Coral",
        displayName: "Red Coral",
        minScale: 0.1,
        maxScale: 0.7,
        density: 4
    ),
    ModelDescriptor(
        fileName: "Low_Poly_Coral_2",
        displayName: "Tubular Coral",
        minScale: 0.05,
        maxScale: 0.2,
        density: 3
    ),
    ModelDescriptor(
        fileName: "Brain_Coral",
        displayName: "Squished Coral",
        minScale: 0.2,
        maxScale: 0.5,
        density: 3
    ),
    ModelDescriptor(
        fileName: "Blue_Coral",
        displayName: "Blue Coral",
        minScale: 0.2,
        maxScale: 1,
        density: 1
    ),
]

let assetNameToInfo: [String : String] = [
    "Angelfish_Animated": """
    There are over 80 angelfish species worldwide

    Unlike schooling fish, angelfish are often territorial and prefer to roam alone or in pairs, defending their feeding grounds from other reef fish.

    Angelfish are found in tropical and subtropical waters around coral reefs, including the Great Barrier Reef, the Indo-Pacific, and the Caribbean. They prefer shallow lagoons, reef walls, and deep coral structures, where they can find food and shelter.

    Angelfish come in various hues, from vibrant oranges and yellows to deep blues and purples. 

    They are a visual delight crucial to maintaining the delicate balance of the Great Barrier Reef’s ecosystem. As herbivores, they feed on algae that can otherwise overgrow and harm the coral. This makes them valuable caretakers of the reef, ensuring its health and vitality. They also feed on sponges, plankton, and small invertebrates

    Many angelfish species undergo dramatic colour changes as they mature. Juveniles often have completely different patterns from adults, which helps them blend into different parts of the reef as they grow.

    Most angelfish are territorial and independent, preferring to swim alone or in pairs rather than in large schools. Some species form monogamous pairs, defending their feeding areas together, while others establish hierarchies within small groups.
    """,
    "Clownfish_Animated": """
    Clownfish survive in a mutually assistive symbiotic relationship with anemone. The anemone protect the clownfish from predators and provide food scraps. In return, the clownfish uses its bright colours to lure fish into the anemone, where they are killed by the anemone’s poison and eaten. The clownfish also fertilises the anemone with its faeces.
    They’re included in the Great Barrier Reef’s “Great Eight”, an exclusive group reserved only for manta rays, giant cod, potato cod, Maori wrasse, sharks, turtles, whales and… the mighty clown fish.


    Female clownfish are the dominant sex of the species and are actually larger than males.

    Clownfish are a protandrous hermaphrodite – if the female clownfish dies, the male will change its sex to female and stay female for the rest of its life.

    Clownfish are aggressively territorial of their anemone, and have a symbiotic relationship with it. They will protect their home from prying fish that like to eat anemone tentacles. The anemone venom protects the clownfish from their predators, and the clownfish are protected from anemone stings by their mucus.

    Like penguins, male clownfish look after the fertilised eggs. They’ll spend their time gently fanning the eggs to move them around, ensuring that each one gets enough oxygen.

    """,
    "Moon_Jellyfish_Animated": "The moon jellyfish is almost entirely translucent, usually about 25–40 cm (10–16 in) in diameter. There are actually 28 subspecies, and they are hard to distinguish without genetic testing. Their sting has only a mild effect.",
    "Spotted_Jellyfish_Animated": "Instead of a single mouth, the spotted jellyfish has many small openings on its oral arms that capture small animal plankton",
    "Manta_Ray_Animated" : "Mantas are found in warm temperate, subtropical and tropical waters. Manta rays are members of the order Myliobatiformes which consists of stingrays and their relatives. The mouths of most rays lie on the underside of the head, while in mantas, they are right at the front."
]

let motionDescriptors: [MotionDescriptor] = [
    MotionDescriptor(
        assetName: "Angelfish_Animated",
        displayName: "Angelfish",
        info: assetNameToInfo["Angelfish_Animated"]!,
        count: 10,
        scale: 0.015,
        motion: MotionStyle.moving,
        minStepSpeed: 0.1,
        maxStepSpeed: 0.2,
        animSpeedScale: 5.0
    ),
    MotionDescriptor(
        assetName: "Spotted_Jellyfish_Animated",
        displayName: "Spotted Jellyfish",
        info: assetNameToInfo["Spotted_Jellyfish_Animated"]!,
        count: 2,
        scale: 0.001,
        motion: MotionStyle.moving,
        minStepSpeed: 0.00001,
        maxStepSpeed: 0.00002,
        animSpeedScale: 1.0
    ),
    MotionDescriptor(
        assetName: "Moon_Jellyfish_Animated",
        displayName: "Moon Jellyfish",
        info: assetNameToInfo["Moon_Jellyfish_Animated"]!,
        count: 5,
        scale: 0.001,
        motion: MotionStyle.stationary,
        minStepSpeed: 0.5,
        maxStepSpeed: 3,
        animSpeedScale: 5.0
    ),
    MotionDescriptor(
        assetName: "Clownfish_Animated",
        displayName: "Clownfish",
        info: assetNameToInfo["Clownfish_Animated"]!,
        count: 10,
        scale: 0.0003,
        motion: MotionStyle.ptp
    ),
    MotionDescriptor(
        assetName: "Manta_Ray_Animated",
        displayName: "Manta Ray",
        info: assetNameToInfo["Manta_Ray_Animated"]!,
        count: 1,
        scale: 0.01,
        motion: MotionStyle.ptp,
        animSpeedScale: 1.0
    )
]

@main
@MainActor
struct CoARLApp: App {
    @State private var appState = AppState()
    @State private var modelLoader = ModelLoader(descriptors: modelDescriptors)
    
    @Environment(\.dismissImmersiveSpace) private var dismissImmersiveSpace
    @Environment(\.scenePhase) private var scenePhase
    
    init() {
        /// Register the system so RealityKit knows about it.
        
        SwimSystem.registerSystem()
        PtpSystem.registerSystem()
        StationarySystem.registerSystem()
        GlidingSystem.registerSystem()
        
        HandTrackingSystem.registerSystem()
        
        SwimmingComponent.registerComponent()
        StationaryComponent.registerComponent()
        PointToPointComponent.registerComponent()
        GlidingComponent.registerComponent()
        
    }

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
        
        // NEW: fish info window
        WindowGroup(id: "fishInfo") {
            FishInfoPanelWindow(appState: appState)
        }
        .defaultSize(width: 800, height: 600)
        .windowResizability(.contentSize)

        // Keep the ImmersiveSpace simple.
        // Logic for dismissing it is already inside HomeView's onChange.
        ImmersiveSpace(id: UIIdentifier.immersiveSpace) {
            ImmersiveView(appState: appState)
        }
    }
}
