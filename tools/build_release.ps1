# Builds a GitHub release into dist/. Rebuilds only the components you name; the other files are copied
# from the latest GitHub release, so every release carries the current .asi, APK and dashboard.
#
#   .\tools\build_release.ps1 -Component android -Changes "Fixes the map freezing after reconnect."
#   .\tools\build_release.ps1 -Component plugin,android -Changes "..." -Publish
#
# Bump the component's version first (plugin/Cargo.toml; android/app/build.gradle.kts versionName and versionCode).
# The dashboard ships with the plugin. iOS goes through TestFlight, not GitHub.
# Needs Rust (MSVC), JDK 17, the Android SDK, android/keystore.properties and gh.
param(
    [Parameter(Mandatory)][ValidateSet('plugin', 'android')][string[]]$Component,
    [Parameter(Mandatory)][string]$Changes,
    [switch]$Publish
)
# Not 'Stop': Windows PowerShell turns cargo's and gradle's progress on stderr into errors. Steps check $LASTEXITCODE instead.
$PSDefaultParameterValues['*:ErrorAction'] = 'Stop'
$repo = 'golubaca/rdr2-unofficial-companion'
$root = Split-Path $PSScriptRoot
$dist = Join-Path $root 'dist'

$versions = @{
    plugin  = [regex]::Match((Get-Content "$root\plugin\Cargo.toml" -Raw), '(?m)^version = "([^"]+)"').Groups[1].Value
    android = [regex]::Match((Get-Content "$root\android\app\build.gradle.kts" -Raw), 'versionName = "([^"]+)"').Groups[1].Value
}
$tag = ($Component | ForEach-Object { "$_-$($versions[$_])" }) -join '-'
gh release view $tag --repo $repo *> $null
if ($LASTEXITCODE -eq 0) { throw "release $tag already exists; bump the version first" }

if (Test-Path $dist) { Remove-Item $dist -Recurse -Force }
New-Item -ItemType Directory $dist | Out-Null

if ($Component -contains 'plugin') {
    # RUSTFLAGS replaces plugin/.cargo/config.toml, so crt-static is repeated here.
    # The remap and PDBALTPATH keep this PC's user folder out of the DLL.
    $env:RUSTFLAGS = "-C target-feature=+crt-static --remap-path-prefix=$env:USERPROFILE=~ -C link-arg=/PDBALTPATH:%_PDB%"
    cargo build --release --manifest-path "$root\plugin\Cargo.toml"
    $failed = $LASTEXITCODE
    Remove-Item Env:RUSTFLAGS
    if ($failed) { throw 'plugin build failed' }
    Copy-Item "$root\plugin\target\release\rdr2_companion.dll" "$dist\rdr2_companion.asi"
    Compress-Archive -Path "$root\web\*" -DestinationPath "$dist\rdr2-companion-dashboard.zip"

    # Fail if this PC's user name leaked into the plugin.
    $user = [IO.Path]::GetFileName($env:USERPROFILE)
    if (Select-String -Path "$dist\rdr2_companion.asi" -Pattern $user -SimpleMatch -Quiet) { throw "the .asi still contains '$user'" }
} else {
    gh release download --repo $repo --dir $dist --pattern rdr2_companion.asi --pattern rdr2-companion-dashboard.zip
    if ($LASTEXITCODE) { throw 'could not download the current plugin from the latest release' }
}

if ($Component -contains 'android') {
    if (-not (Test-Path "$root\android\keystore.properties")) { throw 'android/keystore.properties is missing; see README "Releasing"' }
    Push-Location "$root\android"
    try { .\gradlew.bat assembleRelease; if ($LASTEXITCODE) { throw 'APK build failed' } } finally { Pop-Location }
    Copy-Item "$root\android\app\build\outputs\apk\release\app-release.apk" "$dist\rdr2-companion.apk"
} else {
    gh release download --repo $repo --dir $dist --pattern rdr2-companion.apk
    if ($LASTEXITCODE) { throw 'could not download the current APK from the latest release' }
}

# shortcut: versions of unchanged parts come from the source files, which is right as long as a version is only bumped in the release that ships it.
$line = { param($name, $label) if ($Component -contains $name) { "- **$label $($versions[$name])** (new)" } else { "- $label $($versions[$name]) (unchanged)" } }
$sums = @(Get-ChildItem $dist -File | ForEach-Object { "$((Get-FileHash $_.FullName -Algorithm SHA256).Hash.ToLower())  $($_.Name)" })
$notes = @"
$Changes

**Versions in this release**
$(& $line plugin 'Plugin and dashboard')
$(& $line android 'Android app')

Download ``rdr2_companion.asi`` (plugin, needs [Script Hook RDR2](http://www.dev-c.com/rdr2/scripthookrdr2/)), ``rdr2-companion.apk`` (Android 8.0+) and ``rdr2-companion-dashboard.zip`` (browser dashboard). Install steps are in the [README](https://github.com/$repo#install-players). Story Mode only.

Unofficial fan project, not affiliated with Rockstar Games or Take-Two Interactive.

**SHA-256**
``````
$($sums -join "`n")
``````
"@
[IO.File]::WriteAllText("$dist\notes.md", $notes)  # UTF-8 without the BOM that Set-Content adds

Get-ChildItem $dist | Select-Object Name, Length
if ($Publish) {
    $files = Get-ChildItem $dist -File -Exclude notes.md | ForEach-Object FullName
    gh release create $tag @files --repo $repo --target main --title $tag --notes-file "$dist\notes.md"
    if ($LASTEXITCODE) { throw 'gh release create failed' }
} else {
    "Release $tag is ready in dist/. Check dist/notes.md, then run again with -Publish."
}
