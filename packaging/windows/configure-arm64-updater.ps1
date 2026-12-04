param(
    [Parameter(Mandatory)][string] $Source,
    [Parameter(Mandatory)][string] $PublicKey
)

$ErrorActionPreference = 'Stop'
$sourcePath = (Resolve-Path -LiteralPath $Source).Path
$updates = Join-Path $sourcePath 'src/updates.rs'
$keyPath = Join-Path $sourcePath 'assets/zeus-arm64-update-public-key.hex'
$key = (Get-Content -LiteralPath $PublicKey -Raw).Trim()
if ($key -cnotmatch '\A[0-9a-f]{64}\z') {
    throw 'The fork update key must be exactly 64 lowercase hexadecimal characters.'
}

# Match only the configuration fields. Upstream may add documentation or
# options next to them without changing the fork's release channel.
function Replace-Field([string] $SourceText, [string] $Field, [string] $Value) {
    $pattern = '(?m)^(?<indent>[ \t]*)' + [regex]::Escape($Field) + '(?=\r?$)'
    $found = [regex]::Matches($SourceText, $pattern)
    if ($found.Count -ne 1) {
        throw "Expected one updater configuration field matching '$Field', found $($found.Count)."
    }
    return [regex]::Replace($SourceText, $pattern, ('${indent}' + $Value))
}

$code = Get-Content -LiteralPath $updates -Raw
$code = Replace-Field $code 'publisher_key: Some(include_str!("../assets/zeus-update-public-key.hex")),' 'publisher_key: Some(include_str!("../assets/zeus-arm64-update-public-key.hex")),'
$code = Replace-Field $code '"ItIsNotKeshav/Zeus",' '"emmarrem/Zeus-Windows-Arm64",'
# This fork uses its own key. Never inherit upstream's rotation keys.
if ($code -cmatch '(?m)^[ \t]*additional_publisher_keys:') {
    $code = Replace-Field $code 'additional_publisher_keys: NEXT_PUBLISHER_KEYS,' 'additional_publisher_keys: &[],'
}
Copy-Item -LiteralPath $PublicKey -Destination $keyPath
[IO.File]::WriteAllText($updates, $code)
