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

struct FishInfo {
    let displayName: String
    let body: String
    let imagePaths: [String]
 
    init(_ body: String, displayName: String = "", imagePaths: [String] = []) {
        self.displayName = displayName
        self.body = body
        self.imagePaths = imagePaths
    }
}

let assetNameToInfo: [String: FishInfo] = [
    "Angelfish_Animated": FishInfo(
        """
        There are over 80 angelfish species worldwide

        Unlike schooling fish, angelfish are often territorial and prefer to roam alone or in pairs, defending their feeding grounds from other reef fish.

        Angelfish are found in tropical and subtropical waters around coral reefs, including the Great Barrier Reef, the Indo-Pacific, and the Caribbean. They prefer shallow lagoons, reef walls, and deep coral structures, where they can find food and shelter.

        Angelfish come in various hues, from vibrant oranges and yellows to deep blues and purples.

        They are a visual delight crucial to maintaining the delicate balance of the Great Barrier Reef’s ecosystem. As herbivores, they feed on algae that can otherwise overgrow and harm the coral. This makes them valuable caretakers of the reef, ensuring its health and vitality. They also feed on sponges, plankton, and small invertebrates

        Many angelfish species undergo dramatic colour changes as they mature. Juveniles often have completely different patterns from adults, which helps them blend into different parts of the reef as they grow.

        Most angelfish are territorial and independent, preferring to swim alone or in pairs rather than in large schools. Some species form monogamous pairs, defending their feeding areas together, while others establish hierarchies within small groups.
        """,
        imagePaths: ["angelfish_1", "angelfish_2", "angelfish_3"]
    ),
    "Clownfish_Animated": FishInfo(
        """
        Clownfish survive in a mutually assistive symbiotic relationship with anemone. The anemone protect the clownfish from predators and provide food scraps. In return, the clownfish uses its bright colours to lure fish into the anemone, where they are killed by the anemone’s poison and eaten. The clownfish also fertilises the anemone with its faeces.
        They’re included in the Great Barrier Reef’s "Great Eight", an exclusive group reserved only for manta rays, giant cod, potato cod, Maori wrasse, sharks, turtles, whales and… the mighty clown fish.

        Female clownfish are the dominant sex of the species and are actually larger than males.

        Clownfish are a protandrous hermaphrodite – if the female clownfish dies, the male will change its sex to female and stay female for the rest of its life.

        Clownfish are aggressively territorial of their anemone, and have a symbiotic relationship with it. They will protect their home from prying fish that like to eat anemone tentacles. The anemone venom protects the clownfish from their predators, and the clownfish are protected from anemone stings by their mucus.

        Like penguins, male clownfish look after the fertilised eggs. They’ll spend their time gently fanning the eggs to move them around, ensuring that each one gets enough oxygen.
        """,
        imagePaths: ["clownfish_1", "clownfish_2", "clownfish_3"]
    ),
    "Moon_Jellyfish_Animated": FishInfo(
        """
        The moon jelly is very plentiful. However, plastic bags that end up in the ocean often look like jellies to animals that depend on these drifting creatures for food. Thousands of turtles and birds die each year after swallowing indigestible wads of plastic mistaken for jellies. You can help by eliminating single-use plastics in your daily routine.
        
        Moon jellyfish have two main stages to their lifecycle: polyp and medusa. The latter is the adult, bell-shaped, floating jellyfish we are familiar with. The former is a small stalk that attaches to a rock and divides into buds that break free to become adults.
        """,
        imagePaths: ["moon_jellyfish_1", "moon_jellyfish_2", "moon_jellyfish_3"]
    ),
    "Spotted_Jellyfish_Animated": FishInfo(
        """
        The spotted jelly (Mastigias papua), lagoon jelly, golden medusa, or Papuan jellyfish, is a species of jellyfish from the Indo-Pacific oceans. Like corals, sea anemones, and other sea jellies, it belongs to the phylum Cnidaria, which possess stinging cells called cnidocytes. Mastigias papua is one of the numerous marine animals living in symbiosis with zooxanthellae, photosynthetic algae within the animal's tissues.
        
        The spotted jelly has distinctive spots atop its bell, and vary in colouration, from greenish blue to olive green, which can be attributed to the zooxanthellae which reside within their tissues. There are eight rhopalia on the bell's margin, which act as the sensory organs of the jellyfish.
        
        The insular populations inhabiting marine lakes, such as the one within Kakaban island, have undergone changes to their morphology compared to those inhabiting the ocean. Among these, the length of their tentacles have decreased: despite being over 3 times larger in diameter, jellyfish within the lake had comparable tentacle lengths to those in the surrounding ocean. Their nematocytes have also atrophied, and the environmental conditions are thought to denature the protein-based venom Mastigias produce. As a result, the jellyfish inhabiting marine lakes do not sting humans, and are harmless to the touch.
        """,
        imagePaths: ["spotted_jellyfish_1", "spotted_jellyfish_2", "spotted_jellyfish_3"]
    ),
    "Manta_Ray_Animated": FishInfo(
        """
        Manta rays have wide heads and large, triangular fins on their sides, called pectoral fins. They also have two horn-shaped fins near their mouths, called cephalic fins. Their bodies are flat, and their eyes are on the sides of their heads. They have gill slits on their underside, which they use to breathe.

        Their tails are shorter than their bodies and do not have bones. They also have a small fin on their back, near the tail. The biggest manta rays can weigh up to 1350 kilograms (2,976 pounds). Their width is usually about twice their body length. Giant mantas can be over 7 meters (23 feet) wide, while reef mantas are about 5.5 meters (18 feet) wide.

        From above, mantas are usually black or dark with lighter marks on their "shoulders." Their undersides are often white or pale. They have unique dark spots that help identify each individual ray. Some manta rays are completely black. Their skin is covered in a slimy layer called mucus, which protects them from germs.
        
        The two types of manta rays have slightly different looks. Giant mantas have sharper shoulder markings and larger dark spots on their bellies. Their mouths are dark. Reef mantas have rounder shoulder marks and their spots are closer to their tails. Their mouths are white.
        """,
        imagePaths: ["manta_ray_1", "manta_ray_2", "manta_ray_3"]
    ),
    "Loggerhead_Turtle_Animated": FishInfo(
        """
        The loggerhead sea turtle (Caretta caretta), loggerhead turtle or loggerhead, is a species of sea turtle distributed throughout the world. It is a marine reptile, belonging to the family Cheloniidae. The average loggerhead measures around 90 cm (35 in) in carapace length when fully grown. The adult loggerhead sea turtle weighs approximately 135 kg (298 lb), with the largest specimens weighing about 200 kg (440 lb). The skin ranges from yellow to brown in color, and the shell is typically reddish brown. No external differences in sex are seen until the turtle becomes an adult, the most obvious difference being the adult males have thicker tails and shorter plastrons (lower shells) than the females.

        The loggerhead sea turtle is found in the Atlantic, Pacific, and Indian Oceans, as well as the Mediterranean Sea. It spends most of its life in saltwater and estuarine habitats, with females briefly coming ashore to lay eggs. The loggerhead sea turtle has a low reproductive rate; females lay an average of four egg clutches and then become quiescent, producing no eggs for two to three years.
        """,
        imagePaths: ["loggerhead_turtle_1", "loggerhead_turtle_2", "loggerhead_turtle_3"]
    ),
    "Leafy_Seadragon_fixed": FishInfo(
        """
        Popularly known as "leafies", the leafy seadragon is the marine emblem of the state of South Australia and a focus for local marine conservation. Leafy seadragons usually live a solitary lifestyle. When the time comes, males court the females, they then pair up to breed. From the moment they hatch, leafy seadragons are completely independent. By the age of two years, they are typically full grown and ready to breed.

        The leafy seadragon uses the fins along the side of its head to allow it to steer and turn. However, its outer skin is fairly rigid, limiting mobility. Individual leafy seadragons have been observed remaining in one location for extended periods of time (up to 68 hours), but will sometimes move for lengthy periods.
        """,
        imagePaths: ["leafy_seadragon_1", "leafy_seadragon_2", "leafy_seadragon_3"]
    ),
    "Tiger_Shark_Animated": FishInfo(
        """
        The tiger shark (Galeocerdo cuvier) is a species of ground shark, and the only extant member of the genus Galeocerdo and family Galeocerdonidae. It is a large predator, with females capable of attaining a length of over 5 m (16 ft 5 in). Populations are found in many tropical and temperate waters, especially around central Pacific islands. Its name derives from the dark stripes down its body, which resemble a tiger's pattern and fade as the shark matures.

        The tiger shark is a solitary, mostly nocturnal hunter. It is notable for having the widest food spectrum of all sharks, with a range of prey that includes crustaceans, fish, seals, birds, squid, sea turtles, sea snakes, dolphins, and others, even smaller sharks. It also has a reputation as a "garbage eater", consuming a variety of inedible, man-made objects that linger in its stomach. Tiger sharks have only one recorded natural predator, the orca. It is considered a near-threatened species because of finning and fishing by humans.

        The tiger shark is second only to the great white in recorded fatal attacks on humans, but these events are still exceedingly rare.
        """,
        imagePaths: ["tiger_shark_1", "tiger_shark_2", "tiger_shark_3"]
    ),
    "Fiddler_Crab_Animated": FishInfo(
        """
        A fiddler crab, also called a calling crab, is a land crab that lives in mud or sand flats near the beach. The reason this crab is called a fiddler crab is because it holds its large cheliped in front of its body and moves it back and forth as if it is playing a fiddle. The male fiddler crab has one huge cheliped and another smaller cheliped. Sometimes it's the right cheliped that's the big one and sometimes it's the left. Like all crabs, fiddler crabs shed their shells as they grow. If they have lost legs or claws during their present growth cycle, a new one will be present when they molt. If the large fiddle claw is lost, males will develop one on the opposite side after their next molt. Newly molted crabs are very vulnerable because of their soft shells. They are reclusive and hide until the new shell hardens.

        Found in mangroves, in salt marshes, and on sandy or muddy beaches of West Africa, the Western Atlantic, the Eastern Pacific, Indo-Pacific and Algarve region of Portugal, fiddler crabs are easily recognized by their distinctively asymmetric claws. The males' major claw is much larger than the minor claw, while the females' claws are both the same size.

        """,
        imagePaths: ["fiddler_crab_1", "fiddler_crab_2", "fiddler_crab_3"]
    ),
    // CORAL ENTRIES
    "Low_Poly_Coral": FishInfo(
        """
        Red corals have the shape of small leafless bushes and grow up to a meter in height. Their valuable skeleton is composed of intermeshed spicules of hard calcium carbonate, colored in shades of red by carotenoid pigments. In living specimens, the skeletal branches are overlaid with soft bright red integument, from which numerous retractable white polyps protrude. The polyps exhibit octameric radial symmetry.

        For centuries red coral was a species highly appreciated and little known. Everybody thought it was a mineral or a plant. The oldest finding is the skeleton of a man with small coral pearls found in 1908 in Wiesbaden (Germany). He is calculated as being some 25,000 years old, and coral decorations were also found in the tombs of the pharoahs. The Romans, for instance, used it as a talisman to combat different illnesses. The Christian religion also used red as a symbol of the blood of Christ’s sacrifice; and in the middle ages it was customary to carry pieces of coral in a bag to frighten off bad spirits and witches. Until the early 19th century, red coral was believed to be a petrified plant that was always flowering.
        """,
        imagePaths: ["red_coral_1", "red_coral_2", "red_coral_3"]
    ),
    "Low_Poly_Coral_2": FishInfo(
        """
        Tube coral is characterized by long, parallel upright polyps, or stalks, supported by a skeleton of rigid tubes of calcium carbonate. The tentacles of the polyps are sometimes green, and the skeleton is bright red or crimson. After the soft parts die, the skeleton remains as a brightly coloured mass of tubes that resemble organ pipes (hence the common name).
        """,
        imagePaths: ["tube_coral_1", "tube_coral_2", "tube_coral_3"]
    ),
    "Brain_Coral": FishInfo(
        """
        The cerebral-looking organisms known as brain corals do not have brains, but they can grow six feet tall and live for up to 900 years! Found in the Caribbean, Atlantic, and Pacific Oceans, brain corals display what is known as Meandroid tissue integration. This means that the polyps, which are the basic living unit of corals, are highly associated to one another. Their tissues are more closely connected than those of other corals and are not separated by skeletal structures. Many researchers think that the more integrated a coral's polyp tissue is, the more advanced the coral species.
        
        Tissue integration is advantageous because the coral polyps are able to transfer molecules such as nutrients, hormones, and oxygen—making it easier for the brain coral colony to communicate. In some cases, however, this can lead to vulnerability, because if even one polyp gets sick, the pathogen can quickly spread to the rest of the colony. Some species of brain corals suffer mass mortalities due to diseases such as black band disease, white plague, and thermal bleaching.
        """,
        imagePaths: ["brain_coral_1", "brain_coral_2", "brain_coral_3"]
    ),
    "Blue_Coral": FishInfo(
        """
        Iron salts give this Blue Coral its unique color! While other corals generally have a white skeleton, this coral also has a blue skeleton. They haven’t changed in their form for over 60-70 million years. They were the same looking animals way back in the Age of the Dinosaurs as they are today. They've also shown a particular resistance to thermal changes in its environment. It has actually grown more in warmer temperatures. 
        
        Despite being common in some areas and having a large range, the blue coral has been given the conservation status of a vulnerable species by the IUCN. Its population is unknown but it is believed to be decreasing in line with the global destruction of coral reefs; it is threatened by aquarium harvesting, bleaching, habitat destruction, the acidification of oceans, and climate change.
        """,
        imagePaths: ["blue_coral_1", "blue_coral_2", "blue_coral_3"]
    ),
    "Yellow_Coral": FishInfo(
        """
        Using their polyps, yellow corals filter organic compounds and small marine organisms from the water in their environment. They also have a special algae—called zooxanthellae– in their tissues that photosynthesize the sun's rays into energy/food. Unlike many corals that feed at night, this coral species extend their polyps during the day to absorb nutrients and light.
        
        Yellow coral is a hermaphrodite; individual colonies contain both male and female gonads. Liberation of gametes into the sea is linked to the phase of the moon and other factors. After fertilisation, the planula larvae form part of the plankton and eventually settle on the seabed and undergo metamorphosis into polyps. In some instances, M. auretenra has been observed to retain the gametes on its mesenteries and pseudo-brood the larvae briefly before liberating them into the sea.
        """,
        imagePaths: ["yellow_coral_1", "yellow_coral_2", "yellow_coral_3"]
    ),
    "Sea_Anemone": FishInfo(
        """
        Sea anemones are amazing animals that live in the ocean. They are related to corals and jellyfish. Anemones look a bit like colorful flowers, but they are actually predators! They wait for small fish or crabs to come close.

        These animals are called polyps. This is a basic body shape for their group, the Cnidaria. Sea anemones usually stay in one spot. They can move very slowly along the ocean floor. Some types can even swim a little by wiggling their bodies.
        """,
        imagePaths: ["sea_anemone_1", "sea_anemone_2", "sea_anemone_3"]
    ),
]

