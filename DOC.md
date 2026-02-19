# CoARL - Project Documentation

CoARL (Coral AR Live) is a visionOS mixed-reality app built with SwiftUI, RealityKit, and ARKit. It creates an immersive underwater coral reef experience: corals are automatically placed on detected real-world surfaces, and animated fish swim around the user's room using a custom pathfinding system.

---

## Project Structure

```
CoARL/
├── CoARLApp.swift              # App entry point & model descriptors
├── Info.plist                  # visionOS permissions & scene config
├── App/
│   ├── AppState.swift          # Global observable state & ARKit session
│   ├── PlacementManager.swift  # Coral placement on detected planes
│   ├── PathManager.swift       # Fish pathfinding & movement
│   ├── MovingPathObject.swift  # Entity wrapper for moving fish
│   └── StaticPlacedObject.swift# Entity wrapper for placed corals
├── Views/
│   ├── HomeView.swift          # Main 2D window UI
│   ├── ImmersiveView.swift     # Mixed-reality immersive scene
│   └── AnimationView.swift     # Standalone animation preview
├── Utilities/
│   ├── ModelLoader.swift       # Async USDZ model loading
│   └── GeometryUtilities.swift # Math extensions for ARKit geometry
└── Assets.xcassets/            # Colors, app icon, images

Packages/RealityKitContent/     # Local Swift package for 3D assets
├── Package.swift
├── Sources/RealityKitContent/
│   ├── RealityKitContent.swift # Exposes Bundle.module
│   └── RealityKitContent.rkassets/
│       ├── Clownfish_Animated.usdz
│       ├── Fish_Animated.usdz
│       ├── Shiny_Fish.usdz
│       ├── Low_Poly_Coral.usdz
│       ├── Low_Poly_Coral_2.usdz
│       ├── Low_Poly_Coral_3.usdz
│       ├── Blue_Coral.usdz
│       ├── Octopus_Coral.usdz
│       ├── Pavona_Coral.usdz
│       ├── Soft_Coral_Set.usdz
│       ├── Scene.usda
│       └── Immersive.usda
```

---

## App Lifecycle

1. **Launch** - `CoARLApp` creates the `WindowGroup` (2D UI) and registers an `ImmersiveSpace`.
2. **Model Loading** - `ModelLoader` asynchronously loads all coral USDZ models in parallel on first launch.
3. **Home Screen** - `HomeView` shows a welcome message, a 3D fish preview, and an "Enter Immersive Space" button (enabled after ARKit world-sensing authorization is granted).
4. **Immersive Mode** - Opening the immersive space creates a `PlacementManager` and `PathManager`, starts ARKit providers (plane detection, world tracking, room tracking, scene reconstruction), and begins the update loop.
5. **Runtime** - Corals grow on detected surfaces; fish spawn inside the detected room and swim between random waypoints.
6. **Exit** - The user can exit the immersive space via buttons in `HomeView` or `ImmersiveView`. `AppState.didLeaveImmersiveSpace()` stops the ARKit session and cleans up references.

---

## File-by-File Breakdown

### `CoARLApp.swift`
The `@main` entry point. Defines `modelDescriptors` — an array of `ModelDescriptor` structs that specify which coral USDZ files to load, their display names, scale ranges, and density (objects per square meter). Creates the `AppState` and `ModelLoader`, wires up the `WindowGroup` (showing `HomeView`) and the `ImmersiveSpace` (showing `ImmersiveView`). Triggers model loading on first appearance.

### `App/AppState.swift`
A `@Observable` singleton that holds:
- **`models`** - Dictionary of loaded `StaticPlacedObject` entities keyed by file name.
- **`placementManager` / `pathManager`** - Weak references to the active managers (non-nil when the immersive space is open).
- **`arkitSession`** - The shared `ARKitSession` instance.
- **Authorization logic** - Methods to request and query world-sensing permission, with simulator bypass for development.
- **Session monitoring** - `monitorSessionEvents()` listens for provider state changes and authorization updates.

### `App/PlacementManager.swift`
Handles automatic coral placement on real-world surfaces. Key types and logic:
- **`ModelDescriptor`** - Struct defining a coral model's file name, display name, scale range, and density.
- **`TrackedPlane`** - Tracks each detected `PlaneAnchor` with stability state (whether its size has settled).
- **`handlePlaneUpdate()`** - Processes plane add/update/remove events. Waits for a plane to become "stable" (extent not changing significantly for 0.5s), then spawns corals.
- **`placeObjectsSequentially()`** - For each stable plane, calculates how many corals to place based on plane area and density, then places them with random positions, scales, and rotations.
- **`animateCoralGrowthWithRotation()`** - Animates each coral growing from zero scale with a spin effect using `entity.move()`.
- **`run(function:withFrequency:)`** - Utility to run a function at a given Hz for periodic tasks.

