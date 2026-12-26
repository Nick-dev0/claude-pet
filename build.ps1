# Prueft, baut und startet die Figur neu. Kontaktblatt aller Posen: %TEMP%\ClaudePet\posen.png
param([switch]$NurPruefen)
$ErrorActionPreference = 'Stop'
$net = "$env:WINDIR\Microsoft.NET\Framework64\v4.0.30319"
$tmp = "$env:TEMP\ClaudePet"
$exe = "$PSScriptRoot\ClaudePet.exe"
New-Item -ItemType Directory -Force $tmp | Out-Null
$common = '/nologo', '/codepage:65001', '/optimize+', "/lib:$net\WPF", '/r:PresentationFramework.dll,PresentationCore.dll,WindowsBase.dll,System.Xaml.dll', "$PSScriptRoot\Figure.cs", "$PSScriptRoot\Brain.cs", "$PSScriptRoot\Tools.cs"

& "$net\csc.exe" /target:exe "/out:$tmp\Check.exe" $common "$PSScriptRoot\Check.cs"
if ($LASTEXITCODE) { exit 1 }
& "$tmp\Check.exe" "$tmp\posen.png"
if ($LASTEXITCODE) { exit 1 }
& "$net\csc.exe" /target:winexe "/out:$tmp\ClaudePet.exe" $common "$PSScriptRoot\ClaudePet.cs"
if ($LASTEXITCODE -or $NurPruefen) { exit $LASTEXITCODE }

Get-Process ClaudePet -ErrorAction SilentlyContinue | Stop-Process -Force -PassThru | Wait-Process
# Die EXE ist kurz belegt, solange sie sich beendet oder ein Hook sie gerade aufruft.
for ($i = 0; ; $i++) {
    try { Copy-Item "$tmp\ClaudePet.exe" $exe; break } catch { if ($i -ge 25) { throw }; Start-Sleep -Milliseconds 200 }
}
explorer.exe $exe