let modelDescriptors = [
    ModelDescriptor(
        fileName: "Low_Poly_Coral",
        displayName: "Red Coral",
        minScale: 0.1,
        maxScale: 0.7,
        density: 3
    ),
    ModelDescriptor(
        fileName: "Low_Poly_Coral_2",
        displayName: "Tube Coral",
        minScale: 0.05,
        maxScale: 0.2,
        density: 2
    ),
    ModelDescriptor(
        fileName: "Brain_Coral",
        displayName: "Brain Coral",
        minScale: 0.2,
        maxScale: 0.5,
        density: 2
    ),
    ModelDescriptor(
        fileName: "Blue_Coral",
        displayName: "Blue Coral",
        minScale: 0.2,
        maxScale: 1,
        density: 1
    ),
    ModelDescriptor(
        fileName: "Yellow_Coral",
        displayName: "Yellow Coral",
        minScale: 0.1,
        maxScale: 0.5,
        density: 0.5
    ),
    ModelDescriptor(
        fileName: "Fiddler_Crab_Animated",
        displayName: "Fiddler Crab",
        minScale: 0.2,
        maxScale: 0.3,
        density: 0.5
    ),
    ModelDescriptor(
        fileName: "Sea_Anemone",
        displayName: "Sea Anemone",
        minScale: 0.2,
        maxScale: 0.4,
        density: 0.5)
]

