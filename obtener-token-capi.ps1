# Obtiene un JWT FUERTE (con OTP) de Tyba para probar CAPI y lo guarda en un archivo local (no se imprime en pantalla).
# Los endpoints de cliente exigen token fuerte: login con contraseña -> OTP -> /auth/client/strong-token.
# Uso:  powershell -ExecutionPolicy Bypass -File .\obtener-token-capi.ps1 -Email <usuario QA> [-SourceApp TYBA_APP|TYBA_APP_PE|TYBA_APP_CL] [-Canal email|whatsapp]
#       La app de origen depende del país del cliente: Colombia TYBA_APP, Perú TYBA_APP_PE, Chile TYBA_APP_CL.
#       Pide la contraseña y después el código OTP (con -Canal email llega al correo; si es yopmail, se lee en https://yopmail.com).
# Guarda el token en %USERPROFILE%\.tyba\capi-test-token.txt (fuera del repo) .
# Cuidado: 3 contraseñas incorrectas en 24 h exigen captcha y la siguiente bloquea temporalmente al usuario.
param(
    [Parameter(Mandatory = $true)][string]$Email,
    [string]$BaseUrl = 'https://tyba.biz/api-Dcapi',
    [string]$AppVersion = '26.0.0',
    [ValidateSet('TYBA_APP', 'TYBA_APP_PE', 'TYBA_APP_CL')][string]$SourceApp = 'TYBA_APP',
    [ValidateSet('email', 'whatsapp')][string]$Canal = 'email',
    [string]$TokenFile = ''
)
if (-not $TokenFile) { $TokenFile = Join-Path $env:USERPROFILE '.tyba\capi-test-token.txt' }
$ErrorActionPreference = 'Stop'

function Invoke-Tyba([string]$Paso, [string]$Ruta, [hashtable]$Cuerpo, [string]$Token) {
    $headers = @{}
    if ($Token) { $headers['Authorization'] = $Token }
    try {
        return Invoke-RestMethod -Uri "$BaseUrl/$Ruta" -Method Post -Headers $headers -Body ($Cuerpo | ConvertTo-Json -Depth 4) -ContentType 'application/json' -TimeoutSec 60
    } catch {
        $r = $_.Exception.Response
        if ($r) { Write-Host ("$Paso rechazado. HTTP " + [int]$r.StatusCode + ": " + $_.ErrorDetails.Message) }
        else { Write-Host ("$Paso - error de conexión: " + $_.Exception.Message) }
        exit 1
    }
}

# 1. Login con contraseña (token simple)
$secure = Read-Host -Prompt "Contraseña de $Email" -AsSecureString
$plain = [Runtime.InteropServices.Marshal]::PtrToStringBSTR([Runtime.InteropServices.Marshal]::SecureStringToBSTR($secure))
Write-Host "(la contraseña tiene $($plain.Length) caracteres; el backend acepta de 6 a 16)"
$login = Invoke-Tyba 'Login' 'auth/client/login' @{
    email = $Email; password = $plain
    session = @{ sourceApp = $SourceApp; os = 'Android'; appVersion = $AppVersion }
} $null
$plain = $null
if (-not $login.token) { Write-Host 'El login no devolvió token (puede pedir captcha o un segundo factor).'; exit 1 }
Write-Host 'Login OK (token simple).'

# 2. Enviar el OTP
$cuerpoOtp = if ($Canal -eq 'email') { @{ email = $true } } else { @{ whatsApp = $true } }
$null = Invoke-Tyba 'Envío del OTP' 'user/otp' $cuerpoOtp $login.token
Write-Host "Código OTP enviado por $Canal."

# 3. Validar el OTP
$codigo = Read-Host -Prompt 'Código OTP recibido (4 dígitos)'
$validacion = Invoke-Tyba 'Validación del OTP' 'user/otp/validate' @{ otp = [int]$codigo } $login.token
if (-not $validacion.token) { Write-Host 'La validación del OTP no devolvió identificador.'; exit 1 }

# 4. Token fuerte
$fuerte = Invoke-Tyba 'Token fuerte' 'auth/client/strong-token' @{ otpId = $validacion.token } $login.token
if (-not $fuerte.token) { Write-Host 'No se obtuvo el token fuerte.'; exit 1 }

$null = New-Item -ItemType Directory -Force (Split-Path $TokenFile)
[IO.File]::WriteAllText($TokenFile, $fuerte.token)
$p = $fuerte.token.Split('.')[1].Replace('-', '+').Replace('_', '/'); while ($p.Length % 4) { $p += '=' }
$claims = [Text.Encoding]::UTF8.GetString([Convert]::FromBase64String($p)) | ConvertFrom-Json
$exp = [DateTimeOffset]::FromUnixTimeSeconds($claims.exp).LocalDateTime
Write-Host "Token fuerte guardado en $TokenFile"
Write-Host "Grupos: $($claims.groups -join ', ')   País: $($claims.country)   Factor: $($claims.authFactor)   Vence: $exp"
Write-Host "Siguiente: powershell -ExecutionPolicy Bypass -File .\Scripts\capi\probar-capi.ps1  (o -Destino dinamico)"