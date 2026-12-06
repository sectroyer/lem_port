# Embedding the game in another iOS app

Everything an app that embeds this game as a framework needs to know. Paths
are relative to the repository root unless they name the build folder.

## Build

Needs Xcode, CMake 3.20+ and a shared SDL3 **3.4.20** built for iOS
(tested with exactly that version, from the official release tarball
`SDL3-3.4.20.tar.gz`, SHA-256
`f3bb06f55bed9557227a700af2ea62e49497ebdf58037732a731a5fb3ef8581f`).

Building that SDL3 (skip if the embedding app already has one):

```sh
curl -LO https://github.com/libsdl-org/SDL/releases/download/release-3.4.20/SDL3-3.4.20.tar.gz
tar xzf SDL3-3.4.20.tar.gz
cmake -S SDL3-3.4.20 -B sdl-fw-build -G Xcode -DCMAKE_SYSTEM_NAME=iOS \
  -DCMAKE_OSX_DEPLOYMENT_TARGET=12.0 -DCMAKE_OSX_ARCHITECTURES=arm64 \
  -DSDL_SHARED=ON -DSDL_STATIC=OFF -DSDL_FRAMEWORK=ON -DSDL_TEST_LIBRARY=OFF \
  -DCMAKE_INSTALL_PREFIX=$PWD/sdl-ios-framework
cmake --build sdl-fw-build --config Release --target install -- -sdk iphoneos CODE_SIGNING_ALLOWED=NO
# SDL installs the framework's CMake config apart from the files it loads:
F=sdl-ios-framework/SDL3.framework
cp $F/Versions/A/Resources/CMake/SDL3Config*.cmake $F/Resources/CMake/
```

The game, from the repository root (`SDL3_DIR` = the folder that now holds
`SDL3Config.cmake` and `SDL3sharedTargets.cmake`):

```sh
cmake -S . -B build-ios-fw -G Xcode -DCMAKE_SYSTEM_NAME=iOS \
  -DCMAKE_OSX_DEPLOYMENT_TARGET=12.0 -DCMAKE_OSX_ARCHITECTURES=arm64 \
  -DLEM_IOS_FRAMEWORK=ON \
  -DSDL3_DIR=/path/to/sdl-ios-framework/SDL3.framework/Resources/CMake
cmake --build build-ios-fw --config Release -- -sdk iphoneos
```

Result: `build-ios-fw/Release-iphoneos/lem_port.framework` (unsigned; the
embedding app signs it when copying it in). No team id is needed.

## Framework

- File name: `lem_port.framework`, binary `lem_port.framework/lem_port`,
  install name `@rpath/lem_port.framework/lem_port`.
- Bundle id: `io.github.sectroyer.lemport.framework`.
- Links `@rpath/SDL3.framework/SDL3`; contains no SDL code.
- `nm -gU build-ios-fw/Release-iphoneos/lem_port.framework/lem_port` must
  show exactly (addresses differ):

  ```
  T _SDL_AppEvent
  T _SDL_AppInit
  T _SDL_AppIterate
  T _SDL_AppQuit
  ```

  The list is `ios/framework.exports`.

## Files inside the app bundle

none. The game reads nothing from its bundle; everything it reads is the
user's game data (next section).

## Game data the user supplies

The data files of the user's own copy of the original DOS version of the
game (VGA version). They can't be shipped.

- Required (26 files, about 405 KB): `main.dat`, `level000.dat` …
  `level009.dat`, `ground0o.dat` … `ground4o.dat`, `vgagr0.dat` …
  `vgagr4.dat`, `vgaspec0.dat` … `vgaspec3.dat`, `oddtable.dat`.
- Optional: `adlib.dat` (13 KB). Without it the game is silent (no music, no
  sound effects).
- Any other files of the original installation (`.exe`, CGA files, …) may be
  copied too; they are ignored.
- Where: directly in `--documents <dir>` or in any direct subfolder of it
  (e.g. `<dir>/Lemmings/`). The first folder holding all required files is
  used.
- Names: any letter case (`MAIN.DAT`, `main.dat`, `Main.Dat`).
- Missing: the screen shows "Copy the DOS Lemmings data files (main.dat,
  level000.dat, ...) into the documents folder:" and the folder's last name.
  The folder is checked about once a second and the game starts as soon as
  all required files are there (a half-finished copy is not used); no
  restart needed. A damaged file shows an error message box naming the
  problem, and the game then ends with `SDL_APP_FAILURE` (no crash).
