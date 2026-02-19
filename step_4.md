# Step 4: Update Fish Spawning with Waypoints

## Goal

Change the fish spawning code to generate 4 initial waypoints and wrap the fish entity in a `MovingPathObject`. This sets up the data the spline needs — the fish won't move yet (that's Step 5), but all the state will be ready.

## What to change

In `PathManager.swift`, replace the fish spawning block inside `case .added:` with the following:

```swift
case .added:
    roomAnchors[anchor.id] = anchor

    if let entity = try? await Entity(named: "Clownfish_Animated", in: realityKitContentBundle) {
        // Generate a valid starting position inside the room
        guard let startPos = randomPointInRoom() else { return }

        // Build 4 initial waypoints: start + 3 future targets
        var waypoints = [startPos]
        for _ in 0..<3 {
            if let pt = randomPointInRoom() {
                waypoints.append(pt)
            }
        }
        guard waypoints.count == 4 else { return }

        let descriptor = PathDescriptor(maxSpeed: 1.0)
        let fish = MovingPathObject(
            pathDescriptor: descriptor,
            renderContentToClone: entity,
            initialWaypoints: waypoints
        )
        pathObjects.append(fish)

        fish.renderContent.position = startPos
        fish.renderContent.scale = [0.1, 0.1, 0.1]

        if !fish.renderContent.availableAnimations.isEmpty {
            let swim_anim = fish.renderContent.playAnimation(fish.renderContent.availableAnimations[0].repeat())
            swim_anim.speed = 2.0
        }

        self.rootEntity.addChild(fish.renderContent)
    }
```

## Explanation

### Why 4 waypoints?

A Catmull-Rom spline needs exactly 4 points to evaluate one segment. The fish travels between `waypoints[1]` and `waypoints[2]`, while `waypoints[0]` and `waypoints[3]` act as "guide" points that shape the curve:

```
[0] guide ──→ [1] start ─── curve ─── [2] end ←── [3] guide
```

We generate the starting position as `waypoints[0]` (which doubles as the initial fish position), then 3 more random points inside the room.

### What changed from the starter code

1. **Before:** The fish entity was added directly to `rootEntity` as a bare entity.
2. **After:** The entity is wrapped in a `MovingPathObject`, which clones it and stores the spline state. The `MovingPathObject` is tracked in the `pathObjects` array so `pathUpdate` can iterate over it.

### The `randomPointInRoom()` function

This function (already in the starter code) generates random coordinates and checks if they fall inside the detected room using `RoomAnchor.contains()`. It caps at 100 attempts to avoid blocking the main thread — if no valid point is found, it returns `nil` and we bail out with the `guard` statement.

### Fish setup

- **`fish.renderContent.position = startPos`** — Places the fish at the first waypoint.
- **`fish.renderContent.scale = [0.1, 0.1, 0.1]`** — Scales the model down to a reasonable size.
- **`playAnimation(...repeat())`** — Starts the swim animation loop. The `.repeat()` makes it loop indefinitely, and `speed = 2.0` doubles the animation playback rate.

## Where it goes

**File:** `CoARL/App/PathManager.swift` — Replace the `case .added:` block inside `handleRoomUpdate`.
