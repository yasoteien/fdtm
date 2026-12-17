[日本語](README.md) | English

# FDTM — File & Directory Tool for macOS

<p align="center"><img src="docs/images/icon.png" alt="FDTM" width="256"></p>

<p align="center">
<b>A filer for the Mac that sends files both ways with a Pomera and an iPhone</b>
</p>

FDTM is the macOS version of [FDTP](https://github.com/yasoteien/fdtp), a filer for the Pomera DM250. It keeps the screen and the keys of FD 3.13, the filer widely used on the PC-98, and adds the mouse as on a Mac.

- A filer worked with FD's keys (copy, move, delete, rename, tree, archives ...)
- Clicks and drag and drop as in the Finder
- The book mode (from 1.20): manuscripts, Kakuyomu's backup zip and copies of `Pomera_memo` read as vertical books (with macOS's Hiragino Mincho); export to a publisher's Word document
- LocalSend: send and receive files with an iPhone, a Pomera (FDTP) or Windows; the other side can also take them with a web browser
- Text and pictures are shown in FDTM (HEIC, the iPhone's photos, with Homebrew's libheif: `brew install libheif`); PDF, Word, Excel and PowerPoint files open in the Mac's applications

The program is FDTP's own (taken in under `fdtp/` in this repository); FDTM adds only the Mac window.

## Requirements

- A Mac with Apple silicon (M1 or later)
- macOS 27 or later (the bundled libraries are built for it)

## Installing

1. Download `FDTM-<version>-macOS.zip` from [Releases](../../releases) and open it.
2. Move `FDTM.app` into the Applications folder.
3. The first time only: FDTM is not notarized by Apple (it is signed ad hoc), so macOS stops it as from an unidentified developer.
   - Right-click (Control-click) `FDTM.app`, choose Open, and press Open in the question.
   - If it still does not open: System Settings > Privacy & Security, near the bottom, "Open Anyway" beside the line about FDTM.

After that it opens with a double click.

### What macOS asks the first time

| When | The question | Press |
|---|---|---|
| Opening the Desktop, Documents, Downloads ... for the first time | "FDTM" would like to access files in your Desktop folder | Allow |
| Receiving with LocalSend or giving to browsers for the first time | Allow "fdtp-localsend" to accept incoming network connections? (with the firewall on) | Allow |

To change them later: System Settings > Privacy & Security > Files and Folders, and System Settings > Network > Firewall > Options. Sending needs no firewall permission.

## Using it

### Keys

As in FDTP and FD 3.13; `h` or `?` shows them all.

- **Option is FD's Alt** (Option+l for LocalSend ...).
- The Cmd keys are the Mac's: Cmd+N new window, Cmd+Q quit, Cmd+M minimize, Cmd+Ctrl+F full screen.
- Japanese input uses the Mac's input sources (the one-line inputs such as a new name take ASCII only).

### Mouse

| Action | What happens |
|---|---|
| Click | Selects that line (the other marks go) |
| Cmd-click | Marks or unmarks it |
| Shift-click | Marks the range from the line clicked before |
| Double click | Opens it (as Return) |
| Wheel | Moves up and down |

Directories are not marked (as in FD).

### Drag and drop

- **Out of FDTM**: drag a line to the Finder, the Desktop or another FDTM window. Dragging a marked line carries all the marked files.
- **Into FDTM**: from the Finder, the Desktop or another FDTM. Dropped on a directory's line it goes into it; anywhere else, into the window's directory.
- On the same disk it moves, onto another it copies; with Option it copies, with Cmd it moves (as in the Finder).
- For two windows side by side, open a new one with Cmd+N: it opens at the right of the screen, so you can drop onto the part of the left one that shows.

FDTM reads a folder again in about 2 seconds when another application (the Finder, LocalSend ...) changes it.

### LocalSend (Option+l)

Files go between devices on the same Wi-Fi (your home LAN, or an iPhone's Personal Hotspot) the way [LocalSend](https://localsend.org/) does: the other side is the official LocalSend app (iPhone, Android, Windows, Mac, Linux) or FDTP on a Pomera.

- **(S) Send**: the marked files (or the one under the cursor) to a device found; directories go as zip files. A PIN is asked if the other side uses one.
- **(R) Receive**: into the window's directory. Each time a new PIN is shown large; you are asked to take or refuse, with the sender's name and the size.
- **(B) Give to browsers**: the other side needs no LocalSend, only a web browser (Safari on an iPhone ...). Tell them the URL and the PIN on the screen. This is not encrypted: use it on a LAN you trust only.

Others on the same network see this Mac's name; change it with the setting `LOCALSEND_ALIAS` (empty: the computer's name).

#### With the official LocalSend app

While the official LocalSend app runs on the Mac, receiving is left to it and FDTM only sends (they would both want port 53317). If it starts while FDTM is receiving, FDTM asks which one should receive.

To have it always one way, change `LOCALSEND_OFFICIAL` in the settings (`z`) or `~/.fdtprc`:

| Value | What it does |
|---|---|
| `ask` (default) | Only sends while the official app runs; asks if it starts meanwhile |
| `fdtm` | Always receives with FDTM, without asking |
| `official` | Always leaves it to the official app, without asking |

### Settings

The settings are FDTP's `~/.fdtprc`; `z` opens the settings screen.

## Building from the source

You need the Xcode Command Line Tools and these from [Homebrew](https://brew.sh/):

```bash
brew install jpeg-turbo libpng giflib webp openssl@3
```

```bash
git clone --recursive https://github.com/yasoteien/fdtm.git
cd fdtm
make        # build/FDTM.app
make zip    # build/FDTM-<version>-macOS.zip
make check  # FDTP's tests
```

`make` copies Homebrew's libraries into `FDTM.app/Contents/Frameworks` and points the programs at them, so the app also runs on a Mac without Homebrew.

## License

FDTM is distributed under the GNU Affero General Public License v3.0 or later (AGPL-3.0-or-later); the full text is [LICENSE](LICENSE). The licenses of the bundled libraries (OpenSSL ...) are in [NOTICE.md](NOTICE.md).
