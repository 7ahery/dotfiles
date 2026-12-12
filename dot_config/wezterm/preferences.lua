-- Shared defaults for every machine. This file is tracked in git.
-- To change something on one machine only, put it in preferences.local.lua
-- (untracked), for example:  return { font_size = 13, shell = '/usr/bin/zsh' }
-- The theme picker (Ctrl+Shift+Y) saves your choice there too.
return {
  font = 'JetBrains Mono', -- bundled with WezTerm; icons come from its bundled Nerd Font symbols
  font_size = 11.5,
  line_height = 1.10,
  initial_cols = 120, -- Windows Terminal's default window size: 120 columns by 30 rows
  initial_rows = 30,
  color_scheme = 'Catppuccin Mocha', -- any name from WezTerm's scheme list also works
  accent = nil, -- e.g. '#99BEE6' to override the accent of any theme; Graphite's colors live in palette.lua
  opacity = 1.0,
  scroll_bar = true, -- false hides the scroll bar on the right
  renderer = 'WebGpu', -- 'OpenGL' if the window ever fails to draw
  project_roots = { '~/Desktop' }, -- folders whose subfolders the project switcher lists
  default_wsl = nil, -- Windows only: a WSL distro name to open instead of PowerShell
  shell = nil, -- nil picks per system: PowerShell 7 on Windows, $SHELL on Linux
  editor = nil, -- Linux only: editor for "Edit preferences"; nil uses $VISUAL, $EDITOR or nano
}
