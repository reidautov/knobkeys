# KnobKeys

Makes the volume keys work on Mac outputs that have no volume control.

Plug in some gaming headsets, HDMI or DisplayPort monitors, or USB audio boxes, and macOS greys out the
volume slider. The keys do nothing and you have to reach for a knob. KnobKeys gives you the keys back.

- Volume up, down and mute, with a small on-screen bar
- Shift + Option for quarter steps, the same as macOS
- A slider in the menu bar
- Remembers a level for each device
- Headsets with separate game and chat outputs move together
- Stays out of the way when macOS can already control the output

> **Early version (0.1.0).** It grew out of a private tool used daily with one gaming headset. This
> standalone version builds and passes its tests, but nobody has tried it with real sound yet. Start with
> your device's own knob turned low, and please open an issue with what you find.

No driver to install, no account, no network access. Nothing is recorded or saved.

## Install

You need macOS 14.4 or later and Xcode or its command line tools.

```sh
git clone https://github.com/reidautov/knobkeys.git
cd knobkeys
scripts/build_app.sh --install
open /Applications/KnobKeys.app
```

macOS asks for two permissions:

| Permission | Why |
|---|---|
| System Audio Recording | To take the sound on its way to the device and turn it down |
| Accessibility | To hear the volume keys. Without it, the menu bar slider still works |

After a rebuild macOS may ask again, because the permissions belong to that exact build.
`SIGN_ID="your certificate name" scripts/build_app.sh` avoids that.

## Mind your ears

These devices play at full volume whenever KnobKeys isn't running. If you quit it, or switch it off, the
sound jumps back to whatever the device's own knob is set to. Keep that knob at a level you can live with.

## Is my device covered?

```sh
/Applications/KnobKeys.app/Contents/MacOS/KnobKeys --list
```

It prints every output and whether macOS can control it:

```
HDMI Monitor: no volume control  [current output]  [KnobKeys takes this one]
Mac mini Speakers: macOS controls it
```

Known limits:

- Multi-Output and other aggregate devices aren't supported.
- On devices with several output streams, only the first one is controlled.
- Turning sound down in software can't fix a device that is too quiet. There is no boost.

If your monitor has its own volume setting, [MonitorControl](https://github.com/MonitorControl/MonitorControl)
can change that setting directly over the cable, which is the better choice when it works.

## How it works

A Core Audio process tap collects the sound headed to the device and mutes the original. KnobKeys
multiplies it by the volume and plays it into the same device. Changes glide across one audio buffer, so
they don't click. When the app quits or crashes, macOS removes the tap by itself.

Core Audio has no public call to check the System Audio Recording permission, and a tap without it plays
silence. KnobKeys looks up two private macOS functions to check first, and leaves your sound alone if the
answer isn't a clear yes.

## Development

```sh
swift build
swift test
```

`Sources/KnobKeysCore` is the audio part, `Sources/KnobKeys` is the menu bar app. When reporting a bug,
include your macOS version and the output of `--list`.

## License

MIT
