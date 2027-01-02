[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [ValidateScript({ Test-Path -LiteralPath $_ -PathType Leaf })]
    [string] $Executable,

    [string] $GhidraHome,

    [string[]] $CompareExecutable = @(),

    [switch] $InspectOnly,

    [switch] $ExportPseudocode,

    [switch] $ScanEmbeddedMedia
)

$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
$repoRoot = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
$localRoot = Join-Path $repoRoot 'local'
$toolRoot = Join-Path $localRoot 'tools'
$null = New-Item -ItemType Directory -Path $localRoot -Force
$python = Get-Command python -ErrorAction SilentlyContinue
if (-not $python) { $python = Get-Command py -ErrorAction SilentlyContinue }
if (-not $python) { throw 'Python 3.10 or newer is required. Install Python and reopen PowerShell.' }

function Get-DownloadedFile {
    param([string] $Uri, [string] $Destination, [string] $Sha256)
    if (-not (Test-Path -LiteralPath $Destination -PathType Leaf)) {
        $destinationDirectory = Split-Path -Parent $Destination
        $null = New-Item -ItemType Directory -Path $destinationDirectory -Force
        Write-Host "Downloading $([System.IO.Path]::GetFileName($Destination))"
        Invoke-WebRequest -Uri $Uri -OutFile $Destination -UseBasicParsing
    }
    $actual = (Get-FileHash -LiteralPath $Destination -Algorithm SHA256).Hash.ToLowerInvariant()
    if ($actual -ne $Sha256.ToLowerInvariant()) {
        throw "SHA-256 validation failed for $Destination. Expected $Sha256, got $actual. Remove the bad download and retry."
    }
}

function Get-LocalGhidra {
    param([string] $RequestedHome, [string] $ToolsRoot)
    if ($RequestedHome) {
        $candidate = Join-Path (Resolve-Path -LiteralPath $RequestedHome).Path 'support\analyzeHeadless.bat'
        if (-not (Test-Path -LiteralPath $candidate -PathType Leaf)) { throw "Ghidra headless launcher not found: $candidate" }
        return (Split-Path -Parent (Split-Path -Parent $candidate))
    }
    $found = Get-ChildItem -LiteralPath $ToolsRoot -Directory -Filter 'ghidra_12.2_PUBLIC*' -ErrorAction SilentlyContinue |
        ForEach-Object { Join-Path $_.FullName 'support\analyzeHeadless.bat' } |
        Where-Object { Test-Path -LiteralPath $_ -PathType Leaf } | Select-Object -First 1
    if ($found) { return (Split-Path -Parent (Split-Path -Parent $found)) }

    # Fixed artifact and digest, cross-checked against the upstream release and Scoop Extras manifest.
    $releaseTag = 'Ghidra_12.2_build'
    $assetName = 'ghidra_12.2_PUBLIC_20261016.zip'
    $digest = '2c2cd776db3c1f6a097ba418922378ac3649cadd5e844a6f5f088ae628a7be67'
    $downloadUri = "https://github.com/NationalSecurityAgency/ghidra/releases/download/$releaseTag/$assetName"
    Write-Host 'Ghidra 12.2 was not found. Downloading the pinned official release into ignored local\tools.'
    $archive = Join-Path $ToolsRoot $assetName
    Get-DownloadedFile -Uri $downloadUri -Destination $archive -Sha256 $digest
    $null = New-Item -ItemType Directory -Path $ToolsRoot -Force
    Expand-Archive -LiteralPath $archive -DestinationPath $ToolsRoot -Force
    $found = Join-Path $ToolsRoot 'ghidra_12.2_PUBLIC\support\analyzeHeadless.bat'
    if (-not $found) { throw 'Ghidra ZIP extracted, but analyzeHeadless.bat was not found.' }
    if (-not (Test-Path -LiteralPath $found -PathType Leaf)) { throw 'Ghidra ZIP extracted, but analyzeHeadless.bat was not found.' }
    return (Split-Path -Parent (Split-Path -Parent $found))
}