> Note: `handlePlaneUpdate()` currently returns immediately at the top (`return`), meaning coral placement is disabled in this build.

### `App/PathManager.swift`
Controls fish spawning and movement. Key types and logic:
- **`PathDescriptor`** - Struct defining a movement target point, max speed, acceleration, minimum turn speed, and stop distance.
- **`handleRoomUpdate()`** - When a `RoomAnchor` is detected, spawns a clownfish entity at a random position inside the room. Sets up its `PathDescriptor` and plays the swim animation.
- **`pathUpdate(deltaTime:)`** - Called every frame via `SceneEvents.Update`. For each fish:
  - Checks if the fish has reached its target (within `stopDistance`). If so, picks a new random target inside the room and resets speed.
  - Calculates the angle between the fish's forward vector and the direction to the target.
  - Uses `simd_slerp` to smoothly rotate toward the target.
  - Applies ease-in acceleration and moves forward along the fish's facing direction.
- **Room containment** - Uses `RoomAnchor.contains()` to ensure fish targets stay within the detected room boundaries.
- **Debug markers** - Drops a small blue box at each new waypoint target (for debugging).

### `App/MovingPathObject.swift`
An `Entity` subclass wrapping a moving (fish) model. Holds:
- **`pathDescriptor`** - The current movement parameters and target.
- **`renderContent`** - A cloned copy of the source entity.
- **`speed` / `turnSpeed`** - Current velocity and rotation speed.
- Sets up a `CollisionComponent` with a bounding box for potential collision queries.

### `App/StaticPlacedObject.swift`
An `Entity` subclass wrapping a stationary (coral) model. Similar to `MovingPathObject` but adds:
- **`PhysicsBodyComponent`** - Static physics body (immovable).
- **`CollisionComponent`** - For placement and interaction queries.
- Stores the `ModelDescriptor` for reference.

### `Views/HomeView.swift`
The main 2D SwiftUI window. Displays:
- A title ("Welcome to CoARL!").
- A 3D fish model preview using `Model3D`.
- A button to enter/exit the immersive space, disabled until ARKit authorization is granted.
- On appear, requests world-sensing authorization.

### `Views/ImmersiveView.swift`
The mixed-reality immersive scene. On creation:
1. Instantiates `PlacementManager` and `PathManager`.
2. Subscribes to `SceneEvents.Update` to call `pathManager.pathUpdate(deltaTime:)` every frame.
3. Adds both managers' `rootEntity` trees to the RealityKit content.
4. Notifies `AppState` that the immersive space is open.
5. Starts ARKit with four providers: `PlaneDetectionProvider`, `WorldTrackingProvider`, `RoomTrackingProvider`, and `SceneReconstructionProvider`.
6. Feeds each provider's anchor updates to the appropriate manager in separate `Task` blocks.
7. Includes an overlay exit button and cleanup on disappear.

### `Views/AnimationView.swift`
A standalone preview/test view that loads a clownfish model with an `OrbitAnimation` (circular path around the Y-axis) combined with the model's built-in swim animation. Used for development and Xcode previews.

### `Utilities/ModelLoader.swift`
An `@Observable` class that asynchronously loads USDZ models from the `RealityKitContent` bundle. Loads all models concurrently using a `TaskGroup`, tracks progress as a 0-1 float, and stores the results as `StaticPlacedObject` instances in a dictionary.

### `Utilities/GeometryUtilities.swift`
Math and geometry extensions used throughout the app:
- **`GeometrySource`** - Extensions to read ARKit mesh vertex data as typed arrays and SIMD3 vectors.
- **`GeometryElement`** - Extensions to read mesh face indices as Int32/UInt16/UInt32 arrays.
- **`simd_float4x4`** - Convenience properties for translation, rotation, axis extraction, and gravity alignment.
- **`SIMD4.xyz`** - Extracts the first three components as a `SIMD3`.
- **`SIMD2<Float>`** - Barycentric coordinate calculation and point-in-triangle test.
- **`PlaneAnchor`** - Defines collision groups for horizontal/vertical planes.
- **`MeshResource.Contents`** - Initializer from `PlaneAnchor.Geometry` for creating renderable meshes from detected planes.

### `Info.plist`
Configures:
- **`NSWorldSensingUsageDescription`** - Permission prompt text for ARKit world sensing.
- **Scene manifest** - Sets the app to use mixed immersion style (`UIImmersionStyleMixed`).

### `Packages/RealityKitContent/`
A local Swift package that bundles all 3D assets (`.usdz` files) and Reality Composer Pro scenes (`.usda` files). Exposes `realityKitContentBundle` so the main app can load models by name via `Entity(named:in:)`.
