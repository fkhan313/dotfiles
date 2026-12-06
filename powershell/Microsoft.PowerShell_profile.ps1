# ---------- Prompt (Oh My Posh) ----------
if (Get-Command oh-my-posh -ErrorAction SilentlyContinue) {
    $theme = Join-Path $HOME 'devprompt.omp.json'

    if (Test-Path $theme) {
        oh-my-posh init pwsh --config $theme | Invoke-Expression
    }
    else {
        oh-my-posh init pwsh | Invoke-Expression
    }
}

# ---------- File icons in directory listings ----------
Import-Module Terminal-Icons -ErrorAction SilentlyContinue

# ---------- ANSI helpers ----------
$script:Esc = [char]27

# Hex -> raw ANSI foreground escape sequence
function Get-AnsiFg {
    param(
        [Parameter(Mandatory)]
        [string]$Hex
    )

    $Hex = $Hex.TrimStart('#')

    if ($Hex -notmatch '^[0-9A-Fa-f]{6}$') {
        throw "Invalid RGB hex color: $Hex"
    }

    $r = [Convert]::ToInt32($Hex.Substring(0, 2), 16)
    $g = [Convert]::ToInt32($Hex.Substring(2, 2), 16)
    $b = [Convert]::ToInt32($Hex.Substring(4, 2), 16)

    "$($script:Esc)[38;2;${r};${g};${b}m"
}

# Hex -> colored text with reset
function Paint {
    param(
        [Parameter(Mandatory)]
        [string]$Hex,

        [AllowEmptyString()]
        [string]$Text
    )

    "$(Get-AnsiFg $Hex)$Text$($script:Esc)[0m"
}

# ---------- Tokyo Night palette ----------
$script:TokyoNight = @{
    Blue       = '7AA2F7'
    Cyan       = '7DCFFF'
    Teal       = '2AC3DE'
    Green      = '9ECE6A'
    Yellow     = 'E0AF68'
    Orange     = 'FF9E64'
    Purple     = 'BB9AF7'
    Red        = 'F7768E'
    Comment    = '565F89'
    Dim        = '414868'
}

# ---------- PSReadLine: completion + predictions ----------
if (Get-Module PSReadLine -ListAvailable) {
    Import-Module PSReadLine -ErrorAction SilentlyContinue

    Set-PSReadLineOption -EditMode Windows
    Set-PSReadLineOption -HistorySearchCursorMovesToEnd
    Set-PSReadLineOption -BellStyle None

    # Prediction source
    try {
        Set-PSReadLineOption -PredictionSource HistoryAndPlugin
    }
    catch {
        try {
            Set-PSReadLineOption -PredictionSource History
        }
        catch {}
    }

    # Prediction view
    try {
        Set-PSReadLineOption -PredictionViewStyle ListView
    }
    catch {}

    # Tab completion
    Set-PSReadLineKeyHandler -Key Tab -Function MenuComplete

    # Previous completion
    Set-PSReadLineKeyHandler -Key Shift+Tab -Function TabCompletePrevious

    # Alternate explicit completion key
    Set-PSReadLineKeyHandler -Key Ctrl+Enter -Function MenuComplete

    # F2 = toggle Inline/List prediction view
    try {
        Set-PSReadLineKeyHandler -Key F2 -Function SwitchPredictionView
    }
    catch {}

    # Tokyo Night colors
    try {
        Set-PSReadLineOption -Colors @{
            Command          = Get-AnsiFg $script:TokyoNight.Cyan
            Parameter        = Get-AnsiFg $script:TokyoNight.Teal
            String           = Get-AnsiFg $script:TokyoNight.Green
            Variable         = Get-AnsiFg $script:TokyoNight.Yellow
            Number           = Get-AnsiFg $script:TokyoNight.Orange
            Operator         = Get-AnsiFg $script:TokyoNight.Purple
            Comment          = Get-AnsiFg $script:TokyoNight.Comment
            Keyword          = Get-AnsiFg $script:TokyoNight.Red
            InlinePrediction = Get-AnsiFg $script:TokyoNight.Dim
        }
    }
    catch {}
}

