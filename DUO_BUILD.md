# Moonlight Duo: experimental development build

This is William's unofficial Moonlight fork for iPhone Duo and Apollo. It is an early implementation, not a signed app or a device-verified release. The original Moonlight streaming engine, license, and credits remain in place.

## Build on your Mac

Use **Xcode 27.1 or newer**, including its iOS SDK. The fold adapter uses the public iOS 27.1 UIKit APIs, so an older SDK cannot compile this branch. The deployment target remains iOS 15; automatic fold handling is guarded by runtime availability.

In Terminal:

```sh
git clone --recursive --branch codex/duo-laptop-mode https://github.com/willbberry2270/moonlight-ios.git moonlight-duo
cd moonlight-duo
open Moonlight.xcodeproj
```

In Xcode, select the **Moonlight** target and scheme (not Moonlight TV). Open Signing & Capabilities, choose your own development team, and enable automatic signing. This branch uses `com.willbberry2270.moonlight-duo`; change it if your account needs another unique identifier. Connect your Duo, select it as the run destination, enable Developer Mode on the phone if requested, and press Run. The installed app is named **Moonlight Duo**, so it is easy to distinguish from the App Store version. It has its own settings and pairing data.

## Connect to Apollo

Pair Moonlight Duo with your existing Apollo host. In Apollo's client permissions, give this new client permission to list and launch apps, view streams, use the keyboard, and use the mouse. A new pairing can have fewer permissions than your original Moonlight client. Start the Apollo app configured to use its virtual display. The client requests a resolution; the host display and the game must actually render at that resolution for a matching aspect ratio without bars.

## Use Laptop Mode

During a stream, tap **Display** in the upper-right corner:

- **Automatic Laptop Mode** is the default. An active horizontal fold region in a tall window puts video above the hinge and controls below it. Flattening the device restores the full video view. A vertical, book-like fold does not activate Laptop Mode.
- **Laptop Mode (manual)** previews the split even when flat. It stays selected across streams. A window too small for the control deck falls back to fullscreen; this also lets the outer display remain usable.
- **Fullscreen** disables automatic switching until you choose Automatic again.

The control deck offers a US-style keyboard plus trackpad, or a larger trackpad. Tap to left-click; tap with two fingers to right-click; move two fingers to scroll; hold one finger briefly and move it to drag. Separate left/right mouse buttons can be held while moving on the trackpad. Shift, Ctrl, Alt, and Win are sticky toggles: tap once to hold, tap again to release. The deck releases its held inputs when switching views, opening Display, leaving Laptop Mode, or backgrounding/disconnecting.

For desktop use, turn off the existing gamepad overlay in Moonlight's settings. The prototype retains Moonlight's original gamepad overlay and its positioning; a separate customizable game control deck is not included yet.

## Choose a resolution

The Display menu also has three choices for the **next stream**:

- Saved resolution: use the normal Moonlight setting (default).
- Match full display: request the current app viewport in pixels.
- Match laptop display: request the upper viewport in pixels. Reconnect while the Duo is tall and in the intended laptop position. If the window cannot accommodate a laptop layout, the saved resolution is used.

Select the profile, disconnect with the existing left-edge swipe, then reconnect to the same Apollo app. Leave the PC app running. Resolution choices are calculated from the live view and display scale, rounded down to even dimensions, and proportionally capped at 3840 pixels on the longer axis. They do not overwrite the saved Moonlight resolution. Switching the layout during a stream resizes the picture without stretching or cropping, but does **not** renegotiate Apollo's video resolution. Bars can remain until reconnecting with a matching profile; some games also enforce their own aspect ratio.

## Verification

The portable geometry tests have passed in the development environment:

```sh
cc -std=c11 -Wall -Wextra -Werror tests/duo-layout-test.c -lm -o /tmp/duo-layout-test
/tmp/duo-layout-test
```

The full Xcode build, signing, hardware decoding, hinge transitions, and Apollo input have **not** been verified on a Mac or physical Duo by the developer assistant. Before treating this as a usable build, check:

1. Build and launch, pair with Apollo, and start a stream using Saved resolution.
2. While flat, verify normal touch input and optional physical controllers/mice/keyboards.
3. Select manual Laptop Mode in a tall window. Check video bounds, keys, Shift/Ctrl shortcuts, click, right-click, scroll, and drag.
4. Select Automatic. Fold/unfold without rotating, then rotate into a vertical fold. Confirm the split follows the actual fold and fully restores video afterward.
5. Hold a key or mouse button, then background the app or leave Laptop Mode. Confirm no input remains held on the PC.
6. Reconnect with each matching profile; compare the requested stream resolution with Apollo's Windows display setting. Check games that enforce a fixed aspect ratio separately.
7. Try the outer display, asymmetric safe areas, and Split View. Check that controls remain reachable and that absolute-touch zoom resets only when the video viewport changes.

The existing repository CI also builds tvOS; the new control deck and fold adapter are included only in the iOS target.

## Upstream credit

The scene lifecycle and renderer-resizing foundation adapts [Moonlight PR #729](https://github.com/moonlight-stream/moonlight-ios/pull/729) by antoinealbaut23, including the original contributors credited there. This branch adds the Laptop Mode layout, control deck, resolution profiles, and geometry tests on top of that work. Original Moonlight project: https://github.com/moonlight-stream/moonlight-ios.
