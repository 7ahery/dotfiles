
# >>> Graphite Studio
$graphiteShell = Join-Path $HOME '.config\wezterm\Shell.ps1'
if ($env:TMUX -and (Test-Path -LiteralPath $graphiteShell)) {
    . $graphiteShell -Quiet
}
# <<< Graphite Studio
