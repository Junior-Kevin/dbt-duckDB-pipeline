[CmdletBinding()]
param(
    [string]$SqlServer = 'JUNIOR',
    [string]$Database = 'Blue_canopy',
    [string]$DataRoot = $env:BLUE_CANOPY_DATA_ROOT,
    [switch]$SkipBronzeLoad,
    [switch]$DryRun
)

$ErrorActionPreference = 'Stop'
$projectDir = $PSScriptRoot
$dbtExe = Join-Path $projectDir '.venv\Scripts\dbt.exe'
$profilesDir = Join-Path $projectDir 'profiles'
$logDir = Join-Path $projectDir 'logs\orchestration'
$logPath = Join-Path $logDir ("pipeline_{0}.log" -f (Get-Date -Format 'yyyyMMdd_HHmmss'))
$mutex = [System.Threading.Mutex]::new($false, 'Local\BlueCanopyRetailPipeline')
$mutexAcquired = $false
$transcriptStarted = $false
$exitCode = 0

try {
    New-Item -ItemType Directory -Path $logDir -Force | Out-Null
    Start-Transcript -Path $logPath | Out-Null
    $transcriptStarted = $true

    try {
        $mutexAcquired = $mutex.WaitOne(0)
    }
    catch [System.Threading.AbandonedMutexException] {
        $mutexAcquired = $true
    }

    if (-not $mutexAcquired) {
        throw 'Another Blue Canopy pipeline run is already in progress.'
    }

    if (-not (Test-Path -LiteralPath $dbtExe -PathType Leaf)) {
        throw "dbt executable not found: $dbtExe"
    }
    if (-not (Test-Path -LiteralPath $profilesDir -PathType Container)) {
        throw "dbt profiles directory not found: $profilesDir"
    }

    if (-not $SkipBronzeLoad) {
        $sqlcmd = Get-Command -Name 'sqlcmd' -ErrorAction Stop
        if ([string]::IsNullOrWhiteSpace($DataRoot)) {
            throw 'Pass -DataRoot or set BLUE_CANOPY_DATA_ROOT before loading bronze.'
        }
        $escapedDataRoot = $DataRoot.Replace("'", "''")
        $loadQuery = "EXEC bronze.load_bronze_tables @data_root = N'$escapedDataRoot', @truncate_first = 1, @continue_on_error = 1;"

        Write-Host "Starting bronze load for $Database on $SqlServer."
        if ($DryRun) {
            Write-Host "[DRY RUN] sqlcmd -S $SqlServer -d $Database -E -b -r 1 -Q `"$loadQuery`""
        }
        else {
            & $sqlcmd.Source -S $SqlServer -d $Database -E -b -r 1 -Q $loadQuery
            if ($LASTEXITCODE -ne 0) {
                throw "Bronze load failed with sqlcmd exit code $LASTEXITCODE. dbt build was not started."
            }
        }
    }
    else {
        Write-Host 'Skipping bronze load; using the already-loaded bronze tables.'
    }

    Write-Host 'Starting dbt build.'
    if ($DryRun) {
        Write-Host "[DRY RUN] `"$dbtExe`" build --project-dir `"$projectDir`" --profiles-dir `"$profilesDir`""
    }
    else {
        & $dbtExe build --project-dir $projectDir --profiles-dir $profilesDir
        if ($LASTEXITCODE -ne 0) {
            throw "dbt build failed with exit code $LASTEXITCODE."
        }
    }

    Write-Host 'Pipeline completed successfully.'
}
catch {
    $exitCode = 1
    Write-Error -Message "Pipeline failed: $($_.Exception.Message)" -ErrorAction Continue
}
finally {
    if ($transcriptStarted) {
        Stop-Transcript | Out-Null
    }
    if ($mutexAcquired) {
        $mutex.ReleaseMutex()
    }
    $mutex.Dispose()
}

Write-Host "Log: $logPath"
exit $exitCode
