# Step 1: Define PathDescriptor

## Goal

Before we can move a fish along a path, we need a data structure that describes **how** the fish should move. We'll create a simple `PathDescriptor` struct that holds movement parameters.

## What to do

Add the following struct at the top of `PathManager.swift`, just above the `PathManager` class definition:

```swift
struct PathDescriptor {
    let maxSpeed: Float
}
```

## Explanation

- `maxSpeed` — The maximum velocity the fish can reach (in meters per second). The fish will ease into this speed over time rather than jumping to it instantly, which creates smoother acceleration.

This struct is intentionally minimal. For a Catmull-Rom spline, the path itself is defined by waypoints (which we'll add to the fish entity in Step 2), not by the descriptor. The descriptor just controls the speed along the path.

## Where it goes

**File:** `CoARL/App/PathManager.swift`

```swift
import Foundation
import RealityKit
import RealityKitContent
import ARKit
import SwiftUI

struct PathDescriptor {       // <-- Add this
    let maxSpeed: Float
}

@Observable
@MainActor
final class PathManager {
    // ... existing code ...
}
```
