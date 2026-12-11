# KeeperFX — macOS fork

Unofficial fork of [KeeperFX](https://github.com/dkfans/keeperfx), the
open-source Dungeon Keeper remake, with a native macOS build for Apple Silicon
and Intel Macs. Not affiliated with or endorsed by the KeeperFX team; no
support. Releases are Developer ID signed and notarised by Apple. The fork ends
when upstream ships an official macOS build. For the game itself, and on Windows/Linux, use
**https://github.com/dkfans/keeperfx**.

## Download (Apple Silicon and Intel, macOS 11 or later)

Self-contained **`KeeperFX.app`** (currently `macos-v1.6.0`, tags `macos-v*`):
**https://github.com/matthewdeaves/keeperfx/releases/latest**

For a first install, download **`KeeperFX.dmg`** from that page: it has the game,
KeeperFX's own data, and a helper app that adds your own Dungeon Keeper files
(from GOG, EA, Steam or the CD; they can't be shipped). Drag the `KeeperFX`
folder to Applications, open `Add Dungeon Keeper Files`, choose your Dungeon
Keeper folder, then open `KeeperFX.app`. `READ ME FIRST.txt` on the disk image
says the same. Already have a KeeperFX folder? Use `KeeperFX.app.zip` and
`KeeperFX-data-update.zip` instead (see below). Folder-layout notes are under
[macOS: running](#macos-running); or [build it yourself](#macos-build-from-source).

**macos-v1.6.0** is the same engine as `macos-v1.5.2`, now one universal app
(Apple Silicon + Intel) for macOS 11 and later, Developer ID signed and notarised
by Apple, so it opens without any Terminal command or "Open Anyway" step. Every
library is built from source and linked statically; the Dungeon Keeper files
helper is now a small app instead of a Terminal script.

**macos-v1.5.2 was rebased onto upstream `dkfans/keeperfx` as of 2026-10-23**
(`cb7fc54fa`, 130 commits since the previous release): multiplayer spectators and
client-side prediction, replay rewind (hold backspace), and many gameplay and
OpenGL fixes. **Saves made by older builds will not load** (upstream's save
format change, dkfans/keeperfx#5424); start new games or finish old ones on
`macos-v1.4.10`.

**The KeeperFX data must match too.** The 1.4.0 release data is too old for this
engine (e.g. the main menu's first button shows no text). Each release here
includes `KeeperFX-data-update.zip`, built from the same engine source: unzip it over
your KeeperFX folder. Your own Dungeon Keeper files and `keeperfx.cfg` are not
touched.

## Changes in this fork

What this fork adds on top of upstream `dkfans/keeperfx`:

### macOS: Apple Silicon and Intel
- **Native arm64 build** (`macos.mk`), plus a self-contained, self-locating `KeeperFX.app` that bundles
  its dylibs and its own config defaults (so it still works dropped next to an
  older KeeperFX data install).
- **arm64 correctness fixes** — unaligned-access (SIGBUS) crashes in the
  isometric render, sprite/pixel draw, computer-player gold scan, and the
  named-field config framework; in-memory-only packed structs unpacked for
  natural alignment. x86 behaviour is unchanged.
- **Safety fixes** — bounds-check the RNC decompressor and the script
  command-name lookup; guard the power-hand path against a bad dungeon pointer or
  out-of-range creature model.
- **Thought bubbles** — creature states flagged both to show a thought bubble
  and as sneaky now show it (a one-byte flag was read as two bytes).
- **OpenGL renderer by default on macOS** — fixes a render-thread deadlock and a
  black window, so upstream's OpenGL renderer works on Apple Silicon, and makes it
  the default. `RENDERER=SOFTWARE` in `keeperfx.cfg` selects the software
  renderer. If OpenGL fails to start, the game falls back to software.
- **Text rendering, three fixes for the same underlying cost** (an upstream bug,
  also fixed here): word-wrapped text with no alignment set (notably the
  scrolling tooltip box) re-emitted the whole string from the start at every
  word-wrap point; glyphs fully outside the current clip rect were still laid
  out; and every glyph was its own GPU draw call. Text now batches into one
  draw call per run. Measured on an Apple Silicon Mac: a scrolling tooltip that
  dropped rendering to 4 FPS now holds a steady 58-60.

- **Replay rewind** uses a Mach-O section (`__DATA,kfx_rwd`) for its rewindable
  state on macOS, since upstream's version relies on ELF linker symbols.
- `macos.mk` now globs `src/` the way upstream's CMake does instead of keeping
  a hand-written source list, so upstream adding or moving files no longer
  breaks the macOS build.

### User-data locations
- Saves, settings, high scores, netplay config and screenshots now write to the
  proper per-user location instead of the game folder, so the install can be
  read-only and replacing the app never touches your saves. Existing saves are
  migrated once (copied, never moved).
  - **macOS:** `~/Library/Application Support/KeeperFX`
  - **Linux:** `$XDG_DATA_HOME/keeperfx` (default `~/.local/share/keeperfx`)
  - **Windows:** `%APPDATA%\KeeperFX`
- On macOS, screenshots go to Application Support, not `~/Pictures`, so there is
  no privacy prompt. See
  [`docs/adr/0001-macos-userdata-locations.md`](docs/adr/0001-macos-userdata-locations.md).

### Packaging & CI
- Optional starter `keeperfx.cfg` shipped with the macOS download: upstream's
  defaults with a calmer GUI flash rate (5 vs upstream's 1). Only used if the
  game folder has none.
- CI builds and checks the macOS, Windows and Linux builds on every push to
  master.

## Requirements

Like every KeeperFX build, this needs a game folder containing the KeeperFX data
**plus the original Dungeon Keeper files** (from an old CD, or the digital
editions on [GOG](https://www.gog.com/game/dungeon_keeper) /
[EA](https://www.ea.com/games/dungeon-keeper/dungeon-keeper) /
[Steam](https://store.steampowered.com/app/1996630/Dungeon_Keeper_Gold/)) listed
in [`docs/files_required_from_original_dk.txt`](docs/files_required_from_original_dk.txt).

The app needs **macOS 11 or later** on an Apple Silicon or Intel Mac. Tested on
a MacBook Air (M5, macOS 26 and 27) with **Dungeon Keeper Gold** from GOG; the
Intel version so far only under Rosetta on that Mac.

## macOS: build from source

```sh
brew install pkg-config sdl3 sdl3_image sdl3_mixer ffmpeg luajit \
    openal-soft libspng minizip miniupnpc libnatpmp zlib curl dylibbundler
./tools/build_macos_deps.sh                 # one-time: builds astronomy/centijson/enet6
make -f macos.mk -j"$(sysctl -n hw.ncpu)"   # -> bin/keeperfx (arm64 Mach-O)
```

The full write-up is in [`docs/MACOS_ARM64_PORT.md`](docs/MACOS_ARM64_PORT.md).

### Universal release build (arm64 + x86_64, macOS 11+)

```sh
brew install cmake pkg-config dylibbundler          # build tools only
tools/build_macos_universal_deps.sh                 # every library, universal + static
CFLAGS="-O3 -arch arm64 -arch x86_64 -mmacosx-version-min=11.0" ./tools/build_macos_deps.sh
make -f macos.mk UNIVERSAL=1 -j"$(sysctl -n hw.ncpu)"
APP_VERSION=1.6.0 ./tools/make_macos_app.sh          # version = the macos-v* tag
tools/make_macos_dmg.sh --stage dist/KeeperFX.app <KeeperFX data> dist/keeperfx.cfg dist/KeeperFX-stage
# sign + notarise the two apps in dist/KeeperFX-stage (hardened runtime;
# KeeperFX.app with tools/macos_dmg/keeperfx.entitlements), then:
tools/make_macos_dmg.sh --from-stage dist/KeeperFX-stage dist/KeeperFX.dmg
```

## macOS: package a self-contained `KeeperFX.app`

```sh
tools/make_macos_app.sh          # -> dist/KeeperFX.app
```

This bundles the engine's libraries (via `dylibbundler`; a `UNIVERSAL=1` build
has none to bundle) and ad-hoc signs it, so the `.app` runs with **no Homebrew
installed**. Releases are then Developer ID signed and notarised.

## macOS: running

`KeeperFX.app` is a *drop-in* engine: on startup it locates itself and changes
the working directory to the folder containing the `.app`, so it finds the game
data next to it. The layout is:

```
YourKeeperFX/            <- any folder (including Desktop/Documents)
├── KeeperFX.app         <- drop the app in here, next to the data
├── data/  sound/  ldata/  fxdata/  creatrs/  campgns/  levels/  music/  ...
└── keeperfx.cfg
```

Double-click `KeeperFX.app`. On first launch:

- macOS asks once whether to open an app downloaded from the internet; click
  **Open**. Releases are notarised, so there is no other step.
- If the folder is privacy-protected (Desktop, Documents, Downloads), macOS asks
  to let KeeperFX access files there — click **Allow**.

GOG's *Dungeon Keeper Gold* app has the original files uncompressed at
`Contents/Resources/game/{DATA,SOUND}/` (soundtrack `keeper0*.ogg` in its game
root); copy them in with lowercase names.

## Windows / Linux

**Use the official project: https://github.com/dkfans/keeperfx.** CI still
builds Windows and Linux here (with CMake, as upstream does), but there's no
reason to use this fork on those platforms.

## License

GNU General Public License v2.0, same as upstream — see [LICENSE](LICENSE).