- No tool is needed; the files are used as they are.

## Files the game writes

All directly in `--documents <dir>` (the folder is created if missing):

| File | Contents | Kind |
|---|---|---|
| `config.txt` | settings (music, sound effects, window scale) and the last chosen rating and level | user data (small; losing it only resets settings and the start level) |
| `last.lrp` | replay of the last level played (text) | can be regenerated (rewritten after every level) |

Progress in the game itself is the original access codes, which the player
notes; nothing else is stored. `config.txt` also holds a `data=` line with the
data folder's full path; with `--documents` it is ignored and the folder is
searched again at each start, so the files stay valid when the app's
container path changes.

## Icon

- `res/icon.png`: 1024×1024, rounded corners with transparency (desktop
  style).
- Opaque square 1024×1024 for iOS:
  `python3 tools/make_icon.py icon-1024.png --square` (writes the file
  given; needs Python 3, no extra modules).
- Ready-made iOS sizes in `res/ios/AppIcon*.png`, largest
  `res/ios/AppIcon83.5x83.5@2x.png` (167×167).

## Info.plist keys

| Key | Value | Why |
|---|---|---|
| `UISupportedInterfaceOrientations` (and `~ipad`) | `UIInterfaceOrientationLandscapeLeft`, `UIInterfaceOrientationLandscapeRight` | the game is landscape only; it also sets `SDL_HINT_ORIENTATIONS` to `LandscapeLeft LandscapeRight` |
| `UIRequiresFullScreen` | `true` | full-screen game, no split view |
| `UIStatusBarHidden` | `true` | no status bar over the game |
| `UIViewControllerBasedStatusBarAppearance` | `false` | so the status bar stays hidden |
| `UIFileSharingEnabled` | `true` | the user copies the game data in with Finder |
| `LSSupportsOpeningDocumentsInPlace` | `true` | the same with the Files app |

No document types, no permission texts (no network, microphone, camera).

## Run-time requirements

- iOS 12.0 or newer, arm64. The same code as the standalone app, which is
  tested on an iPad mini 2 (iOS 12.5.8, 1 GB RAM) and an iPhone 15
  (iOS 27.2.1). The framework build itself is checked as described here but
  was not yet run inside an embedding app on a device.
- Memory: about 90 MB resident (measured on the desktop).
- Calls `SDL_Init(SDL_INIT_VIDEO | SDL_INIT_AUDIO)` itself in `SDL_AppInit`;
  works when the host used SDL and called `SDL_Quit()` before.
- Sets hints that stay set after it ends: `SDL_HINT_AUDIO_CATEGORY` =
  `AVAudioSessionCategorySoloAmbient` (other apps' music pauses while the
  game runs, the silent switch mutes it) and `SDL_HINT_ORIENTATIONS`.
- Audio session: when the app goes to the background the game closes its
  audio device and calls `AVAudioSession setActive:NO` with
  `NotifyOthersOnDeactivation` (so other apps' music can resume); on return
  it calls `setActive:YES` and reopens the device.
- Opens a full-screen high-DPI window and renders with vsync.
- Touch only; no hardware keyboard needed. Entering an access code opens the
  on-screen keyboard through SDL text input.
- Ends with `SDL_APP_SUCCESS` from the main menu (Esc, or the exit sign:
  lower row, left); with `SDL_APP_FAILURE` only after the error message for a
  damaged data file. Never calls `exit()`.
- Starting it a second time in the same process works (checked: two runs in
  one process, each after `SDL_Init`/`SDL_Quit` by the host). The documents
  folder is taken again from each start's `argv`.
- Arguments it understands besides `--documents <dir>`: none are needed.

## Checking it works

1. Start the game with `--documents <empty folder>`: the "Copy the DOS
   Lemmings data files" screen shows.
2. Copy the data files into that folder (or a subfolder): within a second the
   main menu shows and music plays.
3. Tap the play sign (upper row, left), tap the level preview: level 1 of
   FUN starts. Tap a skill in the panel (a click sounds), then tap a lemming:
   it changes action and the assign sound plays.
4. Three-finger tap ends the level; a two-finger tap on the result screen
   goes back to the menu. Tap the sound sign (upper row, third) twice to get
   silence (music + effects → effects only → silence), then tap the exit
   sign (lower row, left): the game ends.
5. Start the game again with the same folder: the sound sign shows silence;
   `config.txt` and `last.lrp` are in the folder.
