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
function global:prompt {
    $wasOK=$?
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
    $global:GraphiteCommandRan=$false
    # Direct terminal writes preserve RGB styling even when PowerShell's host strips ANSI.
    [Console]::Write("`e]133;A`a`n  $($k.blue)$path$info`e[0m`n  $tone❯`e[0m`e]133;B`a")
    ' ' # PowerShell shows its default PS> prompt if this returns an empty string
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
