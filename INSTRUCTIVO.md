# Cómo generar un token de usuario para probar CAPI

## Qué necesitas
- Windows con PowerShell (el que viene instalado alcanza).
- Un usuario QA de Tyba y su contraseña (te los pasa Bruno por un canal privado).
- Acceso al buzón del usuario QA. Si es de yopmail, se abre en https://yopmail.com escribiendo el correo.
- No hace falta AWS, Docker ni los repos de Tyba.

## Pasos
1. Descomprime el zip en una carpeta, por ejemplo `C:\capi-token`.
2. Abre PowerShell en esa carpeta.
3. Corre (cambia el correo y la app según el país del usuario: Colombia `TYBA_APP`, Perú `TYBA_APP_PE`, Chile `TYBA_APP_CL`):

   ```
   powershell -ExecutionPolicy Bypass -File .\obtener-token-capi.ps1 -Email usuario@yopmail.com -SourceApp TYBA_APP_PE
   ```

4. Escribe la contraseña cuando la pida (no se ve al escribir).
5. Abre el buzón del usuario, copia el código de 4 dígitos y pégalo en la terminal.
6. Al terminar dice "Token fuerte guardado en ..." y muestra los grupos (debe incluir `CLIENT`), el país y cuándo vence.

El token queda en `%USERPROFILE%\.tyba\capi-test-token.txt`. El script no lo imprime en pantalla. Ábrelo con el Bloc de notas y copia su contenido. Se usa como valor del header `Authorization`, sin la palabra `Bearer`.

## Probar que funciona
```
powershell -ExecutionPolicy Bypass -File .\probar-capi.ps1 -Destino dinamico -Ruta /capi/health
```
Debe responder `HTTP 200`. Para el score de ansiedad: `-Ruta /capi/anxiety` (solo responde si esa rama ya está desplegada en el ambiente).

## Cuidados
- Tres contraseñas incorrectas en 24 h piden captcha, y la siguiente bloquea al usuario un tiempo. Si falla, revisa antes de reintentar.
- El token caduca. Cuando venza, repite los pasos.
- Es una credencial: no lo pegues en chats públicos, tickets ni repos.
- El token es del ambiente de pruebas (`https://tyba.biz/api-Dcapi`). No sirve en producción.
