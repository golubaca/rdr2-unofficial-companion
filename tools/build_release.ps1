# Builds the GitHub release files into dist/: the plugin .asi, the signed Android APK and the web dashboard zip.
# Needs Rust (MSVC), JDK 17, the Android SDK and android/keystore.properties.
# Not 'Stop': Windows PowerShell turns cargo's and gradle's progress on stderr into errors. Steps check $LASTEXITCODE instead.
$PSDefaultParameterValues['*:ErrorAction'] = 'Stop'
$root = Split-Path $PSScriptRoot
$dist = Join-Path $root 'dist'
New-Item -ItemType Directory -Force $dist | Out-Null

# RUSTFLAGS replaces plugin/.cargo/config.toml, so crt-static is repeated here.
# The remap and PDBALTPATH keep this PC's user folder out of the DLL.
$env:RUSTFLAGS = "-C target-feature=+crt-static --remap-path-prefix=$env:USERPROFILE=~ -C link-arg=/PDBALTPATH:%_PDB%"
cargo build --release --manifest-path "$root\plugin\Cargo.toml"
if ($LASTEXITCODE) { throw 'plugin build failed' }
Remove-Item Env:RUSTFLAGS
Copy-Item "$root\plugin\target\release\rdr2_companion.dll" "$dist\rdr2_companion.asi" -Force

if (-not (Test-Path "$root\android\keystore.properties")) { throw 'android/keystore.properties is missing; see README "Releasing"' }
Push-Location "$root\android"
try { .\gradlew.bat assembleRelease; if ($LASTEXITCODE) { throw 'APK build failed' } } finally { Pop-Location }
Copy-Item "$root\android\app\build\outputs\apk\release\app-release.apk" "$dist\rdr2-companion.apk" -Force

Compress-Archive -Path "$root\web\*" -DestinationPath "$dist\rdr2-companion-dashboard.zip" -Force

# Fail if this PC's user name leaked into the plugin.
$user = [IO.Path]::GetFileName($env:USERPROFILE)
if (Select-String -Path "$dist\rdr2_companion.asi" -Pattern $user -SimpleMatch -Quiet) { throw "the .asi still contains '$user'" }
Get-ChildItem $dist | Select-Object Name, Length
