# mMOUSE

## About

**mMOUSE** is a native macOS menu bar app to set up your mice: wheel and smooth scrolling, pointer, buttons and gestures, with different settings per mouse and per application. It can start at login as a background agent, and it can stop Logi Options+ (and bring it back) so the two do not act on the same buttons.

- Authors: Starbudweiser & Claude Code (Anthropic). MIT License, © 2026 Starbudweiser.
- Provided as is, without warranty. Part of the **DESKTOP MAC TOOLKIT**. Inspired by LinearMouse; no code shared, not affiliated with its authors.
- In the app: menu **mMOUSE > About mMOUSE**.

![The mMOUSE overview with the button map, scrolling and pointer settings, and the live test panel.](docs/screenshot.png)

## Features

- Scrolling: system, lines, pixels or smooth, reverse direction per axis, ⇧ ⌘ ⌥ ⌃ + wheel (horizontal, zoom, precise, fast). Smooth scrolling has three presets and four sliders. Trackpads are left alone.
- Pointer: speed, sensitivity, acceleration off. Scroll by moving the mouse while holding a button, bring the hovered window to the front, filter accidental double clicks. macOS values are restored when mMOUSE stops.
- Your mouse, as it is: **Detect a button** records whatever each control really sends (mouse button, keystroke, horizontal wheel, media command), so the list matches your model. Each one can be reassigned.
- Buttons: a short press, a long press, a double click or a held action on each control, optionally with ⇧ ⌘ ⌥ ⌃. Hold and drag in four directions, press two buttons together, or hold a button and turn the wheel.
- Actions: pages, Mission Control and desktops, media, brightness, other mouse button, keyboard shortcut, script file or macOS Shortcut. The left button is never remapped.
- Profiles: each mouse keeps its own settings, and an application profile replaces only what you change in it. A profile can also be limited to one mouse or one display.
- Logitech: for mice connected over Bluetooth or cable, sensor resolution, high-resolution wheel, buttons handed to mMOUSE and battery level, written only when you choose a value. Mice behind a receiver are not supported yet.
- A drawing of your mouse: a plain schematic (a known model, or a family shape you pick) with one numbered marker per control. Listed Logitech, Razer, SteelSeries and Corsair mice are recognised by their USB or Bluetooth identifier, then by name, and their drawing leaves out the controls the model lacks. Behind a Logitech Unifying or Bolt receiver macOS only sees the receiver, so you pick the shape yourself. Click or drag on the drawing to place and rename controls; press a button and its marker lights up.
- Import from LinearMouse (shell commands are never imported), export and import of your own settings.
- Service: start at login, restart after a crash, menu bar, Dock, both or neither. ⌃⌥⌘M pauses everything.
- Logi Options+: full block and restore, without uninstalling anything. Keyboards lose their Logitech settings while it is blocked.
- French, English, Spanish, Italian. A highly legible font option. The whole interface can be shown from 90 to 150 %, from the settings or with ⌥ + and ⌥ − (⌘ works too), as far as the screen allows. Automatic updates.

mMOUSE needs permission to control the Mac. On macOS 27.3 or later you give it in System Settings › Privacy & Security › System & App Protection Override (mMOUSE shows the steps); on earlier versions, in Accessibility. Mouse identification and pointer settings rely on private macOS interfaces that a system update could break.

## Français

mMOUSE règle vos souris sous macOS : molette et défilement fluide, pointeur, boutons et gestes, avec des réglages propres à chaque souris et à chaque application. Chaque bouton peut avoir un appui court, long, double ou maintenu. Un schéma de la souris montre où se trouve chaque commande détectée. Les souris Logitech branchées en Bluetooth ou par câble reçoivent aussi leurs réglages matériels (résolution, molette, boutons, batterie) ; derrière un récepteur, ce n'est pas encore le cas. Les réglages de LinearMouse peuvent être repris, et Logi Options+ peut être bloqué de façon réversible. L'interface s'affiche de 90 à 150 %, depuis les réglages ou avec ⌥ + et ⌥ −, dans la limite de l'écran.

## Development

```
DEV=1 ./build_app.sh      # mMOUSE DEV edition (fr.stephan.mmouse.dev)
./build_app.sh            # local version, installed in Applications Personnelles
mMOUSE --selftest         # engine, configuration and translation tests
mMOUSE --hidpp-probe      # read-only look at Logitech HID++ devices
node tools/gen_drawings.js  # rebuild Resources/drawings.json from tools/drawings.js
./release.sh 1.0.0        # notarization and GitHub release (on request)
```

See `ARCHITECTURE.md`.

## Support / Soutenir

This app is free. If it is useful to you, you can support the project (optional, no reward expected): [GitHub Sponsors](https://github.com/sponsors/starbudweiser).

Cette appli est gratuite. Si elle vous est utile, vous pouvez soutenir le projet (facultatif, sans contrepartie) : [GitHub Sponsors](https://github.com/sponsors/starbudweiser).
