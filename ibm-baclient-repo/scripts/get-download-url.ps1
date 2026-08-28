# IBM Storage Protect BA Client – Windows-Download-URL ermitteln
# Verwendung in Installations-Skripten:
#   $url = .\get-download-url.ps1
#   Start-BitsTransfer -Source $url -Destination ".\ibm-baclient.exe"

$ManifestUrl = "https://git-pub.comramo.net/IN/IBM-ISP-BA-Client/raw/branch/main/manifest.json"

$manifest = Invoke-RestMethod -Uri $ManifestUrl -UseBasicParsing
$win = $manifest.platforms.windows

if (-not $win) {
    Write-Error "Windows-Plattform nicht im Manifest gefunden."
    exit 1
}

Write-Host "IBM SP BA Client v$($win.version) verfügbar" -ForegroundColor Green
Write-Host "Datei:       $($win.filename)"
Write-Host "Download:    $($win.download_url)"
Write-Host "SHA256:      $($win.sha256_url)"

# Download-URL zurückgeben (für Pipe-Verwendung)
return $win.download_url
