local w = require 'wezterm'
local a = w.action
local nf = w.nerdfonts
local root = w.config_dir
local windows = w.target_triple:find('windows') ~= nil
local home = (w.home_dir:gsub('\\','/'))
local cfg = w.config_builder()

-- Preferences: preferences.lua holds the shared defaults (tracked in git) and
-- preferences.local.lua overrides them on this machine (untracked). A broken file
-- is logged and skipped instead of dropping WezTerm back to its stock config.
local local_prefs = root..'/preferences.local.lua'
local function exists(path) local f = io.open(path,'rb'); if f then f:close(); return true end; return false end
local function load_prefs(path)
  local ok, result = pcall(dofile, path)
  if ok and type(result) == 'table' then return result end
  w.log_error('Skipping '..path..': '..tostring(result)); return {}
end
local p = load_prefs(root..'/preferences.lua')
if exists(local_prefs) then for k,v in pairs(load_prefs(local_prefs)) do p[k] = v end end
for _,file in ipairs{'preferences.lua','preferences.local.lua','palette.lua','tmux-theme.template'} do
  if exists(root..'/'..file) then w.add_to_config_reload_watch_list(root..'/'..file) end
end

-- Color schemes. Graphite is defined in palette.lua and registered by name; the
-- others ship with WezTerm. preferences.color_scheme picks one.
local graphite = dofile(root .. '/palette.lua')
cfg.color_schemes = {Graphite = {
  foreground=graphite.fg,background=graphite.bg,cursor_bg=graphite.mint,cursor_fg=graphite.bg,cursor_border=graphite.mint,
  selection_bg=graphite.selection,selection_fg=graphite.selection_fg,
  ansi={graphite.edge,graphite.coral,graphite.mint,graphite.amber,graphite.blue,graphite.violet,graphite.cyan,graphite.white},
  brights={graphite.bright_black,graphite.bright_coral,graphite.bright_mint,graphite.bright_amber,graphite.bright_blue,graphite.bright_violet,graphite.bright_cyan,graphite.bright_white},
}}
local themes = {'Graphite','Catppuccin Mocha','Tokyo Night','rose-pine','Kanagawa (Gogh)',
  'GruvboxDark','Dracula (Official)','nord','OneDark (base16)','Everforest Dark (Gogh)'}
cfg.color_scheme = p.color_scheme or 'Graphite'

-- The tab bar, title bar and tmux need a few extra shades. Graphite defines them in
-- palette.lua; for other schemes they are taken from the scheme's own colors.
local function shades(name)
  if name == 'Graphite' then return graphite end
  local s = w.color.get_builtin_schemes()[name]; if not s then return graphite end
  -- mix(x, y, t): t of the way from color x toward color y.
  local function mix(x, y, t)
    local function rgb(color) local hex = tostring(w.color.parse(color)):sub(2,7); return tonumber(hex:sub(1,2),16), tonumber(hex:sub(3,4),16), tonumber(hex:sub(5,6),16) end
    local r1,g1,b1 = rgb(x); local r2,g2,b2 = rgb(y)
    return string.format('#%02X%02X%02X', math.floor(r1+(r2-r1)*t+0.5), math.floor(g1+(g2-g1)*t+0.5), math.floor(b1+(b2-b1)*t+0.5))
  end
  local bg, fg, ansi, brights = s.background, s.foreground, s.ansi, s.brights
  return {
    rail=mix(bg,'#000000',0.25), bg=bg, surface=mix(bg,fg,0.06), hover=mix(bg,fg,0.12), edge=mix(bg,fg,0.18),
    fg=fg, muted=mix(fg,bg,0.3), dim=brights[1],
    mint=ansi[3], mint_dim=mix(ansi[3],bg,0.3), mint_tint=mix(bg,ansi[3],0.15),
    blue=ansi[5], coral=ansi[2], amber=ansi[4], violet=ansi[6], cyan=ansi[7], white=ansi[8],
    selection=s.selection_bg or mix(bg,fg,0.2), selection_fg=s.selection_fg or fg,
  }
