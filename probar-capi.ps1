# Llama a un endpoint REST de CAPI con el token guardado por obtener-token-capi.ps1 (no imprime el token).
# Uso:  powershell -ExecutionPolicy Bypass -File .\Scripts\capi\probar-capi.ps1                                  -> GET /capi/health en local
#       ... -Ruta /capi/status                                                                             -> GET en local
#       ... -Metodo PUT -Ruta /capi/status -Cuerpo '{"enabled":true}'
#       ... -Metodo POST -Ruta /capi/events -CuerpoArchivo .\evento.json                                    -> cuerpo desde un archivo
#       Con 'powershell -File' las comillas de -Cuerpo se pierden: usar -CuerpoArchivo, o correr el script directo
#       (Set-ExecutionPolicy -Scope Process Bypass; .\Scripts\capi\probar-capi.ps1 -Cuerpo '{...}').
#       ... -Metodo POST -Ruta /capi/conversations
#       ... -Destino dinamico                                                                              -> https://tyba.biz/api-Dcapi
param(
    [ValidateSet('GET', 'POST', 'PUT', 'DELETE')][string]$Metodo = 'GET',
    [string]$Ruta = '/capi/health',
    [string]$Cuerpo = '',
    [string]$CuerpoArchivo = '',
    [ValidateSet('local', 'dinamico')][string]$Destino = 'local',
    [string]$TokenFile = ''
)
if (-not $TokenFile) { $TokenFile = Join-Path $env:USERPROFILE '.tyba\capi-test-token.txt' }
$base = if ($Destino -eq 'local') { 'http://localhost:3000' } else { 'https://tyba.biz/api-Dcapi' }
if (-not (Test-Path $TokenFile)) { Write-Host 'No hay token. Corre primero obtener-token-capi.ps1'; exit 1 }
$token = (Get-Content $TokenFile -Raw).Trim()
$parametros = @{ Uri = "$base$Ruta"; Method = $Metodo; Headers = @{ Authorization = $token }; TimeoutSec = 60 }
if ($CuerpoArchivo) { $Cuerpo = [IO.File]::ReadAllText((Resolve-Path $CuerpoArchivo), [Text.Encoding]::UTF8) }
if ($Cuerpo) { $parametros.Body = $Cuerpo; $parametros.ContentType = 'application/json' }
try {
    $r = Invoke-WebRequest @parametros -UseBasicParsing
    Write-Host ("$Metodo $Ruta ($Destino) -> HTTP " + $r.StatusCode)
    if ($r.Content) { Write-Host $r.Content }
} catch {
    $resp = $_.Exception.Response
    if ($resp) { Write-Host ("$Metodo $Ruta ($Destino) -> HTTP " + [int]$resp.StatusCode + ": " + $_.ErrorDetails.Message) }
    else { Write-Host ("No hay conexión con " + $base + " : " + $_.Exception.Message) }
    exit 1
}
