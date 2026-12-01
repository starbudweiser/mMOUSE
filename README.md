# mMOUSE

## About

**mMOUSE** is a native macOS menu bar app to set up your mice: wheel direction and distance per notch, pointer speed and acceleration, and button actions. It can start at login as a background agent, and it can stop Logi Options+ (and bring it back) so the two do not act on the same buttons.

- Authors: Starbudweiser & Claude Code (Anthropic). MIT License, © 2026 Starbudweiser.
- Provided as is, without warranty. Part of the **DESKTOP MAC TOOLKIT**. Inspired by LinearMouse; no code shared, not affiliated with its authors.
- In the app: menu **mMOUSE > About mMOUSE**.

![The mMOUSE overview with the button map, scrolling and pointer settings, and the live test panel.](docs/screenshot.png)

## Features

- Scrolling: system, lines or pixels per notch, reverse direction per axis, ⇧ ⌘ ⌥ ⌃ + wheel (horizontal, zoom, precise, fast). Trackpads are left alone.
- Pointer: speed, sensitivity, acceleration off. macOS values are restored when mMOUSE stops.
- Your mouse, as it is: **Detect a button** records whatever each control really sends (mouse button, keystroke, horizontal wheel, media command), so the list matches your model. Each one can be reassigned.
- A drawing of your mouse: a plain schematic (a known model, or a family shape you pick) with one numbered marker per control. Listed Logitech, Razer, SteelSeries and Corsair mice are recognised by their USB or Bluetooth identifier, then by name, and their drawing leaves out the controls the model lacks. Behind a Logitech Unifying or Bolt receiver macOS only sees the receiver, so you pick the shape yourself. Click or drag on the drawing to place and rename controls; press a button and its marker lights up.
- Actions: pages, Mission Control and desktops, media, brightness, other mouse button, keyboard shortcut. The left button is never remapped.
- Service: start at login, restart after a crash, menu bar, Dock, both or neither. ⌃⌥⌘M pauses everything.
- Logi Options+: full block and restore, without uninstalling anything. Keyboards lose their Logitech settings while it is blocked.
- French, English, Spanish, Italian. Automatic updates.

Not there yet: per-app profiles, long press and gestures, smooth scrolling, Logitech hardware settings.

macOS asks for the Accessibility permission. Mouse identification and pointer settings rely on private macOS interfaces that a system update could break.

## Français

mMOUSE règle vos souris sous macOS : sens et distance de la molette, vitesse et accélération du pointeur, actions des boutons. Un schéma de la souris montre où se trouve chaque commande détectée. Les souris Logitech, Razer, SteelSeries et Corsair fichées reçoivent leur propre dessin ; derrière un récepteur Logitech Unifying ou Bolt, choisissez la forme vous-même. L'application peut démarrer avec la session et bloquer Logi Options+ de façon réversible. Les profils par application, les gestes, le défilement fluide et les réglages matériels Logitech arriveront ensuite.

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
