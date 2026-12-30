param(
    [string]$Target = "C:\Program Files (x86)\World of Warcraft\_xptr_\Interface\AddOns\PRIO",
    [switch]$Force
)

$ErrorActionPreference = "Stop"
$RepoRoot = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path

if (-not $Force) {
    $branch = (git -C $RepoRoot rev-parse --abbrev-ref HEAD).Trim()
    if ($branch -ne "ptr") {
        Write-Error "Current git branch is '$branch', not 'ptr'. Switch to 'ptr' or pass -Force."
        exit 1
    }
}

$excludeDirs = @(".git", "branding", "docs", "tests", "tools")
$excludeFiles = @(".gitignore", ".pkgmeta")

robocopy $RepoRoot $Target /MIR /XD $excludeDirs /XF $excludeFiles /NFL /NDL /NJH /NJS
# robocopy exit codes 0-7 indicate success (bits 0-2 are copied/extra/mismatched)
if ($LASTEXITCODE -ge 8) {
    Write-Error "robocopy failed with exit code $LASTEXITCODE"
    exit $LASTEXITCODE
}

Write-Host "Deployed PRIO (ptr) to $Target"
exit 0
