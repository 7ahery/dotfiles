param([switch]$Quiet)
[Console]::OutputEncoding=[Text.UTF8Encoding]::new($false)
$global:OutputEncoding=[Text.UTF8Encoding]::new($false)
[Environment]::SetEnvironmentVariable('NO_COLOR',$null,'Process')
$env:TERM='xterm-256color'
$env:COLORTERM='truecolor'
# Colors use the terminal's 16 ANSI colors, so the prompt follows whichever theme WezTerm uses.
$global:GraphiteColors=@{mint="`e[32m";coral="`e[31m";amber="`e[33m";blue="`e[34m";violet="`e[35m";dim="`e[90m"}
function global:Get-GraphiteBranch {
    try {
        $folder=[IO.DirectoryInfo]::new((Get-Location).ProviderPath)
        while($folder){
            $marker=Join-Path $folder.FullName '.git'
            if(Test-Path -LiteralPath $marker){
                $gitDir=$marker
                if(Test-Path -LiteralPath $marker -PathType Leaf){
                    $pointer=[IO.File]::ReadAllText($marker).Trim()
                    if($pointer -notmatch '^gitdir:\s*(.+)$'){return}
                    $gitDir=$Matches[1]
                    if(-not [IO.Path]::IsPathRooted($gitDir)){$gitDir=Join-Path $folder.FullName $gitDir}
                }
                $head=[IO.File]::ReadAllText((Join-Path $gitDir 'HEAD')).Trim()
                if($head -match '^ref: refs/heads/(.+)$'){return $Matches[1]}
                if($head.Length -ge 7){return '@'+$head.Substring(0,7)}
                return
            }
            $folder=$folder.Parent
        }
    }catch{}
}
# Starship draws the prompt when it is installed (config: ~/.config/starship.toml).
# The fixed path covers a WezTerm started before Starship was put on PATH.
$global:GraphiteStarship=@(
    (Get-Command starship -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1).Source
    "$env:ProgramFiles\starship\bin\starship.exe"
) | Where-Object { $_ -and (Test-Path -LiteralPath $_) } | Select-Object -First 1
if($global:GraphiteStarship){$env:STARSHIP_SHELL='powershell'}
# The version a project asks for, read from its files in the current folder, goes
# to Starship through GRAPHITE_*_REQUIRED and shows next to the installed version.
#   PHP: composer.json require.php   Node: package.json engines.node, .nvmrc, .node-version
#   Python: pyproject.toml requires-python, .python-version
function global:Update-GraphiteRequired([string]$dir){
    $read={param($name) $file=Join-Path $dir $name; if([IO.File]::Exists($file)){[IO.File]::ReadAllText($file)}}
    $firstLine={param($text) if($text){($text -split '\r?\n' | Where-Object { $_.Trim() } | Select-Object -First 1).Trim()}}
    $php=$null;$node=$null;$python=$null
    try{$json=& $read 'composer.json'; if($json){$php=[string]($json | ConvertFrom-Json).require.php}}catch{}
    try{$json=& $read 'package.json'; if($json){$node=[string]($json | ConvertFrom-Json).engines.node}}catch{}
    if(-not $node){$node=& $firstLine (& $read '.nvmrc')}
    if(-not $node){$node=& $firstLine (& $read '.node-version')}
    $toml=& $read 'pyproject.toml'
    if($toml -match '(?m)^\s*requires-python\s*=\s*["'']([^"'']+)'){$python=$Matches[1]}
    if(-not $python){$python=& $firstLine (& $read '.python-version')}
    # Remove the variable when there is no value: PowerShell 7.5 keeps empty ones.
    foreach($pair in @(@('PHP',$php),@('NODE',$node),@('PYTHON',$python))){
        $name="env:GRAPHITE_$($pair[0])_REQUIRED"
        if($pair[1]){Set-Item $name $pair[1]}else{Remove-Item $name -ErrorAction SilentlyContinue}
    }
}
function global:Get-GraphiteStarshipPrompt([bool]$wasOK,[int]$width){
    $location=Get-Location
    Update-GraphiteRequired $location.ProviderPath
    $status=if($wasOK){0}elseif($global:LASTEXITCODE){$global:LASTEXITCODE}else{1}
    $arguments=@('prompt',"--path=$($location.ProviderPath)","--logical-path=$($location.Path)",
        "--terminal-width=$($width-1)","--status=$status","--jobs=$(@(Get-Job -State Running).Count)")
    $last=Get-History -Count 1
    if($global:GraphiteCommandRan -and $last){
        $arguments+="--cmd-duration=$([long]($last.EndExecutionTime-$last.StartExecutionTime).TotalMilliseconds)"
    }
    try{$lines=& $global:GraphiteStarship @arguments 2>$null}catch{return}
    if($lines){($lines -join "`n").TrimEnd()}
}
function global:prompt {
    $wasOK=$?
    $exitCode=$global:LASTEXITCODE
    $path=(Get-Location).Path
    $branch=Get-GraphiteBranch
    if($path.StartsWith($HOME,[StringComparison]::OrdinalIgnoreCase)){$path='~'+$path.Substring($HOME.Length)}
    $path=$path -replace '[\x00-\x1f\x7f-\x9f]',''
    $width=100;try{$width=[Console]::WindowWidth}catch{}
    $branchLimit=[Math]::Max(12,[Math]::Min(28,[int]($width*0.35)))
    if($branch -and $branch.Length -gt $branchLimit){$branch=$branch.Substring(0,$branchLimit-9)+'…'+$branch.Substring($branch.Length-8)}
    if($env:TMUX){$path=Split-Path (Get-Location).Path -Leaf}
    $limit=[Math]::Max(12,[Math]::Min(60,$width-12-$(if($branch){$branch.Length}else{0})))
    if($path.Length -gt $limit){$path='…'+$path.Substring($path.Length-$limit+1)}
    $k=$global:GraphiteColors
    $info=if($branch){"  $($k.dim)$([char]0xE725) $($k.violet)$branch"}else{''}
    $tone=if($wasOK){$k.mint}else{$k.coral}
    try{
        $uri=[Uri]::new((Get-Location).ProviderPath).AbsoluteUri
        [Console]::Write("`e]7;$uri`e\")
        $project=[IO.Path]::GetFileName((Get-Location).Path.TrimEnd('\','/'))
        $encoded=[Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes($project))
        [Console]::Write("`e]1337;SetUserVar=GRAPHITE_CWD=$encoded`a")
        if($env:TMUX){[Console]::Write("`e]1337;SetUserVar=GRAPHITE_MUX=MQ==`a")}
        else{[Console]::Write("`e]1337;SetUserVar=GRAPHITE_MUX=MA==`a")}
    }catch{}
    # Semantic prompt marks (OSC 133): D closes the previous command with its status,
    # A starts the prompt, B ends it. The Enter handler below sends C when a command
    # starts. WezTerm uses them to jump between prompts and to copy a command's output.
    $status=if($wasOK){0}else{1}
    if($global:GraphiteCommandRan){[Console]::Write("`e]133;D;$status`a")}
    $text=if($global:GraphiteStarship){Get-GraphiteStarshipPrompt $wasOK $width} # reads GraphiteCommandRan
    $global:GraphiteCommandRan=$false
    if(-not $text){$text="`n  $($k.blue)$path$info`e[0m`n  $tone❯`e[0m"}
    # Direct terminal writes preserve RGB styling even when PowerShell's host strips ANSI.
    [Console]::Write("`e]133;A`a$text`e]133;B`a")
    $global:LASTEXITCODE=$exitCode # running starship must not change the last exit code
    ' ' # PowerShell shows its default PS> prompt if this returns an empty string
}
# eza for ls when installed: icons, folders first. ls now prints text, not objects,
# so use Get-ChildItem (gci, dir) when you need to pipe files into PowerShell.
if(Get-Command eza -CommandType Application -ErrorAction SilentlyContinue){
    Remove-Item Alias:ls -Force -ErrorAction SilentlyContinue
    function global:ls { eza --icons=auto --group-directories-first @args }
    function global:ll { eza -l --icons=auto --group-directories-first --git --no-user --no-permissions --time-style=relative @args }
    function global:lt { eza --tree --level=2 --icons=auto --group-directories-first --git-ignore @args }
}
try{
    Import-Module PSReadLine -ErrorAction Stop
    $k=$global:GraphiteColors
    Set-PSReadLineOption -Colors @{Command=$k.mint;Parameter=$k.blue;String=$k.amber;Variable=$k.violet;Comment=$k.dim;Error=$k.coral}
    # Mark where command output starts (OSC 133 C) once the line is accepted.
    Set-PSReadLineKeyHandler -Key Enter -ScriptBlock {
        $line=$null;$cursor=$null
        [Microsoft.PowerShell.PSConsoleReadLine]::GetBufferState([ref]$line,[ref]$cursor)
        [Microsoft.PowerShell.PSConsoleReadLine]::AcceptLine()
        $global:GraphiteCommandRan=$line.Trim().Length -gt 0
        [Console]::Write("`e]133;C`a")
    }
}catch{}
