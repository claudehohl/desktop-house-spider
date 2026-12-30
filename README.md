# Desktop House Spider

A life-size house spider that walks over your open windows and flees from your mouse. Made with [Godot](https://godotengine.org).

![The spider by day, in the evening and at night](docs/img/light-modes.webp)

- The spider sits still for a long time, and then it runs.
- It gets its real size from the pixel density of your screen.
- Its shadow falls on the windows below.
- A key or a click quits the program.

## How it works

See [docs/architecture.md](docs/architecture.md): animated drawings show the behaviour, the gait, the hairs and the shadow.

## Download

Get the program from the [releases](https://github.com/claudehohl/desktop-house-spider/releases/latest). You do not need Godot.

| System | File | First start |
|---|---|---|
| Windows | `windows-x86_64.zip` | The program is not signed. If Windows shows a warning, select "More info" and "Run anyway". |
| macOS | `macos-universal.zip` | The program is not notarized. If macOS blocks it, allow it in System Settings, "Privacy & Security". |
| Linux | `linux-x86_64.tar.gz` | Unpack it and start `house-spider`. |
| Android | `android-arm64.apk` | Allow the installation from your browser or file manager. |

On Android, the spider walks over the app that you used last. A finger scares it. To quit, use the back button or the back gesture. It keeps its real size, so it has little room on a phone.

## Light

By default, the spider looks as in daylight. You can choose the light that fits your room.

**Android:** Tap with two fingers. The light changes from day to evening to night, and back to day. The app remembers it.

**Computer:** Add a switch when you start the program:

| Switch | Light |
|---|---|
| `--evening` | Dim, warm lamp |
| `--night` | Dark room, only the screen gives light |

Open a terminal in the folder with the program, for example for the night:

| System | Command |
|---|---|
| Windows | `.\house-spider.exe --night` |
| macOS | `open "House Spider.app" --args --night` |
| Linux | `./house-spider --night` |
| From source | `godot --path . --night` |

## Run from source

You need Godot 4.7.

```sh
git clone https://github.com/claudehohl/desktop-house-spider
cd desktop-house-spider
godot --headless --import   # only once
godot --path .
```

## Linux application menu

This adds the spider to your menu. Run it in the project folder:

```sh
mkdir -p ~/.local/share/applications
sed "s|/path/to/desktop-house-spider|$PWD|" desktop-house-spider.desktop \
  > ~/.local/share/applications/desktop-house-spider.desktop
```

The path to the project folder must not contain spaces.

## License

[GPL-3.0](LICENSE)
