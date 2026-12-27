# Instala el paquete en la maquina de compilacion, lo abre y guarda lo que se ve.
param(
  [Parameter(Mandatory)] [string] $Carpeta,
  [Parameter(Mandatory)] [string] $Resultados
)
$ErrorActionPreference = 'Stop'
New-Item -ItemType Directory -Force $Resultados | Out-Null

Import-Certificate "$Carpeta\Infobugs-prueba.cer" -CertStoreLocation Cert:\LocalMachine\TrustedPeople | Out-Null
Add-AppxPackage "$Carpeta\Infobugs-Soporte-prueba.msix"
$app = Get-AppxPackage Infobugs.Soporte.Prueba
if (-not $app) { throw 'El paquete no quedo instalado' }
$app | Format-List Name, Version, PackageFamilyName, SignatureKind, Status

Start-Process "shell:AppsFolder\$($app.PackageFamilyName)!App"
Start-Sleep 40

Add-Type -AssemblyName System.Windows.Forms, System.Drawing
$area = [Windows.Forms.Screen]::PrimaryScreen.Bounds
$imagen = New-Object Drawing.Bitmap $area.Width, $area.Height
[Drawing.Graphics]::FromImage($imagen).CopyFromScreen($area.Location, [Drawing.Point]::Empty, $area.Size)
$imagen.Save("$Resultados\pantalla.png")

$procesos = Get-CimInstance Win32_Process | Where-Object { $_.ExecutablePath -like "$($app.InstallLocation)*" }
$procesos | Format-List ProcessId, ExecutablePath, CommandLine
Get-ChildItem "$env:LOCALAPPDATA\Packages\$($app.PackageFamilyName)\LocalCache" -Recurse -Filter *.log |
  ForEach-Object { Copy-Item $_.FullName "$Resultados\$($_.Directory.Name)-$($_.Name)" }
Get-ChildItem $Resultados -Filter *.log | ForEach-Object { Write-Host "== $($_.Name)"; Get-Content $_.FullName | Write-Host }
if (-not $procesos) { throw 'La app se cerro sola despues de abrirla' }
if (-not (Get-Process -Id $procesos.ProcessId | Where-Object MainWindowTitle)) { throw 'La app no mostro ninguna ventana' }
$procesos | ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }
