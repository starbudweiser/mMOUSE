# mMOUSE user guide

mMOUSE sets up your mice on macOS from the menu bar: buttons, scrolling, pointer and gestures, with settings for each mouse and each application. Version 1.4.3, macOS 14 or later.

## Install and start

1. Download `mMOUSE.zip` from the releases page at [github.com/starbudweiser/mMOUSE](https://github.com/starbudweiser/mMOUSE/releases), unzip it and move the app to Applications.
2. Open mMOUSE and allow control of the Mac (see below). The "Enable mMOUSE" button stays greyed out until you do.
3. Choose whether it starts at login. If Logi Options+ is installed, you can also have it blocked automatically.

![Setup screen](img/wizard-en.png)

Until you set something, mMOUSE leaves the mouse as it is. Every change is applied and saved at once.

### Allow control of the Mac

On macOS 27.3 or later, a small panel shows the steps. Click "Open System Settings": the "System & App Protection Override" pane opens and the panel stays beside it.

1. Click +, then mMOUSE under "Recently Requested".
2. Choose "Override System Protections". "Choose Apps" is not enough: mMOUSE would receive neither clicks nor the wheel.
3. Accept each red warning, then click "Allow System & App Protection Override".
4. Enter your password if macOS asks for it.

Before macOS 27.3, turn mMOUSE on in System Settings > Privacy & Security > Accessibility. A permission given before updating to macOS 27.3 stays valid.

## The window

![Overview](img/overview-en.png)

- On the left, your mice and the per-app profiles.
- At the top, Pause, Import, Settings and Minimize to icon.
- On the right, the selected mouse (connection, battery, identifier) and the live test, which shows what your settings trigger.

## Buttons

![Buttons page](img/buttons2-en.png)

- **Detect a button**: use every button and wheel, then click Finish.
- Listed Logitech, Razer, SteelSeries and Corsair mice get their drawing. Otherwise pick a shape. Pick a button, then click on the drawing to place it; you can rename it.
- Triggers: short, long (about half a second), double, held. "Held" keeps the key or click down and replaces the others.
- Actions: previous or next page, Mission Control, App Exposé, desktops, show desktop, Launchpad or Apps, playback, tracks, volume, mute, brightness, left, right or middle click, keyboard shortcut, script file or macOS Shortcut, do nothing.
- "With the keys" ⌃ ⌥ ⇧ ⌘: a setting for that combination.
- The side wheel and commands read straight from the mouse only have the short press. The left button is never remapped.

A button missing from the list is handled inside the mouse (resolution, device switch): it sends nothing to the Mac.

## Scrolling

![Scrolling page](img/smooth-en.png)

| Mode | Effect |
| --- | --- |
| System | macOS decides. On the horizontal axis, a ×1 to ×10 sensitivity multiplies each notch. |
| Lines | 1 to 10 lines per notch. |
| Pixels | 5 to 200 pixels per notch. |
| Smooth | The page glides instead of jumping. |

- Direction can be reversed axis by axis.
- Smooth scrolling has a "Per notch" and a "Continuous" style; presets Soft, Natural, Quick; sliders Response, Speed, Acceleration, Inertia.
- "Stop bouncing at page end" is ticked by default.
- ⇧, ⌘, ⌥ or ⌃ with the wheel: as macOS, horizontal, zoom, precise or fast.
- Trackpads are left alone.

## Pointer

![Pointer page](img/pointer-en.png)

- Acceleration can be turned off; speed from 0 to 3, sensitivity from 400 to 3,200. "Return to macOS values" undoes it all.
- Pointer as scroll: hold the chosen button and move the mouse.
- The hovered window can take focus.
- Accidental double clicks are ignored under a 10 to 100 ms delay.

## Gestures

![Gestures page](img/gestures-en.png)

- Hold and drag: one action per direction, trigger distance from 20 to 200 px.
- Button combos: two buttons pressed together.
- Held button and wheel: volume, tabs, zoom, desktops, horizontal scrolling or brightness.

## Per-app profiles

![App profile](img/app-en.png)

"Add an app" lists the running apps or lets you choose any application. A profile can be limited to one mouse or one screen, and replaces only the rules you add: scrolling, ⇧ ⌘ ⌥ ⌃ keys, pointer, short, long and double presses. Gestures stay shared. Priority: screen, app, mouse, general.

## Logitech mice

![Logitech tab](img/logitech-en.png)

The tab appears for a Logitech mouse connected over Bluetooth or cable, with Input Monitoring allowed. Mice behind a receiver are not supported yet. Depending on the model: sensor resolution, high-resolution or reversed wheel, buttons handed to mMOUSE, battery with an alert below 15%. Nothing is written until you choose a value.

### Logi Options+

![Block confirmation](img/dialog-en.png)

Blocking stops the Logitech agent and keeps it from restarting, without uninstalling anything. Keyboards and other devices then lose their Logitech settings. You can block by hand, when a Logitech mouse is connected, or while mMOUSE is running. "Restore" or "Quit mMOUSE" restarts what mMOUSE had blocked.

## Settings

![Settings page](img/settings-en.png)

- Service: start at login, restart after an unexpected stop, start without a window, restart the service.
- Icon: menu bar, Dock, both or neither; monochrome or colour icon; close and ⌘M minimize to icon; battery next to the icon.
- Updates, automatic or on demand.
- Export and import settings. A file that runs scripts is flagged before it is applied.
- Import from LinearMouse: shell commands are never imported, and whatever has no equivalent is listed.
- Appearance: dark, sand light or auto; French, English, Spanish, Italian; highly legible font; size from 90 to 150% (⌥ +, ⌥ −, ⌥ 0, or with ⌘), as far as the screen allows.

## If something goes wrong

| Situation | What to do |
| --- | --- |
| The mouse misbehaves | ⌃ ⌥ ⌘ M pauses every setting. |
| Nothing takes effect | Check the permission to control the Mac and that the service is not paused. |
| Actions happen twice | Block Logi Options+. |
| The Logitech mouse does not answer | Bluetooth or cable, and Input Monitoring allowed. |
| No window and no icon | Open mMOUSE again. |

Settings are stored in `~/Library/Application Support/mMOUSE/config.json`.
