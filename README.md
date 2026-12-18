# openpath.ranma

A plugin for [ranma](https://github.com/masshirodev/ranma), the terminal tiling window manager: ctrl+click a file path or a link in a pane to open it.

## Install

With [hako](https://github.com/masshirodev/hako.ranma), in `~/.config/ranma/lua/plugins/openpath.lua`:

```lua
return { "masshirodev/openpath.ranma" }
```

Or by hand, as ranma loads any package under `pack/*/start/`:

```sh
git clone https://github.com/masshirodev/openpath.ranma ~/.config/ranma/pack/plugins/start/openpath.ranma
```

Needs: nvim and yazi (both options), `xdg-open`, and `wl-copy` (Wayland) for copying an image's content. Under WSL, `explorer.exe` (Windows interop) for opening a Windows path with Windows.

## What it does

```text
  ctrl+click         a file opens in nvim in a new pane (at its line, for
                     `src/app.rs:120:5` as compilers print them); a
                     directory in yazi; an image, a PDF or anything else
                     that is not text with xdg-open.
  ctrl+right-click   a list: nvim, its folder in yazi or with xdg-open
                     (the desktop's file manager), xdg-open, copy the
                     file's content (text as text, an image as an image you
                     can paste into a browser or a chat), copy the path.
                     On a directory: yazi, xdg-open, copy the path.
A path is taken as the pane's shell would: relative to its directory, `~`
for home. A name with spaces in it is found whole between backticks or
quotes (`doc/HR Import.zip`, "My Notes.md"), or with its spaces escaped
(`HR\ Import.zip`). Unmarked, as Claude Code draws `code` without its
backticks, the click takes the longest run of words around it, joined across
single spaces, that names something on disk, else the word under it.
Accented and other non-ASCII letters are part of a name (`Reunião`). Text
that is not an existing file or directory is left alone, so the click does
nothing there. Alt+click works the same as Ctrl+click.
The editor and the file manager open in a tiled pane, or in a float when
`openpath.open_in` says so (`openpath.float_size` percent of the workspace;
needs a ranma with `ranma.open`, and an older one opens a tile).

Over ssh, in a ranma with a ranma around it (the PC's, with this one on
the VPS), a picture, a PDF, audio or video is fetched to the machine at
the keyboard and opened there (`ranma.open_here`), since there is no screen
here: ctrl+click, and "open on this desktop" in the list. Other kinds are
not carried. Needs a ranma with `ranma.open_here` on both sides.
Any file, of any kind, can be kept instead: "download to this desktop" in
the list copies it into the Downloads folder of the machine at the
keyboard and opens that folder there (`ranma.download_here`; needs a ranma
with it on both sides, and is not offered without). On Android the file is
announced to the phone (Files, the gallery) instead of a folder opened.

On a touch screen (a phone driving, `ranma.client().mobile`) there is no
right click, so a ctrl+tap opens the list instead of acting at once:
mobile.ranma's ⇣ button latches Ctrl for the next tap (ranma with
`latch.tap`), and the list has "download to this desktop".
`openpath.touch_list` turns it off.

Under WSL, a Windows path is the Linux path it names: `C:\Users\me\a.rs:12`
(or `C:/...`, or `(12,5)` as MSVC prints a line) is `/mnt/c/Users/me/a.rs`,
under WSL's automount root, and `\\wsl$\Distro\...` or
`\\wsl.localhost\Distro\...` into this distro is `/...`. A name with spaces
(`C:\Program Files\...`) is found whole. It opens as any path does, except
that what is not text opens with Windows (explorer.exe), and the list adds
"open with Windows" (on a file), "show in Explorer" or "open in Explorer",
and "copy the Windows path" beside the Linux one. `openpath.windows_paths`
turns it off; off WSL it does nothing. linkhover.ranma shows the Linux path
in a tooltip.

A link (a URL in the text, or an OSC 8 link whose text says something else,
like a `PR #45` that points at the pull request) is taken first:
  ctrl+click         opens it with xdg-open; a file:// link is a path.
  ctrl+right-click   a list: open it, copy the address, copy the text.
A file:// link to a path not on this machine says "not found here" (on
ctrl+click, and as the list's title), since there is nothing to open.
Opening happens where ranma runs, so from a terminal that came over SSH a
ctrl+click copies the address instead and says so.

ranma's plugin API: https://github.com/masshirodev/ranma/blob/main/doc/CONFIG.md ("Hooks": click).
```

## Options

In ranma's settings panel under `openpath`, or with hako's `opts` (`{ "masshirodev/openpath.ranma", opts = { ... } }`), or `ranma.set { openpath = { ... } }`.

| Option | Default | |
| --- | --- | --- |
| `openpath.editor` | `"nvim"` | What a text file opens in; +LINE is passed when the path names a line. |
| `openpath.files` | `"yazi"` | What a directory opens in. |
| `openpath.open_in` | `"tile"` | Whether the editor and the file manager open in a tiled pane (`"tile"`) or a floating one (`"float"`). |
| `openpath.float_size` | `80` | The float's width and height, in percent of the workspace (10 to 100), when opening in a float. |
| `openpath.touch_list` | `true` | While a phone or tablet drives the screen, a ctrl+tap opens the list rather than acting, since a touch screen has no right click. |
| `openpath.windows_paths` | `true` | Under WSL, take a Windows path (`C:\...`, `\\wsl$\...`) as the Linux path it names: ctrl+click opens it, and ctrl+right-click adds open with Windows, show in Explorer and copy the Windows path. Does nothing off WSL. |

## License

MIT or Apache-2.0, as ranma.
