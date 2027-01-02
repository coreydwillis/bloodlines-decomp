[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [ValidateScript({ Test-Path -LiteralPath $_ -PathType Leaf })]
    [string] $Inventory,

    [Parameter(Mandatory = $true)]
    [ValidateScript({ Test-Path -LiteralPath $_ -PathType Leaf })]
    [string] $Ledger,

    [switch] $UpdateReadme,

    [string] $ReadmePath = (Join-Path $PSScriptRoot '..\..\README.md'),

    [string] $Output = (Join-Path $PSScriptRoot '..\..\local\progress.md')
)

$ErrorActionPreference = 'Stop'
$functions = @(Import-Csv -LiteralPath $Inventory)
$ledgerRows = @(Import-Csv -LiteralPath $Ledger)
if ($functions.Count -eq 0) { throw 'Inventory CSV has no function rows.' }
if (-not ($functions[0].PSObject.Properties.Name -contains 'entry')) {
    throw 'Inventory CSV must contain the entry column exported by Ghidra.'
}
$ledgerColumns = if ($ledgerRows.Count -gt 0) {
    @($ledgerRows[0].PSObject.Properties.Name)
} else {
    @((Get-Content -LiteralPath $Ledger -TotalCount 1) -split ',')
}
foreach ($column in @('entry', 'status', 'evidence')) {
    if ($column -notin $ledgerColumns) {
        throw "Ledger CSV must contain columns: entry,status,evidence. Missing $column."
    }
}

$inventoryEntries = @{}
foreach ($function in $functions) { $inventoryEntries[$function.entry.ToLowerInvariant()] = $true }
$states = @{}
foreach ($row in $ledgerRows) {
    $entry = $row.entry.ToLowerInvariant()
    if (-not $inventoryEntries.ContainsKey($entry)) { continue }
    if ($row.status -notin @('matched', 'first-pass', 'reviewed')) { continue }
    if (-not $row.evidence.Trim()) { continue }
    $states[$entry] = $row.status
}

$matched = @($states.Values | Where-Object { $_ -eq 'matched' }).Count
$firstPass = @($states.Values | Where-Object { $_ -eq 'first-pass' }).Count
$reviewed = @($states.Values | Where-Object { $_ -eq 'reviewed' }).Count
$sourceBacked = $matched + $reviewed
$total = $functions.Count
$totalDisplay = $total.ToString('N0', [Globalization.CultureInfo]::InvariantCulture)
$sourceBackedDisplay = $sourceBacked.ToString('N0', [Globalization.CultureInfo]::InvariantCulture)
$percent = if ($total -gt 0) { [Math]::Round(100 * $matched / $total, 2) } else { 0 }
$sourcePercent = if ($total -gt 0) { [Math]::Round(100 * $sourceBacked / $total, 2) } else { 0 }
$report = @"
# Bloodline decompilation progress

Target inventory: ``$(Split-Path -Leaf $Inventory)``  
Discovered functions: $totalDisplay
Reviewed source-backed functions: $sourceBackedDisplay / $totalDisplay ($sourcePercent%)
Evidence-backed matching functions: $matched / $totalDisplay ($percent%)
First-pass candidates: $firstPass
Reviewed, non-matching source functions: $reviewed

Only entries present in the Ghidra inventory and in the ledger with a non-empty evidence reference are counted. A ``matched`` status means a pinned, compatible build reproduced the target function bytes. Ghidra pseudocode alone is not a match. Matching bytes and data are not measured by this report.
"@
$resolvedOutput = [System.IO.Path]::GetFullPath($Output)
$parent = Split-Path -Parent $resolvedOutput
$null = New-Item -ItemType Directory -Path $parent -Force
Set-Content -LiteralPath $resolvedOutput -Value $report -Encoding utf8
Write-Output $report
Write-Host "Saved progress report to $resolvedOutput"

if ($UpdateReadme) {
    function Get-ProgressColor {
        param([double] $Value)
        if ($Value -ge 100) { return 'brightgreen' }
        if ($Value -gt 0) { return 'yellow' }
        return 'red'
    }

    $readmePath = (Resolve-Path -LiteralPath $ReadmePath).Path
    $readmeLines = @(Get-Content -LiteralPath $readmePath)
    $matchedColor = Get-ProgressColor -Value $percent
    $sourceColor = Get-ProgressColor -Value $sourcePercent
    $replacements = @{
        'Function inventory' = "[![Function inventory](https://img.shields.io/badge/Function%20inventory-$($totalDisplay.Replace(',', '%2C'))%20discovered-informational)](#status)"
        'Reviewed source' = "[![Reviewed source](https://img.shields.io/badge/Reviewed%20source-$($sourcePercent.ToString('0.00', [Globalization.CultureInfo]::InvariantCulture))%25-$sourceColor)](https://github.com/coreydwillis/Bloodline-Decomp/issues/9)"
        'Byte-matched functions' = "[![Byte-matched functions](https://img.shields.io/badge/Byte--matched%20functions-$($percent.ToString('0.00', [Globalization.CultureInfo]::InvariantCulture))%25-$matchedColor)](https://github.com/coreydwillis/Bloodline-Decomp/issues/9)"
        'Reviewed, source-backed functions' = "| Reviewed, source-backed functions | $sourceBackedDisplay / $totalDisplay ($($sourcePercent.ToString('0.00', [Globalization.CultureInfo]::InvariantCulture))%) |"
        'Functions discovered by Ghidra 12.2' = "| Functions discovered by Ghidra 12.2 | $totalDisplay |"
        'Evidence-backed byte-matched functions' = "| Evidence-backed byte-matched functions | $matched / $totalDisplay ($($percent.ToString('0.00', [Globalization.CultureInfo]::InvariantCulture))%) |"
        'Current matching progress' = "**Current matching progress: $($percent.ToString('0.00', [Globalization.CultureInfo]::InvariantCulture))% of Ghidra-discovered functions.** This is a provisional denominator from Ghidra 12.2 auto-analysis of the recorded Polish executable. Function discovery may be incomplete, and no compatible compiler or byte-matching method is established. Ghidra pseudocode and automatically named functions do not count as recovered source. Report matching functions and matching bytes separately, following the function-and-byte view used by the [Psychonauts decompilation](https://github.com/DrDecki/psychonauts-decomp)."
    }
    $found = @{}
    for ($index = 0; $index -lt $readmeLines.Count; $index++) {
        $key = switch -Regex ($readmeLines[$index]) {
            '^\[!\[Function inventory\]' { 'Function inventory'; break }
            '^\[!\[Reviewed source\]' { 'Reviewed source'; break }
            '^\[!\[Byte-matched functions\]' { 'Byte-matched functions'; break }
            '^\| Reviewed, source-backed functions \|' { 'Reviewed, source-backed functions'; break }
            '^\| Functions discovered by Ghidra 12\.2 \|' { 'Functions discovered by Ghidra 12.2'; break }
            '^\| Evidence-backed byte-matched functions \|' { 'Evidence-backed byte-matched functions'; break }
            '^\*\*Current matching progress:' { 'Current matching progress'; break }
            default { $null }
        }
        if ($key) {
            if ($found.ContainsKey($key)) { throw "README contains duplicate progress marker: $key" }
            $readmeLines[$index] = $replacements[$key]
            $found[$key] = $true
        }
    }
    foreach ($key in $replacements.Keys) {
        if (-not $found.ContainsKey($key)) { throw "README progress marker not found: $key" }
    }
    Set-Content -LiteralPath $readmePath -Value $readmeLines -Encoding utf8
    Write-Host "Updated README progress badges and counts from $Inventory and $Ledger"
}