end
local c = shades(cfg.color_scheme)
if p.accent then c.mint = p.accent end

-- tmux cannot read WezTerm's colors, so fill {{name}} placeholders in the template
-- and write tmux-theme.conf, which tmux.conf sources. When the colors change, a
-- running tmux server is told to reload so it follows a theme switch.
-- The shell each tab starts, wrapped so it loads this repo's prompt integration:
-- Shell.ps1 on Windows; linux/bashrc or linux/zsh (through ZDOTDIR) on Linux.
-- Other shells (fish, nu) start plain.
local shell_path = p.shell or (windows and 'C:/Program Files/PowerShell/7/pwsh.exe' or os.getenv('SHELL') or '/bin/bash')
local shell_name = shell_path:gsub('\\','/'):match('([^/]+)$'):gsub('%.exe$','')
local env = {COLORTERM='truecolor', GRAPHITE_ROOT=root}
local shell
if windows then shell = {shell_path,'-NoLogo','-NoExit','-File',root..'/Shell.ps1'}
elseif shell_name == 'bash' then shell = {shell_path,'--rcfile',root..'/linux/bashrc','-i'}
elseif shell_name == 'zsh' then
  shell = {shell_path,'-i'}
  env.GRAPHITE_ZDOTDIR = os.getenv('ZDOTDIR') or home
  env.ZDOTDIR = root..'/linux/zsh'
else shell = {shell_path,'-l'} end

-- tmux / psmux reads ~/.tmux.conf (on Linux, ~/.config/tmux/tmux.conf when that is
-- the one you have). A marked block there loads this repo's tmux.conf; it is added
-- once if missing and nothing else in the file is touched.
local tmux_bin = windows and 'psmux' or 'tmux'
local function tmux_user_conf()
  local dot = home..'/.tmux.conf'
  if windows or exists(dot) then return dot end
  local xdg = (os.getenv('XDG_CONFIG_HOME') or home..'/.config')..'/tmux/tmux.conf'
  return exists(xdg) and xdg or dot
end
local tmux_conf = tmux_user_conf()
do
  local f = io.open(tmux_conf,'rb'); local text = f and f:read('a') or ''; if f then f:close() end
  if not text:find('Graphite Studio',1,true) then
    local out = io.open(tmux_conf,'ab')
    if out then
      out:write((text ~= '' and not text:match('\n$')) and '\n' or '',
        "# >>> Graphite Studio\nsource-file '"..root:gsub('\\','/').."/tmux.conf'\n# <<< Graphite Studio\n")
      out:close()
    end
  end
end

-- Settings tmux.conf cannot share between systems go into the generated theme file.
-- On Linux, new tmux panes start bash or zsh with the Graphite prompt, just like tabs.
local function tmux_system_lines()
  -- psmux draws pane-border-format as raw text, so Windows goes without pane labels.
  if windows then return "set -g default-shell '"..shell_path.."'\nset -g cursor-blink off\nset -g pane-border-status off\n" end
  local q = function(s) return '"'..s..'"' end
  local command
  if shell_name == 'bash' then
    command = 'exec env GRAPHITE_ROOT='..q(root)..' '..q(shell_path)..' --rcfile '..q(root..'/linux/bashrc')..' -i'
  elseif shell_name == 'zsh' then
    command = 'exec env GRAPHITE_ROOT='..q(root)..' GRAPHITE_ZDOTDIR='..q(env.GRAPHITE_ZDOTDIR)..' ZDOTDIR='..q(env.ZDOTDIR)..' '..q(shell_path)..' -i'
  end
  return command and ("set -g default-command '"..command.."'\n") or ''
end