function Set-LocalJdk {
    param([string] $ToolsRoot)
    function Test-UsableJdk {
        param([string] $JavaExe)
        $javaBin = Split-Path -Parent $JavaExe
        $javacExe = Join-Path $javaBin 'javac.exe'
        if (-not (Test-Path -LiteralPath $javacExe -PathType Leaf)) { return $false }
        # Java writes its version banner to stderr. PowerShell 7 can promote that
        # native stderr stream to a terminating error when ErrorActionPreference
        # is Stop, even though java exits successfully. Temporarily allow those
        # records while capturing the combined output for the checks below.
        $previousErrorActionPreference = $ErrorActionPreference
        try {
            $ErrorActionPreference = 'Continue'
            $versionText = (& $JavaExe -XshowSettings:properties -version 2>&1 | Out-String)
        } finally {
            $ErrorActionPreference = $previousErrorActionPreference
        }
        if (($versionText -notmatch 'java\.specification\.version\s*=\s*(?:1\.)?(\d+)') -or
            ([int]$Matches[1] -lt 25) -or ($versionText -notmatch 'sun\.arch\.data\.model\s*=\s*64')) {
            return $false
        }
        return $true
    }

    $javaCandidates = @()
    if ($env:JAVA_HOME) {
        $javaHomeExe = Join-Path $env:JAVA_HOME 'bin\java.exe'
        if (Test-Path -LiteralPath $javaHomeExe -PathType Leaf) { $javaCandidates += $javaHomeExe }
    }
    $pathJava = Get-Command java -ErrorAction SilentlyContinue
    if ($pathJava) { $javaCandidates += $pathJava.Source }
    foreach ($javaExe in ($javaCandidates | Select-Object -Unique)) {
        if (Test-UsableJdk -JavaExe $javaExe) {
            $javaHome = Split-Path -Parent (Split-Path -Parent $javaExe)
            $env:JAVA_HOME = $javaHome
            $javaBin = Join-Path $javaHome 'bin'
            if (-not (($env:PATH -split [System.IO.Path]::PathSeparator) -contains $javaBin)) {
                $env:PATH = $javaBin + [System.IO.Path]::PathSeparator + $env:PATH
            }
            return
        }
    }

    Write-Host 'A 64-bit JDK 25 is required by the current Ghidra release. Preparing a private copy under local\tools.'
    $api = 'https://api.adoptium.net/v3/assets/latest/25/hotspot?architecture=x64&image_type=jdk&jvm_impl=hotspot&os=windows&vendor=eclipse'
    $jdkRelease = @(Invoke-RestMethod -Uri $api | Select-Object -First 1)[0]
    $package = $jdkRelease.binary.package
    $archive = Join-Path $ToolsRoot $package.name
    Get-DownloadedFile -Uri $package.link -Destination $archive -Sha256 $package.checksum
    $jdkRoot = Join-Path $ToolsRoot 'jdk-25'
    if (-not (Test-Path -LiteralPath $jdkRoot -PathType Container)) {
        $staging = Join-Path $ToolsRoot 'jdk-extract'
        if (Test-Path -LiteralPath $staging -PathType Container) { Remove-Item -LiteralPath $staging -Recurse -Force }
        $null = New-Item -ItemType Directory -Path $staging -Force
        Expand-Archive -LiteralPath $archive -DestinationPath $staging -Force
        $javaExe = Get-ChildItem -LiteralPath $staging -Filter java.exe -File -Recurse | Where-Object { $_.FullName -match '\\bin\\java\.exe$' } | Select-Object -First 1
        if (-not $javaExe) { throw 'JDK archive extracted, but bin\java.exe was not found.' }
        $jdkHome = Split-Path -Parent (Split-Path -Parent $javaExe.FullName)
        Move-Item -LiteralPath $jdkHome -Destination $jdkRoot
        Remove-Item -LiteralPath $staging -Recurse -Force
    }
    $env:JAVA_HOME = $jdkRoot
    $env:PATH = (Join-Path $jdkRoot 'bin') + [System.IO.Path]::PathSeparator + $env:PATH
    if (-not (Test-UsableJdk -JavaExe (Join-Path $jdkRoot 'bin\java.exe'))) {
        throw "The prepared JDK is not a usable 64-bit JDK 25+: $jdkRoot"
    }
}

$exePath = (Resolve-Path -LiteralPath $Executable).Path
$stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
$inspectOutput = Join-Path $localRoot "pe-$stamp.json"
$inspectTool = Join-Path $repoRoot 'tools\inspect_pe.py'
$compareTool = Join-Path $repoRoot 'tools\compare_targets.py'

Write-Host "Inspecting $exePath"
& $python.Source $inspectTool $exePath --output $inspectOutput
if ($LASTEXITCODE -ne 0) { throw "PE inspection failed with exit code $LASTEXITCODE" }
$report = Get-Content -LiteralPath $inspectOutput -Raw | ConvertFrom-Json
$expected = 'd2ce3c0bb2b3efa69852ab0a0d237fd159f999cd24a5b71aa0aad4a5ba6781a6'
$isKnownPolishBuild = $report.sha256 -eq $expected
Write-Host ("PE {0} {1}, {2}, SHA-256 {3}" -f $report.format, $report.machine, $report.filename, $report.sha256)
if ($isKnownPolishBuild) {
    Write-Host 'Fingerprint matches the recorded Polish baseline.' -ForegroundColor Green
} else {
    Write-Warning 'This executable does not match the recorded Polish baseline. Treat it as a separate, unverified target.'
}
Write-Host "Metadata report: $inspectOutput"

if ($CompareExecutable.Count -gt 0) {
    $compareOutput = Join-Path $localRoot "edition-compare-$stamp.json"
    $arguments = @($compareTool, $exePath) + @($CompareExecutable | ForEach-Object { (Resolve-Path -LiteralPath $_).Path })
    & $python.Source @arguments | Set-Content -LiteralPath $compareOutput -Encoding utf8
    if ($LASTEXITCODE -ne 0) { throw "Edition comparison failed with exit code $LASTEXITCODE" }
    Write-Host "Section metadata comparison: $compareOutput"
}

