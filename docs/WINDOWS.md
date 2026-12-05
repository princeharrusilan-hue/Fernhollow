# Export Fernhollow for Windows

[Back to the project](../README.md)

The [Windows Desktop preset](../export_presets.cfg) targets 64-bit Windows. It exports the game data to a separate pack and includes the JSON files needed by the maps, shops and checkpoints.

1. Open the project in Godot 4.7.2 Standard. Install the matching standard export templates through **Editor → Manage Export Templates**.
2. Create a folder named `build` in the project directory.
3. Choose **Project → Export → Windows Desktop → Export Project**. Save as `build/Fernhollow.exe` and leave **Export With Debug** off.
4. Keep `Fernhollow.exe` and `Fernhollow.pck` in the same folder. Copy `CREDITS.md` and the `licenses` folder alongside them.
5. On Windows, open `Fernhollow.exe` and choose **Load Farm → Slot 2** to try the fair.

You can also export from a terminal in the project folder after installing the templates.

```sh
mkdir build
godot --headless --editor --import
godot --headless --export-release "Windows Desktop" build/Fernhollow.exe
```

Personal saves are stored separately in `%APPDATA%\Godot\app_userdata\Fernhollow\`. Back them up before trying a different version of the game.
