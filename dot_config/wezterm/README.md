# Graphite WezTerm config

One config for Windows and Linux, deployed to both machines with
[chezmoi](https://www.chezmoi.io/) from your dotfiles repo. WezTerm reloads by
itself whenever the files change.

## What you get

- **Graphite theme** in WezTerm and tmux together. Ctrl+Shift+Y switches theme for
  this machine only, and a running tmux follows the switch.
- **Prompt marks:** Ctrl+Shift+Up/Down jump between prompts; Ctrl+Shift+G copies
  the last command's output.
- **File links:** a path with a line number in output (`src/app.ts:42`) opens VS Code
  at that line when clicked.
- **Attention badges:** an amber bell on a tab when a program there rings (Claude Code
  waiting, a build finishing), with a desktop notification; a blue dot for new
  output you haven't seen.
- **Projects as workspaces:** Ctrl+Shift+O opens any folder under `project_roots` as
  its own workspace; Ctrl+Shift+S switches between them.
- **Starship prompt and eza** when installed (both optional): a two-line prompt with
  git status, command time and project versions (for PHP, Node and Python also
  the version the project asks for, from `composer.json`, `package.json`, `.nvmrc`,
  `pyproject.toml` or `.python-version`); `ls`, `ll` and `lt` with icons.
  Without them the built-in plain prompt and normal `ls` are used.
- **tmux / psmux** with matching keys, plus session save/restore and plugins on Windows.

Press **F1** for the full key guide.

## Files

| File | What it is |
| --- | --- |
| `wezterm.lua` | The config. Windows/Linux differences are branches on `windows` near the top. |
| `preferences.lua` | Shared defaults, synced to every machine. |
| `preferences.local.lua` | This machine's overrides. Never synced (ignored by chezmoi); created the first time you switch theme or pick "Edit preferences for this machine". |
| `palette.lua` | The Graphite color scheme. |
| `keys.txt` | The F1 key guide, shown on both systems. Written by hand: update it when you change a binding. |
| `Keys.ps1` | Shows `keys.txt` on Windows. Linux opens it in `less`. |
| `Shell.ps1` | Windows prompt integration (PowerShell 7). |
| `linux/shell.sh` | Linux prompt integration (bash and zsh). |
| `linux/bashrc`, `linux/zsh/` | Load your own `~/.bashrc` / `~/.zshrc`, then `shell.sh`. WezTerm and tmux start bash with `--rcfile linux/bashrc` and zsh with `ZDOTDIR=linux/zsh`. |
| `tmux.conf`, `tmux-theme.template` | tmux / psmux layout and colors. `tmux-theme.conf` is generated; don't edit it. |
| (repo root) `dot_config/starship.toml` | The Starship prompt (`~/.config/starship.toml`). Uses ANSI colors, so it follows the WezTerm theme. |
| (repo root) `.gitattributes` | Keeps shell scripts on LF line endings. bash and zsh fail on CRLF, so don't remove it. |

## Setting up a machine

Install WezTerm the way its docs recommend and chezmoi, then let chezmoi put the
files in place and open WezTerm.

Fedora:

```sh
sudo dnf copr enable wezfurlong/wezterm-nightly && sudo dnf install wezterm
sudo dnf install chezmoi tmux
# Optional, for the Starship prompt and eza (not in Fedora's own repos):
sudo dnf copr enable atim/starship && sudo dnf install starship
sudo dnf copr enable alternateved/eza && sudo dnf install eza
chezmoi init --apply <your dotfiles repo>
```

Windows (PowerShell):

```powershell
winget install wez.wezterm twpayne.chezmoi Microsoft.PowerShell marlocarlo.psmux
winget install Starship.Starship eza-community.eza   # optional: prompt and ls
chezmoi init --apply <your dotfiles repo>
```

Open a new terminal after the install so `chezmoi` and `pwsh` are on your PATH.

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