if ($InspectOnly) {
    Write-Host 'Inspection-only mode selected. No decompiler was run.'
    return
}

$null = New-Item -ItemType Directory -Path $toolRoot -Force
$ghidraRoot = Get-LocalGhidra -RequestedHome $GhidraHome -ToolsRoot $toolRoot
Set-LocalJdk -ToolsRoot $toolRoot
$headless = Join-Path $ghidraRoot 'support\analyzeHeadless.bat'
$projectDir = Join-Path $localRoot 'ghidra-projects'
$projectName = "Bloodline-$stamp"
$csvOutput = Join-Path $localRoot "functions-$stamp.csv"
$pseudocodeOutput = Join-Path $localRoot "pseudocode-$stamp.c"
$scriptDir = Join-Path $repoRoot 'ghidra_scripts'
$null = New-Item -ItemType Directory -Path $projectDir -Force
Write-Host 'Running Ghidra auto-analysis. This can take several minutes.'
$workspaceRoot = Split-Path -Parent $repoRoot
$occupiedDrives = @(Get-PSDrive -PSProvider FileSystem | ForEach-Object { $_.Name.ToUpperInvariant() })
$driveLetter = @('Z','Y','X','W','V','U','T','S','R','Q','P','O','N','M','L','K','J','I','H','G','F','E','D') |
    Where-Object { $_ -notin $occupiedDrives } | Select-Object -First 1
if (-not $driveLetter) { throw 'No unused drive letter is available for a temporary Ghidra path alias.' }
$subst = Join-Path $env:SystemRoot 'System32\subst.exe'
& $subst "${driveLetter}:" $workspaceRoot
if ($LASTEXITCODE -ne 0) { throw "Could not create a temporary drive alias for $workspaceRoot" }
$repoRelativePath = $repoRoot.Substring($workspaceRoot.Length).TrimStart([char]'\', [char]'/')
$mappedRepo = Join-Path "${driveLetter}:\" $repoRelativePath
$mappedExe = "${driveLetter}:\local-playtest-polish\Bloodline.exe"
try {
    $mappedGhidraRoot = $ghidraRoot
    if ($ghidraRoot.StartsWith($repoRoot + [System.IO.Path]::DirectorySeparatorChar, [System.StringComparison]::OrdinalIgnoreCase)) {
        $ghidraRelative = $ghidraRoot.Substring($repoRoot.Length + 1)
        $mappedGhidraRoot = Join-Path $mappedRepo $ghidraRelative
    }
    $mappedHeadless = Join-Path $mappedGhidraRoot 'support\analyzeHeadless.bat'
    $mappedProjectDir = Join-Path $mappedRepo 'local\ghidra-projects'
    $mappedScriptDir = Join-Path $mappedRepo 'ghidra_scripts'
    $mappedCsv = Join-Path $mappedRepo "local\functions-$stamp.csv"
    $mappedPseudocode = Join-Path $mappedRepo "local\pseudocode-$stamp.c"
    $mappedExe = $exePath
    if ($exePath.StartsWith($workspaceRoot + [System.IO.Path]::DirectorySeparatorChar, [System.StringComparison]::OrdinalIgnoreCase)) {
        $mappedExe = "${driveLetter}:\" + $exePath.Substring($workspaceRoot.Length + 1)
    }
    $ghidraArguments = @($mappedProjectDir, $projectName, '-scriptPath', $mappedScriptDir)
    if (-not $ScanEmbeddedMedia) { $ghidraArguments += @('-preScript', 'DisableEmbeddedMediaAnalyzer.java') }
    $ghidraArguments += @('-import', $mappedExe, '-postScript', 'ExportFunctionInventory.java', $mappedCsv)
    if ($ExportPseudocode) { $ghidraArguments += $mappedPseudocode }
    & $mappedHeadless @ghidraArguments
    $ghidraExitCode = $LASTEXITCODE
} finally {
    & $subst "${driveLetter}:" /d | Out-Null
}
if ($ghidraExitCode -ne 0) { throw "Ghidra analysis/decompilation failed with exit code $ghidraExitCode" }
if (-not (Test-Path -LiteralPath $csvOutput -PathType Leaf)) { throw 'Ghidra did not create a function inventory CSV.' }
$functionCount = [Math]::Max(0, @(Import-Csv -LiteralPath $csvOutput).Count)
Write-Host "Ghidra discovered and processed $functionCount functions. The C-like output is pseudocode, not recovered source."
Write-Host "Function metadata: $csvOutput"
if ($ExportPseudocode) { Write-Host "Private pseudocode: $pseudocodeOutput" }
Write-Host "Ghidra project: $projectDir\$projectName"
Write-Host 'Do not commit the original executable, project database, inventory, or pseudocode. Use these local results to guide reviewed, evidence-backed source recovery.'
