# dotfiles

Managed with [chezmoi](https://www.chezmoi.io). Holds:

- `~/.config/wezterm/`: WezTerm config (Graphite theme, keys, PowerShell prompt, tmux bindings)
- `~/.config/starship.toml`: the Starship prompt, used by WezTerm on Windows and Linux
- `~/.tmux.conf`: psmux/tmux config, which loads the WezTerm tmux bindings and plugins
- `~/.psmux/plugins/`: psmux plugin manager (ppm) and psmux-resurrect
- `Documents/PowerShell/profile.ps1`: loads the Graphite shell inside tmux/psmux panes
- `~/.gitconfig`: Git identity and defaults. A template: the GitHub CLI credential helper is added only when `gh` is installed, with its path on that machine. `chezmoi re-add` skips templates, so change it with `chezmoi edit ~/.gitconfig`

## New PC

```powershell
winget install --id twpayne.chezmoi --exact
winget install --id wez.wezterm --exact
winget install --id Microsoft.PowerShell --exact
winget install --id Git.Git --exact
winget install --id GitHub.cli --exact
winget install --id marlocarlo.psmux --exact
winget install --id Starship.Starship --exact
winget install --id eza-community.eza --exact
chezmoi init --apply https://github.com/7ahery/<repo>.git
```

## Everyday use

| Want to | Run |
| --- | --- |
| Edit a config file | `chezmoi edit ~/.config/wezterm/wezterm.lua` then `chezmoi apply` |
| Save an edit made directly in the real file | `chezmoi re-add` |
| Start tracking a new file | `chezmoi add <path>` |
| See what would change | `chezmoi diff` |
| Push changes to GitHub | `chezmoi git -- add -A`, `chezmoi git -- commit -m "msg"`, `chezmoi git -- push` |
| Get changes on another PC | `chezmoi update` |
