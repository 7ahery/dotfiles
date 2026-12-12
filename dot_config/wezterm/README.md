# Graphite WezTerm config

One config for Windows and Linux, deployed to both machines with
[chezmoi](https://www.chezmoi.io/) from your dotfiles repo. WezTerm reloads by
itself whenever the files change.

## Files

| File | What it is |
| --- | --- |
| `wezterm.lua` | The config. Windows/Linux differences are branches on `windows` near the top. |
| `preferences.lua` | Shared defaults, synced to every machine. |
| `preferences.local.lua` | This machine's overrides. Never synced (ignored by chezmoi and git); created the first time you switch theme or pick "Edit preferences for this machine". |
| `palette.lua` | The Graphite color scheme. |
| `keys.txt` | The F1 key guide, shown on both systems. |
| `Shell.ps1` | Windows prompt integration (PowerShell 7). |
| `linux/shell.sh` | Linux prompt integration (bash and zsh). |
| `tmux.conf`, `tmux-theme.template` | tmux / psmux layout and colors. `tmux-theme.conf` is generated; don't edit it. |

## Setting up a machine

Install WezTerm the way its docs recommend and chezmoi, then let chezmoi put the
files in place and open WezTerm.

Fedora:

```sh
sudo dnf copr enable wezfurlong/wezterm-nightly && sudo dnf install wezterm
sudo dnf install chezmoi tmux
chezmoi init --apply <your dotfiles repo>
```

Windows (PowerShell; also needs PowerShell 7 and psmux):

```powershell
winget install wez.wezterm twpayne.chezmoi
chezmoi init --apply <your dotfiles repo>
```

chezmoi writes `~/.config/wezterm` and `~/.tmux.conf`. On Linux it skips the
Windows-only pieces (the psmux plugins and the PowerShell profile), and the psmux
plugin block in `~/.tmux.conf` is only written on Windows.

What the config sets up by itself on first start:

- tmux / psmux: if `~/.tmux.conf` (or `~/.config/tmux/tmux.conf`) doesn't load this
  config yet, a marked `# >>> Graphite Studio` block is added to it. With chezmoi
  the block is already there, so nothing changes.
- The prompt: WezTerm tabs and new tmux panes start bash or zsh with the Graphite
  prompt and prompt marks. Your own `~/.bashrc` / `~/.zshrc` still loads first and
  isn't edited. Other shells (fish, nu) start plain.

To keep your own prompt but still get the marks, set `GRAPHITE_PROMPT=0` in your
shell's startup file. tmux started from another terminal (Konsole, SSH) gets the
Graphite prompt too, because the tmux config is shared.

## Editing and syncing

Edit the files in `~/.config/wezterm` directly; WezTerm picks up changes right away.
Then copy them into chezmoi and push:

```sh
chezmoi re-add                      # changed files that chezmoi already manages
chezmoi add ~/.config/wezterm/NEW   # a file you created
chezmoi git -- add -A
chezmoi git -- commit -m "WezTerm: what changed"
chezmoi git -- push
```

On the other machine:

```sh
chezmoi update                      # pull and apply
```

Before `chezmoi apply` or `chezmoi update`, run `chezmoi status`: a line starting
with `M` in the first column means a local edit that hasn't been re-added yet and
would be overwritten.

## Per-machine settings

Put anything that differs between machines in `preferences.local.lua`:

```lua
return {
  color_scheme = 'Tokyo Night',
  font_size = 13,
  shell = '/usr/bin/zsh',
  project_roots = { '~/code' },
}
```

## Known differences

- KDE Plasma uses Ctrl+Alt+T to open Konsole, so "new outer WezTerm tab" won't reach
  WezTerm there unless you remove that shortcut in System Settings.
- "Edit preferences" opens Notepad on Windows and `$VISUAL`, `$EDITOR` or nano in a
  new tab on Linux (or set `editor` in preferences).