let motionDescriptors: [String: MotionDescriptor] = [
    "Angelfish": MotionDescriptor(
        assetName: "Angelfish_Animated",
        displayName: "Angelfish",
        count: 10,
        scale: 0.015,
        motion: MotionStyle.moving,
        minStepSpeed: 0.1,
        maxStepSpeed: 0.2,
        animSpeedScale: 5.0
    ),
    "Spotted_Jellyfish": MotionDescriptor(
        assetName: "Spotted_Jellyfish_Animated",
        displayName: "Spotted Jellyfish",
        count: 2,
        scale: 0.001,
        motion: MotionStyle.stationary,
        minStepSpeed: 0.9,
        maxStepSpeed: 1.0,
        animSpeedScale: 1.0
    ),
    "Moon_Jellyfish": MotionDescriptor(
        assetName: "Moon_Jellyfish_Animated",
        displayName: "Moon Jellyfish",
        count: 5,
        scale: 0.001,
        motion: MotionStyle.stationary,
        minStepSpeed: 0.5,
        maxStepSpeed: 3,
        animSpeedScale: 5.0
    ),
    "Clownfish": MotionDescriptor(
        assetName: "Clownfish_Animated",
        displayName: "Clownfish",
        count: 5,
        scale: 0.0003,
        motion: MotionStyle.ptp,
        maxStepSpeed: 0.3
    ),
    "Manta_Ray": MotionDescriptor(
        assetName: "Manta_Ray_Animated",
        displayName: "Manta Ray",
        count: 1,
        scale: 0.01,
        motion: MotionStyle.ptp,
        maxStepSpeed: 0.2,
        animSpeedScale: 1.0
    ),
    "Turtle": MotionDescriptor(
        assetName: "Loggerhead_Turtle_Animated",
        displayName: "Loggerhead Sea Turtle",
        count: 1,
        scale: 0.01,
        motion: MotionStyle.ptp,
        maxStepSpeed: 0.1,
        animSpeedScale: 0.2
    ),
    "Leafy seadragon": MotionDescriptor(
        assetName: "Leafy_Seadragon_fixed",
        displayName: "Leafy seadragon",
        count: 3,
        scale: 0.2,
        motion: MotionStyle.ptp,
        minStepSpeed: 0.01,
        maxStepSpeed: 0.05,
        animSpeedScale: 1.0
    ),
    "Tiger shark": MotionDescriptor(
        assetName: "Tiger_Shark_Animated",
        displayName: "Tiger Shark",
        count: 1,
        scale: 0.01,
        motion: MotionStyle.ptp,
        minStepSpeed: 0.05,
        maxStepSpeed: 0.1,
        animSpeedScale: 0.5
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
        // Register Components
        SwimmingComponent.registerComponent()
        StationaryComponent.registerComponent()
        PointToPointComponent.registerComponent()
        GlidingComponent.registerComponent()
        
        // Register systems
        SwimSystem.registerSystem()
        PtpSystem.registerSystem()
        StationarySystem.registerSystem()
        GlidingSystem.registerSystem()
        HandTrackingSystem.registerSystem()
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

        // Keep the ImmersiveSpace simple.
        // Logic for dismissing it is already inside HomeView's onChange.
        ImmersiveSpace(id: UIIdentifier.immersiveSpace) {
            ImmersiveView(appState: appState)
        }
    }
}
