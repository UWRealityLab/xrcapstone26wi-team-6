# XR Capstone Team Template

Template for CSE 481 V repositories 

> [!IMPORTANT]
> Replace with the title and  description of your project

**Team:** 
- Student 1 (email@uw.edu)

> [!IMPORTANT]
> Update with your team's info

In this repository:

- `.gitattributes`: Git file handling configuration. Edit this to modify how different files are treated.
- `.gitignore`: Files that should not be managed by git. Edit this to ignore more or less stuff.
- `LICENSE`: MIT License. Change as needed.
- `.github/pull_request_template.md`: Helpful template that ensures you have everything you need to submit work. Customize as needed.
- `README.md`: This file.

# Setup Instructions

## Prerequisites

- **Xcode** (with visionOS SDK)
- **Git** — [Install](https://git-scm.com/install/)
- **Git LFS** — [Install](https://docs.github.com/en/repositories/working-with-files/managing-large-files/installing-git-large-file-storage)

## 1. Clone the Repository

```bash
git clone <your team's repo URL>
cd <repo-folder>
```

## 2. Initialize Git LFS and Pull Assets

The project uses Git LFS to manage large files (3D models, images, audio, etc.). After cloning, initialize LFS and pull the actual file contents:

```bash
git lfs install
git lfs pull
```

> [!WARNING]
> If you skip this step, asset files will remain as small text pointers instead of real files, and the Xcode build will fail with errors like **"Distill failed for unknown reasons"** in `Assets.xcassets`.

## 3. Create Your Local Signing Configuration

Each developer needs their own `Local.xcconfig` file for code signing. This file is gitignored and must be created manually.

1. In the **project root** (next to `Base.xcconfig`), create a new file called `Local.xcconfig`.
2. Add the following, replacing the placeholder values with your own:

```
PRODUCT_BUNDLE_IDENTIFIER = com.yourname.coarl
DEVELOPMENT_TEAM = YOUR_TEAM_ID
```

- **`PRODUCT_BUNDLE_IDENTIFIER`** — A unique bundle ID of your choice (e.g., `com.janedoe.coarl`).
- **`DEVELOPMENT_TEAM`** — Your Apple Development Team ID. You can find this in Xcode under **Signing & Capabilities**, or in your [Apple Developer account](https://developer.apple.com/account).

> [!IMPORTANT]
> Do **not** commit `Local.xcconfig` — it is already in `.gitignore`. The tracked `Base.xcconfig` provides shared defaults and includes your local overrides via `#include? "Local.xcconfig"`.

## 4. Open and Build in Xcode

1. Open `CoARL.xcodeproj` in Xcode.
2. Select the visionOS simulator or a connected Apple Vision Pro device.
3. Build and run.