# ---------- $PSStyle output colors (PowerShell 7.2+) ----------
if ($PSVersionTable.PSVersion -ge [version]'7.2') {
    $PSStyle.Formatting.TableHeader = Get-AnsiFg $script:TokyoNight.Cyan
    $PSStyle.Formatting.Error       = Get-AnsiFg $script:TokyoNight.Red
    $PSStyle.Formatting.Warning     = Get-AnsiFg $script:TokyoNight.Yellow
    $PSStyle.FileInfo.Directory     = Get-AnsiFg $script:TokyoNight.Blue
    $PSStyle.Progress.View          = 'Minimal'
}

# ---------- Colored `ollama list` ----------
function ol {
    if (-not (Get-Command ollama -ErrorAction SilentlyContinue)) {
        Write-Warning 'ollama is not installed or is not available in PATH.'
        return
    }

    ollama list | ForEach-Object {
        if ($_ -match '^NAME\b') {
            Write-Host (Paint $script:TokyoNight.Comment $_)
        }
        elseif (
            $_ -match '(?i)^(?<name>\S+)\s+(?<id>[0-9a-f]+)\s+(?<size>\d+(?:\.\d+)?\s+[KMGT]?i?B)\s+(?<modified>.+)$'
        ) {
            Write-Host (
                (Paint $script:TokyoNight.Cyan $Matches['name'])      + "  " +
                (Paint $script:TokyoNight.Teal $Matches['id'])       + "  " +
                (Paint $script:TokyoNight.Orange $Matches['size'])   + "  " +
                (Paint $script:TokyoNight.Comment $Matches['modified'])
            )
        }
        else {
            $_
        }
    }
}

# ---------- Shared highlighter ----------
$script:HighlightPattern = '(?ix)
    (?<error>\b(error|failed|fatal|exception)\b) |
    (?<warn>\bwarn(?:ing)?\b) |
    (?<ok>\b(success|done|ok|passed)\b) |
    (?<num>
        \b
        (?!\d{4}-\d{2}-\d{2})
        (?!\d{2}:\d{2}:\d{2})
        (?!\d+\.\d+\.\d+)
        (?![0-9a-f]{6,})
        (?!\d+\.\d+\.\d+\.\d+)
        (?!\d{3}\b)
        (?!\d+%)
        \d+(?:\.\d+)?
    )
'

$script:HighlightEvaluator = {
    param($m)

    if ($m.Groups['error'].Success) {
        Paint $script:TokyoNight.Red $m.Value
    }
    elseif ($m.Groups['warn'].Success) {
        Paint $script:TokyoNight.Yellow $m.Value
    }
    elseif ($m.Groups['ok'].Success) {
        Paint $script:TokyoNight.Green $m.Value
    }
    elseif ($m.Groups['num'].Success) {
        Paint $script:TokyoNight.Orange $m.Value
    }
    else {
        $m.Value
    }
}

function Format-Highlight {
    param(
        [AllowEmptyString()]
        [string]$Text
    )

    [regex]::Replace(
        $Text,
        $script:HighlightPattern,
        [System.Text.RegularExpressions.MatchEvaluator]$script:HighlightEvaluator
    )
}

# ---------- Single-line highlighter ----------
function hl {
    param(
        [Parameter(ValueFromPipeline = $true)]
        [psobject]$InputObject
    )

    process {
        if ($null -eq $InputObject) {
            return
        }

        Format-Highlight $InputObject.ToString()
    }
}

# ---------- Multi-line highlighter ----------
function hlm {
    param(
        [Parameter(ValueFromPipeline = $true)]
        [psobject]$InputObject
    )

    begin {
        $lines = [System.Collections.Generic.List[string]]::new()
    }

    process {
        if ($null -ne $InputObject) {
            $lines.Add($InputObject.ToString())
        }
    }

    end {
        Format-Highlight ($lines -join [Environment]::NewLine)
    }
}

# ---------- Small quality-of-life aliases ----------
function ll {
    Get-ChildItem -Force @args
}

function .. {
    Set-Location ..
}

function ... {
    Set-Location ../..
}
