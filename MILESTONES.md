# Testing milestones

**Current target — v0.3, foreground iPhone prototype for Wanlong.** These are cumulative testing stages. Source progress, simulator checks and field validation are recorded separately. None is a published build.

| Version | Deliverable | Evidence so far | Remaining acceptance checks |
| --- | --- | --- | --- |
| **v0.1** | Offline Wanlong trail and lift map, labels, station endpoints, pan, pinch and recenter | Bundled 35 run segments and 9 lifts. Swift decoding, coordinate bounds, travel directions and segment checks passed. | Build on a Mac. Inspect labels, gestures and offline launch in airplane mode. Compare several known station and trail positions to independent GPS readings. |
| **v0.2** | Searchable resort picker, contour home screen, GPS card, Start, moving marker, speed, elevation and confirmed exit | SwiftUI and Core Location source added. Xcode project references checked. | Check permission grant, denial and recovery, GPS freshness, off-resort behavior, physical movement and session restart on iPhone. |
| **v0.3** | Identify lift rides, skiing, stationary and unknown. Estimate on-piste, off-piste or uncertain separately for skiers. | Current source target. 14 XCTest cases passed on Linux, including leaving and rejoining a run, skiing between runs and descending under a lift. | Build and run the integrated app. Compare the provisional 26 m centerline threshold with real piste widths. Measure transition delay and accuracy on independently labeled recordings. |
| **v0.4** | In-app simulation and GPX replay with adjustable speed, GPS noise, outages and lift stops | Planned. The short Xcode fixture and core tests are early test aids. | Feed replay through the same classifier as GPS. Compare to separate ground truth. Test 1×, 5×, 10× and 60×, pause, reset and recovery. |
| **v0.5** | Physical-device beta with background tracking, battery checks, offline recovery and UI refinement | Planned. v0.3 deliberately stops GPS in the background. | Test an hour of locked-screen movement on a real iPhone with the debugger disconnected. Measure battery, gaps and recovery. Repeat in cold weather at Wanlong. |

### v0.3 language checks for the first Xcode run

1. On a fresh install with the iPhone set to English, check that **中文** is selected in the upper left and **开始** appears on the home screen.
2. Switch to **EN**. Check resort search, GPS messages, the map key, activity labels and the exit prompt. Trail names such as 金龙道 should remain in Chinese.
3. Relaunch to check that English persists. Switch back to **中文** and repeat, including a denied GPS permission and a named lift ride. Check the layout on a small iPhone.

## Test record

- **v0.3 GPS signal display** · Replaced the three tags with a single accuracy button. All 19 Linux XCTest cases passed, including signal thresholds and elapsed time. On iPhone, check that the age counts up between fixes in both languages. Tap the button and watch longitude, latitude and altitude through a refresh. Test a GPS delay and recovery.
- **v0.3 compact readings** · Check that the three tags stay in one row directly under Start on a small iPhone. In both languages, verify that only changing digits animate and that the time below the tags advances only on a valid GPS update. Check the delay message after 30 seconds without an update.
- **v0.3 home screen** · The first iPhone installation succeeded. The tester reported a flash and recurring “Searching” during periodic location refreshes. The updated source retains readings and combines latitude and longitude. All 17 Linux XCTest cases passed. On the next phone build, watch several refreshes, verify the coordinates fit in both languages, and check Start with Reduce Motion on and off.
- **v0.1–v0.3 source** · Swift 6.1.2 on Linux x86-64. Eight XCTest cases passed with no skips. Swift source syntax and Xcode project structure checked. Apple SDK type checking, simulator launch, signing, GPS, UI appearance and all physical-device tests are still open.
- **v0.3 piste classification** · 14 XCTest cases passed with no skips on Swift 6.1.2 for Linux. App source syntax checked. Synthetic tracks used the bundled Wanlong map. Native and mountain checks remain open.
- For each future run, record the commit, phone model, iOS version, GPS source, conditions, observed result and remaining issues here. Keep personal GPS traces out of version control.

## Proposed targets to measure

- Cold start under three seconds. Map and gestures usable offline.
- Moving fixes roughly every 1–5 seconds when GPS allows. Typical activity transition within 10–15 seconds.
- At least 95% correct activity labels on representative, independently labeled simulation data. Include unknown periods, stops and descents under lifts. Report transition delays separately. The small unit suite does not establish this percentage.
- In v0.5, continuous tracking for one locked hour and a battery target below 10 percentage points per hour.

Private groups, shared locations, meetup estimates, hosting and distribution are later decisions outside these five stages.
