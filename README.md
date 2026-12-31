# Find Your Friend · 万龙

An offline iPhone prototype for Wanlong in Chongli. **v0.3 is the current source milestone.** The first phone installation succeeded. The revised home screen still needs an Xcode build and on-device verification.

[Five testing milestones](MILESTONES.md) · [Map source and license](MAP.md)

## Run on your iPhone from Xcode

1. Use an iPhone running iOS 17 or later and an Xcode version that supports its iOS version. Clone this repository or unzip the source. Open `FindYourFriend.xcodeproj` on your Mac. All app resources are local.
2. Connect and unlock your iPhone. Trust the Mac if asked. If Xcode requests Developer Mode, enable it in **Settings → Privacy & Security → Developer Mode** on the iPhone, restart and confirm.
3. Sign in under **Xcode → Settings → Accounts** (or **Apple Accounts**). A free Apple Account works for personal testing. In the project navigator, select the blue project, then **Targets → FindYourFriend → Signing & Capabilities**. Leave automatic signing enabled and select your **Personal Team**. If Xcode reports that the bundle identifier is unavailable, replace it with a unique one.
4. Choose the **FindYourFriend** scheme and your connected iPhone in Xcode's toolbar. Press **⌘R** to build, sign, install and launch. If prompted to trust the developer, follow the prompt under **Settings → General → VPN & Device Management** on your phone.
5. Allow precise location while using the app. The first launch uses Simplified Chinese. Tap **EN** in the upper-left **中文 / EN** control for English. Tap **开始 / Start**. Away from Wanlong, expect an outside-map notice and no live dot on the resort. Drag and pinch to explore. **×** asks before ending the session.

### Try Wanlong from home

With the app running from Xcode and the map open, choose **Debug → Simulate Location → Wanlong**. The [sample GPX route](Examples/Wanlong.gpx) is already in the project navigator. It follows part of 五索 uphill and reverses. Tap the location arrow to switch between following the dot and the resort overview. Xcode may vary timing or omit speed or elevation accuracy, so use the core tests below for reproducible activity checks. Set **Simulate Location → Don't Simulate Location** or stop the debug session to return to real GPS.

For a simulator run, choose an installed iPhone simulator instead of a physical device and press **⌘R**. A signing team isn't needed for this route.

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
- Home requests GPS about every ten seconds. The button under Start shows estimated horizontal accuracy and the age of the last valid position. Tap it to see longitude, latitude and altitude. The panel continues to update while open.
- The bars represent the iPhone’s horizontal accuracy estimate. Three green bars mean ±10 m or better, two orange bars mean over 10 m through 25 m, and one red bar means over 25 m. The bars are gray before the first position and after 30 seconds without a valid update. The last valid readings stay visible and the details panel flags delayed readings.
- Start enables continuous foreground updates. Exit clears the activity window and resumes home readings. Backgrounding stops updates and clears the readings.
- Start uses dark Liquid Glass when built with Xcode 26 for iOS 26 or later and a shaded material on earlier versions. Reduce Motion disables the breathing effect and digit animations.
- All position history is temporary and on-device. No accounts, uploads, groups, backend or analytics. External attribution links open only when tapped.
- The static map is a prototype. No live openings or route guidance. Confirm GPS alignment, trail grades and station locations before relying on the map.
