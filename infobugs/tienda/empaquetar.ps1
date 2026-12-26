# Arma el paquete MSIX de prueba a partir de la carpeta del programa ya compilado.
# La firma usa un certificado temporal: la clave privada se borra al terminar.
param(
  [Parameter(Mandatory)] [string] $Programa,
  [Parameter(Mandatory)] [string] $Salida,
  [Parameter(Mandatory)] [string] $Version
)
$ErrorActionPreference = 'Stop'

function Ejecutar([string] $exe, [string[]] $argumentos) {
  & $exe @argumentos
  if ($LASTEXITCODE -ne 0) { throw "$(Split-Path $exe -Leaf) termino con codigo $LASTEXITCODE" }
}

$sdk = Get-ChildItem "${env:ProgramFiles(x86)}\Windows Kits\10\bin\10.*\x64\makeappx.exe" |
  Sort-Object { [version] $_.Directory.Parent.Name } | Select-Object -Last 1
if (-not $sdk) { throw 'No se encontro makeappx.exe (Windows SDK)' }
$sdk = $sdk.DirectoryName

$paquete = Join-Path ([IO.Path]::GetTempPath()) 'infobugs-msix'
Remove-Item $paquete -Recurse -Force -ErrorAction SilentlyContinue
Copy-Item $Programa $paquete -Recurse
Copy-Item "$PSScriptRoot\Assets" $paquete -Recurse

# La Store no admite controladores ni archivos que la app no usa.
foreach ($sobrante in 'usbmmidd_v2', 'dylib_virtual_display.dll', 'WindowInjection.dll', 'RuntimeBroker_rustdesk.exe') {
  $ruta = Join-Path $paquete $sobrante
  if (Test-Path $ruta) { Remove-Item $ruta -Recurse -Force; Write-Host "Quitado: $sobrante" }
}
$controladores = Get-ChildItem $paquete -Recurse -Include *.sys, *.inf, *.cat
if ($controladores) { throw "Quedan controladores en el paquete: $($controladores.Name -join ', ')" }

# Bibliotecas de Visual C++ junto al programa, para equipos que no las tienen.
$vs = & "${env:ProgramFiles(x86)}\Microsoft Visual Studio\Installer\vswhere.exe" -latest -products * -property installationPath
$crt = Get-ChildItem "$vs\VC\Redist\MSVC\*\x64\Microsoft.VC*.CRT" -Directory | Sort-Object FullName | Select-Object -Last 1
if (-not $crt) { throw 'No se encontraron las bibliotecas de Visual C++' }
foreach ($dll in 'msvcp140.dll', 'vcruntime140.dll', 'vcruntime140_1.dll') {
  if (-not (Test-Path "$paquete\$dll")) { Copy-Item "$($crt.FullName)\$dll" $paquete }
}

(Get-Content "$PSScriptRoot\AppxManifest.xml" -Raw -Encoding utf8).Replace('@VERSION@', $Version) |
  Set-Content "$paquete\AppxManifest.xml" -Encoding utf8

$pri = Join-Path ([IO.Path]::GetTempPath()) 'infobugs-pri.xml'
Ejecutar "$sdk\makepri.exe" @('createconfig', '/cf', $pri, '/dq', 'es-CL', '/pv', '10.0.0', '/o')
# Un solo resources.pri: sin esto makepri lo divide por escala, y solo sirve para paquetes separados.
[xml] $configuracion = Get-Content $pri
$configuracion.resources.packaging | ForEach-Object { [void] $_.ParentNode.RemoveChild($_) }
$configuracion.Save($pri)
Ejecutar "$sdk\makepri.exe" @('new', '/pr', $paquete, '/cf', $pri, '/mn', "$paquete\AppxManifest.xml", '/of', "$paquete\resources.pri", '/o')

New-Item -ItemType Directory -Force $Salida | Out-Null
$msix = Join-Path $Salida 'Infobugs-Soporte-prueba.msix'
Ejecutar "$sdk\makeappx.exe" @('pack', '/d', $paquete, '/p', $msix, '/o')

$certificado = New-SelfSignedCertificate -Type Custom -Subject 'CN=Infobugs Prueba' -KeyUsage DigitalSignature `
  -FriendlyName 'Infobugs prueba' -CertStoreLocation 'Cert:\CurrentUser\My' -NotAfter (Get-Date).AddMonths(3) `
  -TextExtension @('2.5.29.37={text}1.3.6.1.5.5.7.3.3', '2.5.29.19={text}')
try {
  Ejecutar "$sdk\signtool.exe" @('sign', '/fd', 'SHA256', '/sha1', $certificado.Thumbprint, $msix)
  Export-Certificate -Cert $certificado -FilePath (Join-Path $Salida 'Infobugs-prueba.cer') | Out-Null
} finally {
  Remove-Item "Cert:\CurrentUser\My\$($certificado.Thumbprint)" -DeleteKey
}
