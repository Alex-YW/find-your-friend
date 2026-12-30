# Find Your Friend · 万龙

An offline iPhone prototype for Wanlong in Chongli. **v0.3 is the current source milestone.** The shared Swift code has passed Linux tests. The iOS target still needs its first Xcode build and on-device verification.

[Five testing milestones](MILESTONES.md) · [Map source and license](MAP.md)

## First run on a Mac

1. Install Xcode with an iOS 17 or newer simulator runtime. Clone this repository or unzip the source.
2. Open `FindYourFriend.xcodeproj`. Choose **FindYourFriend** and an iPhone simulator. Press **⌘R**. All app resources are local. There are no third-party app dependencies.
3. Allow location access while using the app. The first launch uses Simplified Chinese. Tap **EN** in the upper-left **中文 / EN** control for English. The app remembers this choice. Select Wanlong or search for 万龙. Tap **开始 / Start**. The map also works if permission is denied. Drag and pinch to explore. The arrow switches between following an in-bounds fix and the full resort. The compass opens the legend. **×** asks before ending the session.
4. To move the dot at home, drag [Examples/Wanlong.gpx](Examples/Wanlong.gpx) into the Xcode project navigator locally, leaving target membership unchecked. Run under the debugger and select **Debug → Simulate Location → Wanlong**. The sample travels uphill on part of 五索 and reverses. It tests map movement. Xcode may vary timing and omit speed or elevation accuracy, so use the deterministic tests below for status checks.
5. For a physical iPhone, select the app target's **Signing & Capabilities**, select your Personal Team and change the bundle identifier if necessary. Connect your iPhone, enable Developer Mode if prompted and select it as the run destination. Stop location simulation before testing real GPS.

For a command-line build check on a Mac with the iOS simulator SDK installed, run

```sh
xcodebuild -project FindYourFriend.xcodeproj -scheme FindYourFriend \
  -destination 'generic/platform=iOS Simulator' build
```

## Verify activity detection without Xcode

Run `swift test` at the repository root with Swift 5.9 or newer. The package compiles the same [map reader](Core/Resort.swift) and [classifier](Core/Activity.swift) used by the iOS target. The XCTest suite loads the bundled map. It needs no GPS or internet.

The classifier uses up to 15 seconds of fixes. It needs at least four samples spanning eight seconds before assigning a status. A lift requires ascent and forward travel along a mapped lift. In the Wanlong map area, downhill displacement and elevation loss can indicate skiing even between trails or under a lift. Insufficient motion evidence yields **Unknown**.

For a detected descent, the panel estimates piste status separately. The dataset contains trail centerlines, so the prototype assumes 26 m on each side of a line. It compares the last three fixes to the nearest run at each position, accounting for reported horizontal accuracy.

- **Skiing · On-piste** means all three fixes are inside that distance even after adding GPS uncertainty. A trail name appears only when recent movement identifies it confidently.
- **Skiing · Off-piste** means all three fixes remain outside that distance after subtracting GPS uncertainty.
- **Skiing · Piste uncertain** covers mixed readings and uncertain edges.

These are map estimates. Real widths vary, some designated runs may be missing, and other downhill motion can resemble skiing. No forest data is used.

## Scope

- Simplified Chinese and English controls, Chinese trail and lift names, metric units, portrait iPhone, iOS 17+. The iOS language settings control system permission dialogs and the name under the app icon.
- Home requests periodic foreground fixes for the GPS card. Start enables continuous foreground updates. Exit clears the activity window and resumes home readings. Backgrounding stops updates and clears the window.
- All position history is temporary and on-device. No accounts, uploads, groups, backend or analytics. External attribution links open only when tapped.
- The static map is a prototype. No live openings or route guidance. Confirm GPS alignment, trail grades and station locations before relying on the map.
