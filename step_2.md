# Step 2: Create MovingPathObject

## Goal

We need an entity wrapper that holds the per-fish state for spline-based movement. This includes the waypoints the fish will follow, its progress along the current spline segment, and its current speed.

## What to do

Replace the contents of `MovingPathObject.swift` with the following:

```swift
import Foundation
@preconcurrency import RealityKit
import UIKit
import ARKit

@MainActor
class MovingPathObject: Entity {
    var pathDescriptor: PathDescriptor
    let renderContent: Entity

    let uiOrigin = Entity()

    // Catmull-Rom spline state
    var waypoints: [SIMD3<Float>]
    var t: Float = 0.0
    var speed: Float = 0.0

    init(pathDescriptor: PathDescriptor, renderContentToClone: Entity, initialWaypoints: [SIMD3<Float>]) {
        self.pathDescriptor = pathDescriptor
        self.renderContent = renderContentToClone.clone(recursive: true)
        self.waypoints = initialWaypoints
        super.init()
        name = renderContent.name

        scale = renderContent.scale
        renderContent.scale = .one

        let bounds = renderContent.visualBounds(relativeTo: nil)
        components.set(
            CollisionComponent(
                shapes: [ShapeResource.generateBox(size: bounds.extents)],
                isStatic: true,
                filter: CollisionFilter(group: PlaneAnchor.horizontalCollisionGroup, mask: .all)
            )
        )

        addChild(renderContent)
        addChild(uiOrigin)

        let verticalOffset = -bounds.min.y
        renderContent.position.y = verticalOffset
    }

    required init() { fatalError("`init` is unimplemented.") }
}
```

## Explanation

### Key properties

- **`pathDescriptor`** — References the `PathDescriptor` from Step 1 (holds `maxSpeed`).
- **`renderContent`** — A clone of the loaded 3D model (the fish). We clone it so each fish instance is independent.
- **`waypoints`** — An array of at least 4 `SIMD3<Float>` points. A Catmull-Rom spline needs exactly 4 points to evaluate a curve segment: `p0` and `p3` are "guide" points that influence the curve shape, while the fish actually travels between `p1` and `p2`.
- **`t`** — A parameter from 0.0 to 1.0 representing how far the fish has progressed along the current segment (from `waypoints[1]` toward `waypoints[2]`).
- **`speed`** — The fish's current velocity in m/s. This will ease toward `maxSpeed` each frame.

### Why clone the entity?

`renderContentToClone.clone(recursive: true)` creates a deep copy of the model entity. This is necessary because if you spawn multiple fish, they each need their own entity instance — you can't add the same entity to the scene graph twice.

### Collision setup

The `CollisionComponent` gives the fish a bounding-box collision shape. This is useful for future interactions like tap-to-select or physics queries, even though the fish itself isn't a physics body.

### The `uiOrigin` entity

This is a placeholder for future UI attachments (like info popups above the fish). It's added as a child so it moves with the fish automatically.

## Also add to PathManager

Add a `pathObjects` array in `PathManager` to track all active fish. In `PathManager.swift`, add this property:

```swift
public var pathObjects = [MovingPathObject]()
```

## Where it goes

**File:** `CoARL/App/MovingPathObject.swift` — Replace the entire commented-out file.

**File:** `CoARL/App/PathManager.swift` — Add `pathObjects` property inside the class.
