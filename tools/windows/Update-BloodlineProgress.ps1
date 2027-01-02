[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [ValidateScript({ Test-Path -LiteralPath $_ -PathType Leaf })]
    [string] $Inventory,

    [Parameter(Mandatory = $true)]
    [ValidateScript({ Test-Path -LiteralPath $_ -PathType Leaf })]
    [string] $Ledger,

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
$total = $functions.Count
$percent = if ($total -gt 0) { [Math]::Round(100 * $matched / $total, 2) } else { 0 }
$report = @"
# Bloodline decompilation progress

Target inventory: ``$(Split-Path -Leaf $Inventory)``  
Discovered functions: $total  
Evidence-backed matching functions: $matched / $total ($percent%)  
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
