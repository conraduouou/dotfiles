$ErrorActionPreference = "Stop"

# this particular code can be removed if the following PR is resolved:
# https://github.com/charmbracelet/gum/pull/1142
$env:CLICOLOR_FORCE = 1

###############################################################################
# Paths
###############################################################################

$Repo = Split-Path -Parent $MyInvocation.MyCommand.Path

###############################################################################
# Helpers
###############################################################################

function Test-Gum {

    if (-not (Get-Command gum -ErrorAction SilentlyContinue)) {
        Write-Error "This uninstall script uses $(Write-GumStyle "gum") to select plugins to remove."
        Write-Error "Ensure it is installed before using this script."
        throw
    }
}

function Unlink {
    param(
        [string]$Destination
    )

    if (-not (Test-Path $Destination)) {
        return
    }

    $Item = Get-Item $Destination

    # Only remove symbolic links
    if (-not $Item.LinkType) {
        Write-GumStyleFade "Skipped $Destination"
        return
    }

    $RepoPath = (Resolve-Path $Repo).Path
    $TargetPath = (Resolve-Path $Item.Target).Path

    if (-not $TargetPath.StartsWith($RepoPath, [System.StringComparison]::OrdinalIgnoreCase)) {
        Write-GumStyleFade "Skipped $Destination"
        return
    }

    Remove-Item $Destination -Force

    Write-Host "Removed $(Write-GumStyle $Destination)"
}

function Uninstall-Manifest {
    param(
        [string]$Manifest
    )

    Get-Content (Join-Path $Repo "manifest\$Manifest") | ForEach-Object {

        $Line = $_.Trim()

        if ($Line -eq "") {
            return
        }

        if ($Line.StartsWith("#")) {
            return
        }

        $Source, $Target = $Line.Split('|')

        $Source = $Source.Trim()
        $Target = $Target.Trim()

        if ($Source -eq "" -or $Target -eq "") {
            return
        }

        Unlink (Join-Path $HOME $Target)
    }
}

function Uninstall-Packages {

    $ChocoList = choco list | ForEach-Object { ($_ -split " ")[0] }

    $Packages = Get-Content (Join-Path $Repo "Chocolateyfile") | ForEach-Object {
        $Package = $_.Trim()
        
        if ($ChocoList -contains $Package -and $Package -ne "gum") {
            return $Package
        }
    }

    $Header = "Choose packages to uninstall (this will remove them when you proceed)"
    $PackagesToRemove = gum choose --no-limit --header "$HEADER" $Packages

    Write-Host ""

    if ([string]::IsNullOrEmpty($PackagesToRemove)) {
        return
    }

    Write-Host "Removing $(Write-GumStyle "packages")..."

    $PackagesToRemove | ForEach-Object {
        $Package = $_.Trim()
        choco uninstall $Package -y
    }

}

function Remove-GitInclude {

    $GitConfig = Join-Path $HOME ".gitconfig"

    if (-not (Test-Path $GitConfig)) {
        Write-GumStyleFade "Git include already removed."
        return
    }

    $Content = Get-Content $GitConfig

    $Output = @()

    $Skip = $false

    foreach ($Line in $Content) {

        if ($Line -eq "# >>> dotfiles install >>>") {
            $Output = $Output | Select-Object -SkipLast 1
            $Skip = $true
            continue
        }

        if ($Line -eq "# <<< dotfiles install <<<") {
            $Skip = $false
            continue
        }

        if (-not $Skip) {
            $Output += $Line
        }
    }

    Set-Content $GitConfig $Output

    Write-Host "Removed $(Write-GumStyle "Git include")."
}

function Remove-StarshipFile {

    $StarshipFile = Join-Path $HOME ".config/starship.toml"

    if (-not (Test-Path $StarshipFile)) {
        Write-GumStyleFade "Starship file already removed."
        return
    }

    Remove-Item $StarshipFile -ErrorAction SilentlyContinue
    Write-Host "Removed $(Write-GumStyle "Starship file")."
}

function Remove-VimPlug {

    $PlugFile = Join-Path $HOME "vimfiles/autoload/plug.vim"

    if (-not (Test-Path $PlugFile)) {
        Write-GumStyleFade "plug.vim already removed."
        return
    }

    Remove-Item $PlugFile -ErrorAction SilentlyContinue
    Write-Host "Removed $(Write-GumStyle "plug.vim file")."
}

function Remove-Gum {
    
    if (-not (gum confirm "Remove gum as well?")) {
        return
    }
    
    if (-not (gum confirm "Really?")) {
        return
    }

    if (-not (gum confirm "Are you reeeeeally sure? Gum is a GREAT package...")) {
        return
    }

    Write-GumStyleFade "Okay...."

    choco uninstall gum -y
    Write-Host ""
}

function Write-GumStyle {

    param(
        [string] $Text,
        [string] $Color
    )

    gum style --foreground "$([string]::IsNullOrEmpty(($Color)) ? 212 : $Color)" "$Text"
}

function Write-GumStyleFade {
    
    param(
        [string] $Text,
        [string] $Color
    )

    gum style --foreground "$([string]::IsNullOrEmpty(($Color)) ? 241 : $Color)" "$Text"
}

###############################################################################
# Uninstall
###############################################################################

function Main {

    Test-Gum

    Start-Sleep 3

    gum style --border double --border-foreground 212 --padding "1 6" "Remove-INATOR!"
    Write-Host ""

    Uninstall-Packages
    Write-Host ""

    Uninstall-Manifest "common.manifest"
    Write-Host ""

    # Remove plug.vim first before unlinking vim directory
    Remove-VimPlug
    Write-Host ""

    Uninstall-Manifest "windows.manifest"
    Write-Host ""

    Remove-GitInclude
    Remove-StarshipFile
    Write-Host ""
    
    Remove-Gum
    Write-Host ""

    Write-Host "Done!"
    Write-Host ""
}

Main