local function write_tmux_theme()
  local template = io.open(root..'/tmux-theme.template','rb'); if not template then return end
  local text = template:read('a'):gsub('{{([%w_]+)}}',c); template:close()
  text = text..tmux_system_lines()
  local path = root..'/tmux-theme.conf'
  local current = io.open(path,'rb'); local old = current and current:read('a'); if current then current:close() end
  if old ~= text then
    local out = io.open(path,'wb'); if out then out:write(text); out:close() end
    if old then pcall(w.background_child_process,{tmux_bin,'source-file',tmux_conf}) end
  end
end
write_tmux_theme()

cfg.default_prog = shell
cfg.default_domain = (windows and p.default_wsl) and ('WSL:'..p.default_wsl) or 'local'
cfg.default_cwd = w.home_dir
cfg.term = 'xterm-256color'
cfg.set_environment_variables = env
cfg.front_end = p.renderer or 'WebGpu'
cfg.font = w.font_with_fallback(windows and {p.font,'Symbols Nerd Font Mono','Cascadia Code','Segoe UI Symbol'}
  or {p.font,'Symbols Nerd Font Mono','Noto Color Emoji'})
cfg.font_size = p.font_size
cfg.line_height = p.line_height
cfg.initial_cols = p.initial_cols
cfg.initial_rows = p.initial_rows
cfg.window_background_opacity = p.opacity
cfg.window_decorations = 'INTEGRATED_BUTTONS|RESIZE'
cfg.integrated_title_button_style = 'Windows'
cfg.window_padding = {left=16,right=16,top=12,bottom=10}
cfg.window_frame = {
  font=windows and w.font('Segoe UI',{weight='DemiBold'}) or w.font('Roboto',{weight='Bold'}),font_size=10.5, -- WezTerm bundles Roboto
  active_titlebar_bg=c.rail,inactive_titlebar_bg=c.rail,active_titlebar_fg=c.fg,inactive_titlebar_fg=c.dim,
  button_bg=c.rail,button_fg=c.muted,button_hover_bg=c.hover,button_hover_fg=c.fg,
}
cfg.colors = {
  split=c.edge,scrollbar_thumb=c.edge,
  tab_bar={background=c.rail,inactive_tab_edge=c.rail,
    active_tab={bg_color=c.surface,fg_color=c.fg,intensity='Bold'},
    inactive_tab={bg_color=c.rail,fg_color=c.dim},inactive_tab_hover={bg_color=c.hover,fg_color=c.fg},
    new_tab={bg_color=c.rail,fg_color=c.mint},new_tab_hover={bg_color=c.hover,fg_color=c.fg}},
}
if p.accent then cfg.colors.cursor_bg=p.accent; cfg.colors.cursor_border=p.accent end
cfg.use_fancy_tab_bar = true
cfg.hide_tab_bar_if_only_one_tab = false
cfg.show_tab_index_in_tab_bar = false
cfg.tab_max_width = 32
cfg.default_cursor_style = 'SteadyBar'
cfg.cursor_thickness = 2
cfg.inactive_pane_hsb = {saturation=0.92,brightness=0.90}
cfg.adjust_window_size_when_changing_font_size = false
cfg.scrollback_lines = 20000
cfg.audible_bell = 'Disabled'
cfg.status_update_interval = 1500
cfg.command_palette_bg_color = c.surface
cfg.command_palette_fg_color = c.fg
cfg.command_palette_font_size = 11
cfg.command_palette_rows = 14
cfg.pane_select_bg_color = c.surface
cfg.pane_select_fg_color = c.mint
cfg.launch_menu = windows
  and {{label='PowerShell 7',args=shell},{label='Git Bash',args={'C:/Program Files/Git/bin/bash.exe','-l'}}}
  or (shell[2] == '-l' and {{label=shell_name,args=shell}}
    or {{label=shell_name..' (Graphite prompt)',args=shell},{label=shell_name..' (login shell)',args={shell_path,'-l'}}})
cfg.enable_scroll_bar = p.scroll_bar ~= false

