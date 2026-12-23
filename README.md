<p align="center">
  <img src="docs/icon.png" width="128" alt="DockSitter icon: a black cat holds the Dock">
</p>

# DockSitter

DockSitter is a small macOS menu bar app. It keeps the Dock on the display you choose.

With two or more displays, macOS moves the Dock when the cursor touches the bottom edge of another display. This often happens by accident. DockSitter prevents it.

<p align="center">
  <img src="docs/settings.png" width="460" alt="DockSitter settings: pin switch, display, position, full-screen option, open at login">
</p>

## Features

- Keeps the Dock on the main display or on a specific display.
- Sets the Dock position: bottom, left or right.
- Works with full-screen apps and with a Dock that hides automatically.
- Moves the Dock back after sleep, unlock, a display change or a Dock restart.
- English and Russian interface.

## Examples

### A monitor above a laptop

<img src="docs/monitor-above-laptop.png" alt="Without DockSitter, the Dock jumps to the monitor when the cursor touches its bottom edge. With DockSitter, the Dock stays on the laptop.">

Set **Display** to the laptop. The cursor still moves between the displays as usual.

### Two displays side by side

<img src="docs/side-by-side.png" alt="Without DockSitter, the Dock jumps to the laptop when the cursor touches its bottom edge. With DockSitter, the Dock stays on the monitor.">

Set **Display** to the monitor. If you disconnect the monitor, the Dock goes to the main display. When you connect the monitor again, the Dock returns to it.

### A full-screen app on the main display

<img src="docs/full-screen.png" alt="Optional: while an app fills the main display, the Dock moves to the second display. When you leave full screen, the Dock returns to the main display.">

By default, the Dock stays on its display even when an app fills the screen.

To use the Dock on the second display during that time, turn on **Move the Dock to a free display**. DockSitter moves the Dock there when the main display shows a full-screen app. If the second display also shows a full-screen app, the Dock does not move.

The Dock returns when you leave full screen. To use it on the main display before that, push the cursor against the bottom edge. The Dock goes back to the second display a few seconds after the cursor leaves it.

## Install

You build the app from source. You need macOS 14 or later and Xcode 16 or later, or its Command Line Tools.

```sh
./scripts/build.sh
ditto build/DockSitter.app /Applications/DockSitter.app
open /Applications/DockSitter.app
```

On first launch, macOS asks for a permission. Open System Settings and turn on DockSitter.

To update, quit DockSitter and run the same commands again.

If the menu bar is full, macOS can hide the icon. Open the app again to show the settings window.

### Keep the permission between builds

Without a signing certificate, macOS treats each build as a new app. The old permission no longer applies, even if System Settings shows it as on. Reset it, then open the app and grant the permission again:

```sh
tccutil reset Accessibility io.github.ignsm.docksitter
```

To avoid this, sign the app with your own certificate:

```sh
security find-identity -v -p codesigning
SIGN_IDENTITY="Apple Development: Your Name (TEAMID)" ./scripts/build.sh
```

## Permission and privacy

DockSitter needs the Accessibility permission to read the position of the Dock and to correct cursor movement near display edges. macOS 27 calls it "Device Control and Data Access".

DockSitter does not read the keyboard or your files. It does not use the network.

## How it works

macOS has no public function that sets the display of the Dock. DockSitter uses two methods:

1. **Guard.** An event tap reads mouse movement. If the cursor comes within 3 px of an edge that can call the Dock to the wrong display, the app stops it there.
2. **Move.** If the Dock is on the wrong display, the app pushes the cursor against the correct edge until the Dock arrives. Then it puts the cursor back. This usually takes less than half a second. The app gives up after 3 seconds.

The app also uses private macOS functions to change the Dock position and to detect full screen. A future macOS version can break them.

## Known limits

- macOS cannot show the Dock on an edge that another display covers completely. The app tells you when this is the case.
- With the Dock on the left or right, macOS can keep it on the main display.
- Hot corners on a guarded edge do not work.
- While DockSitter is on, it overrides the Dock position in System Settings.

## Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md).

## License

[MIT](LICENSE)