-- Paths with a line number in program output (src/app.ts:42, C:\x\y.lua:10:5) become
-- links that open VS Code at that line. Web links keep WezTerm's default rules.
local code_exts = 'lua|ps1|psm1|psd1|py|js|jsx|mjs|cjs|ts|tsx|mts|rs|go|c|h|cc|cpp|hpp|cs|fs|java|kt|rb|php|md|json|jsonc|toml|ya?ml|html|css|scss|sh|bash|vue|svelte|swift|sql|txt|xml|conf'
cfg.hyperlink_rules = w.default_hyperlink_rules()
table.insert(cfg.hyperlink_rules,{
  regex=[[(?:^|[\s"'`(\[<])((?:[A-Za-z]:)?[\w.~\-\\/]*[\w\-]\.(?:]]..code_exts..[[):\d+(?::\d+)?)]],
  format='editor:$1', highlight=1})

local function base(value) return tostring(value or ''):gsub('\\','/'):gsub('/$',''):match('([^/]+)$') or '' end
local function safe(value) return tostring(value or ''):gsub('[%c]','') end
local function is_mux(pane)
  local process = base(pane:get_foreground_process_name()):lower()
  return process:find('tmux',1,true) or process:find('psmux',1,true) or pane:get_user_vars().GRAPHITE_MUX == '1'
end
local function dispatch(native, mux_sequence)
  return w.action_callback(function(window,pane)
    window:perform_action(is_mux(pane) and a.SendString('\x02'..mux_sequence) or native,pane)
  end)
end

-- Projects: every folder directly inside preferences.project_roots. Picking one
-- switches to a workspace named after it, creating it in that folder the first time.
local function projects()
  local list = {}
  for _,dir in ipairs(p.project_roots or {}) do
    for _,path in ipairs(w.glob((dir:gsub('^~',(w.home_dir:gsub('\\','/'))))..'/*')) do
      if pcall(w.read_dir,path) then table.insert(list,{id=path,label=base(path)}) end
    end
  end
  table.sort(list,function(x,y) return x.label:lower() < y.label:lower() end)
  return list
end
local open_project = w.action_callback(function(window,pane)
  window:perform_action(a.InputSelector{title='Open project',fuzzy=true,fuzzy_description='Project: ',choices=projects(),
    action=w.action_callback(function(win,active,id,label)
      if id then win:perform_action(a.SwitchToWorkspace{name=label,spawn={cwd=id}},active) end
    end)},pane)
end)
local switch_workspace = a.ShowLauncherArgs{flags='FUZZY|WORKSPACES',title='Workspaces'}

-- The folder the shell last reported through OSC 7, as a plain C:/... path.
local function pane_cwd(pane)
  local cwd = pane:get_current_working_dir(); if not cwd then return nil end
  local path
  if type(cwd) == 'userdata' then path = cwd.file_path
  else path = tostring(cwd):gsub('^file://[^/]*',''):gsub('%%(%x%x)',function(h) return string.char(tonumber(h,16)) end) end
  return (path:gsub('\\','/'):gsub('^/(%a:)','%1'):gsub('/$',''))
end
w.on('open-uri',function(window,pane,uri)
  local target = uri:match('^editor:(.+)$'); if not target then return end
  local file,line,col = target:match('^(.-):(%d+):?(%d*)$'); if not file then return false end
  file = file:gsub('\\','/'):gsub('^~',(w.home_dir:gsub('\\','/')))
  if not file:match('^%a:/') and not file:match('^/') then
    local cwd = pane_cwd(pane); if cwd then file = cwd..'/'..file:gsub('^%./','') end
  end
  local handle = io.open(file,'rb')
  if not handle then window:toast_notification('WezTerm','File not found: '..file,nil,3000); return false end
  handle:close()
  w.open_with('vscode://file/'..file:gsub(' ','%%20')..':'..line..':'..(col ~= '' and col or '1'))
  return false
end)

-- OSC 133 prompt marks from Shell.ps1: copy the output of the most recent command.
-- Reads whole rows by region: get_text_from_semantic_zone in WezTerm 20240203 drops
-- a zone's last row.
local copy_last_output = w.action_callback(function(window,pane)
  local zones = pane:get_semantic_zones('Output')
  for i = #zones,1,-1 do
    local z = zones[i]
    local text = pane:get_text_from_region(z.start_x,z.start_y,0,z.end_y+1)
    if text and text:match('%S') then window:copy_to_clipboard((text:gsub('%s+$',''))); return end
  end
  window:toast_notification('WezTerm','No command output to copy in this pane',nil,2500)
end)

-- Attention: a bell from a pane you are not looking at (Claude Code waiting for you,
-- a finished build) flags its tab and shows a Windows notification. The flag clears
-- when you switch to that tab. Flags live in wezterm.GLOBAL so they survive reloads.
local function flag_key(pane_id) return 'graphite_bell_'..tostring(pane_id) end
w.on('bell',function(window,pane)
  local tab, active = pane:tab(), window:active_tab()
  local looking = window:is_focused() and tab and active and tab:tab_id() == active:tab_id()
  if looking then return end
  w.GLOBAL[flag_key(pane:pane_id())] = true
  window:toast_notification('WezTerm',safe(pane:get_title())..' needs attention',nil,5000)
end)

-- preferences.local.lua is created on first use, so a fresh clone needs no setup.
local local_template = "-- This machine only (not in git). Anything here overrides preferences.lua.\nreturn {\n}\n"
local function ensure_local_prefs()
  if exists(local_prefs) then return true end
  local out = io.open(local_prefs,'wb'); if not out then return false end
  out:write(local_template); out:close(); return true
end

-- Theme picker: saves the choice as color_scheme in preferences.local.lua, so
-- switching themes never shows up as a change in git.
local switch_theme = w.action_callback(function(window,pane)
  local choices = {}
  for _,name in ipairs(themes) do table.insert(choices,{id=name,label=(name==cfg.color_scheme and '* ' or '  ')..name}) end
  window:perform_action(a.InputSelector{title='Theme',fuzzy=true,fuzzy_description='Theme: ',choices=choices,
    action=w.action_callback(function(win,active,id)
      if not id or not ensure_local_prefs() then return end
      local file = io.open(local_prefs,'rb'); if not file then return end
      local text = file:read('a'); file:close()
      local updated, found = text:gsub("(color_scheme%s*=%s*)'[^']*'", function(prefix) return prefix.."'"..id.."'" end, 1)
      if found == 0 then
        updated, found = text:gsub('return%s*{', function(head) return head.."\n  color_scheme = '"..id.."'," end, 1)
      end
      if found == 0 then w.log_error('Theme not saved: no "return {" in '..local_prefs); return end
      local out = io.open(local_prefs,'wb'); if out then out:write(updated); out:close() end
      -- A newly created file is not watched yet, so reload explicitly.
      win:perform_action(a.ReloadConfiguration,active)
    end)},pane)
end)

-- The key guide lives in keys.txt for both systems.
local keys = windows
  and a.SpawnCommandInNewTab{domain={DomainName='local'},args={shell_path,'-NoLogo','-NoExit','-File',root..'/Keys.ps1'}}
  or a.SpawnCommandInNewTab{domain={DomainName='local'},args={'less','-R',root..'/keys.txt'}}
-- Edit a config file: Notepad on Windows; $VISUAL, $EDITOR or nano in a new tab on Linux.
local function editor_args(path)
  if windows then return {'notepad.exe',path} end
  local args = {}
  for word in (p.editor or os.getenv('VISUAL') or os.getenv('EDITOR') or 'nano'):gmatch('%S+') do table.insert(args,word) end
  table.insert(args,path); return args
end
local edit = function(file)
  return w.action_callback(function(window,pane)
    if file == 'preferences.local.lua' then ensure_local_prefs() end
    local spawn = {domain={DomainName='local'},args=editor_args(root..'/'..file)}
    window:perform_action(windows and a.SpawnCommandInNewWindow(spawn) or a.SpawnCommandInNewTab(spawn),pane)
  end)
end
local entries={
  {brief='Graphite: Keyboard guide',action=keys},
  {brief='Graphite: Open project',action=open_project},
  {brief='Graphite: Switch workspace',action=switch_workspace},
  {brief='Graphite: Switch theme',action=switch_theme},
  {brief='Graphite: Shells and WSL',action=a.ShowLauncherArgs{flags='FUZZY|LAUNCH_MENU_ITEMS|DOMAINS'}},
  {brief='Graphite: Toggle focus',action=a.EmitEvent'graphite-focus'},
  {brief='Graphite: Jump to a pane',action=dispatch(a.PaneSelect{},'q')},
  {brief='Graphite: Swap panes',action=a.PaneSelect{mode='SwapWithActive'}},
  {brief='Graphite: Copy last command output',action=copy_last_output},
  {brief='Graphite: Edit preferences for this machine',action=edit'preferences.local.lua'},
  {brief='Graphite: Edit shared preferences',action=edit'preferences.lua'},
  {brief='Graphite: Edit Graphite theme colors',action=edit'palette.lua'},
}
w.on('augment-command-palette',function() return entries end)
w.on('graphite-menu',function(window,pane)
  local choices={}; for i,v in ipairs(entries) do table.insert(choices,{id=tostring(i),label=v.brief:gsub('^Graphite: ','')}) end
  window:perform_action(a.InputSelector{title='GRAPHITE / Actions',fuzzy=true,fuzzy_description='Find an action: ',choices=choices,
    action=w.action_callback(function(win,active,id) if id then win:perform_action(entries[tonumber(id)].action,active) end end)},pane)
end)
w.on('graphite-focus',function(window)
  local o=window:get_config_overrides() or {}; if o.enable_tab_bar==false then o.enable_tab_bar=nil else o.enable_tab_bar=false end; window:set_config_overrides(o)
end)
w.on('format-tab-title',function(tab,tabs,panes,effective,hover,max_width)
  local pane=tab.active_pane; local vars=pane.user_vars or {}; local process=base(pane.foreground_process_name):gsub('%.exe$','')
  local label=safe(tab.tab_title)
  local icon=nf.md_console
  if process=='tmux' or process=='psmux' then icon=nf.cod_terminal_tmux
  elseif process:find('claude',1,true) or process:find('codex',1,true) then icon=nf.md_robot
  elseif process=='pwsh' or process=='powershell' then icon=nf.md_powershell end
  if label=='' then
    if process=='tmux' or process=='psmux' then label=safe(pane.title)
    elseif process:find('claude',1,true) then label='Claude Code'
    elseif process:find('codex',1,true) then label='Codex'
    else label=vars.GRAPHITE_CWD or process or 'PowerShell' end
  end
  -- A bell flag (amber bell) clears once the tab is active. Unseen output (a dot) is
  -- skipped for tmux tabs, whose status clock redraws every few seconds.
  local bell, unseen = false, false
  for _,tab_pane in ipairs(tab.panes or {pane}) do
    local key=flag_key(tab_pane.pane_id)
    if tab.is_active then if w.GLOBAL[key] then w.GLOBAL[key]=false end
    else
      bell = bell or w.GLOBAL[key] == true
      unseen = unseen or tab_pane.has_unseen_output
    end
  end
  if process=='tmux' or process=='psmux' then unseen=false end
  local icon_color = tab.is_active and c.mint or c.dim
  if bell then icon=nf.md_bell_ring; icon_color=c.amber end
  if max_width<9 then return {{Foreground={Color=bell and c.amber or c.mint}},{Text=w.truncate_right(tostring(tab.tab_index+1),math.max(1,max_width))}} end
  local max=math.max(1,max_width-12)
  return {
    {Background={Color=tab.is_active and c.surface or (hover and c.hover or c.rail)}},
    {Foreground={Color=tab.is_active and c.mint or c.dim}},{Text=string.format('  %02d  ',tab.tab_index+1)},
    {Foreground={Color=icon_color}},{Text=icon..' '},
    {Foreground={Color=tab.is_active and c.fg or c.muted}},{Text=w.truncate_right(label,max)},
    {Foreground={Color=c.blue}},{Text=(unseen and not bell) and ' •' or '  '},{Text='  '},
  }
end)
w.on('format-window-title',function(tab,pane) return safe(pane.title)..' | WezTerm' end)
w.on('update-status',function(window,pane)
  local cols=window:active_tab():get_size().cols
  window:set_left_status('')
  local workspace=window:active_workspace()
  window:set_right_status(w.format{
    {Foreground={Color=c.mint}},{Text=workspace~='default' and ('  '..nf.md_view_dashboard..' '..safe(workspace)..'  ') or ''},
    {Foreground={Color=c.dim}},{Text=cols<110 and '  F1 keys    ' or '  Ctrl+Shift+Space  actions   /   F1 keys    '}})
end)
cfg.keys={
  {key='Space',mods='CTRL|SHIFT',action=a.EmitEvent'graphite-menu'},
  {key='F1',mods='NONE',action=keys}, {key='F11',mods='NONE',action=a.ToggleFullScreen},
  {key='Enter',mods='ALT',action=a.DisableDefaultAssignment},
  {key='o',mods='CTRL|SHIFT',action=open_project},
  {key='s',mods='CTRL|SHIFT',action=switch_workspace},
  {key='y',mods='CTRL|SHIFT',action=switch_theme},
  {key='d',mods='CTRL|SHIFT',action=dispatch(a.SplitHorizontal{domain='CurrentPaneDomain'},'|')},
  {key='e',mods='CTRL|SHIFT',action=dispatch(a.SplitVertical{domain='CurrentPaneDomain'},'-')},
  {key='z',mods='CTRL|SHIFT',action=dispatch(a.TogglePaneZoomState,'z')},
  {key='w',mods='CTRL|SHIFT',action=dispatch(a.CloseCurrentPane{confirm=true},'x')},
  {key='t',mods='CTRL|SHIFT',action=dispatch(a.SpawnTab'CurrentPaneDomain','c')},
  {key='t',mods='CTRL|ALT',action=a.SpawnTab'CurrentPaneDomain'},
  {key='Tab',mods='CTRL',action=dispatch(a.ActivateTabRelative(1),'n')},
  {key='Tab',mods='CTRL|SHIFT',action=dispatch(a.ActivateTabRelative(-1),'p')},
  {key='PageUp',mods='CTRL|ALT',action=a.ActivateTabRelative(-1)},
  {key='PageDown',mods='CTRL|ALT',action=a.ActivateTabRelative(1)},
  {key='u',mods='CTRL|SHIFT',action=a.QuickSelect},
  {key='j',mods='CTRL|SHIFT',action=dispatch(a.PaneSelect{},'q')},
  {key='UpArrow',mods='CTRL|SHIFT',action=a.ScrollToPrompt(-1)},
  {key='DownArrow',mods='CTRL|SHIFT',action=a.ScrollToPrompt(1)},
  {key='g',mods='CTRL|SHIFT',action=copy_last_output},
}
for _,v in ipairs{{'Left','h','H'},{'Down','j','J'},{'Up','k','K'},{'Right','l','L'}} do
  table.insert(cfg.keys,{key=v[1]..'Arrow',mods='ALT',action=dispatch(a.ActivatePaneDirection(v[1]),v[2])})
  table.insert(cfg.keys,{key=v[1]..'Arrow',mods='ALT|SHIFT',action=dispatch(a.AdjustPaneSize{v[1],3},v[3])})
end
for i=1,9 do table.insert(cfg.keys,{key=tostring(i),mods='ALT',action=dispatch(a.ActivateTab(i-1),tostring(i))}) end
return cfg
