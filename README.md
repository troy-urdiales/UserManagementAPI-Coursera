# Actividades 1, 2 y 3 · UserManagementAPI

En este proyecto desarrollé una API REST con ASP.NET Core y .NET 10 para gestionar usuarios de Recursos Humanos y TI en TechHive Solutions. Implementé operaciones CRUD, validación, autenticación y auditoría. Los datos se guardan en memoria y se reinician al detener la aplicación.

## Rúbrica de Coursera

| Criterio | Puntos | Evidencia |
|---|---:|---|
| Repositorio público | 5 | Pendiente de publicación y verificación de la URL |
| CRUD | 5 | Rutas GET, POST, PUT y DELETE en `Program.cs` |
| Copilot para depuración | 5 | Ejemplos ilustrativos en `Actividad2.md` y `Actividad3.md`. No se verificó uso directo, por lo que este criterio requiere evidencia real del estudiante si el evaluador la exige. |
| Validación | 5 | Reglas de nombre, correo, departamento y duplicados en `UserStore` |
| Middleware | 5 | Auditoría, errores y autenticación en `ApiMiddleware.cs` |

## Estructura

- `UserManagementAPI/` contiene la API.
- `PruebasServidor/` contiene un ejecutable de ensayo con un fallo controlado. No se publica como parte de la API.
- `Probar-API.ps1` ejecuta las pruebas HTTP y verifica la auditoría.
- `Medir-GET.ps1` mide latencia local de lectura.

## Ejecutar

Se requiere el SDK de .NET 10 o uno posterior compatible. Desde esta carpeta, en PowerShell, ejecuta

```powershell
$env:DOTNET_CLI_TELEMETRY_OPTOUT = '1'
$env:Auth__Token = [Convert]::ToHexString([System.Security.Cryptography.RandomNumberGenerator]::GetBytes(32))
dotnet run --project ./UserManagementAPI -- --urls http://localhost:5080
```

La API escucha en `http://localhost:5080`. Usa Ctrl+C para detenerla. El token se genera para esta sesión y debe tener al menos 32 caracteres sin espacios. No lo guardes en el código ni lo compartas. En otra terminal necesitarás el mismo valor de forma segura. En despliegues usa un gestor de secretos y HTTPS.

Para probar desde la misma terminal, detén la API y usa otra terminal con el secreto configurado, o abre una terminal adicional que herede la variable antes de iniciar la API. Ejemplo de solicitud

```powershell
Invoke-RestMethod http://localhost:5080/api/users -Headers @{ Authorization = "Bearer $env:Auth__Token" }
```

En Postman selecciona Bearer Token y usa el valor de `Auth__Token`. Consulta [Actividad3.md](Actividad3.md) para el orden del middleware y la auditoría.

## Probar por HTTP

Ejecuta `./Probar-API.ps1` con PowerShell 7. El script compila e inicia un servidor de pruebas con un token aleatorio. Comprueba respuestas y auditoría, incluido un fallo controlado. Ejecuta también `./Probar-API.ps1 -Production` para comprobar la API sin la ruta de fallo. Ambos procesos se detienen al terminar.

También puedes usar Postman con la dirección anterior.

| Método | Ruta | Resultado esperado |
|---|---|---|
| GET | `/api/users` | 200, lista de usuarios |
| GET | `/api/users/1` | 200 o 404 si no existe |
| POST | `/api/users` | 201, usuario creado |
| PUT | `/api/users/1` | 200, usuario actualizado, o 404 |
| DELETE | `/api/users/1` | 204 o 404 |

Todas las rutas de usuarios requieren autenticación. Para POST y PUT selecciona Body → raw → JSON y envía, por ejemplo

```json
{"name":"María Ruiz","email":"maria@techhive.example","department":"TI"}
```

El nombre es obligatorio y admite hasta 100 caracteres. El correo debe tener formato válido y ser único. El departamento debe ser `Recursos Humanos` o `TI`. Una entrada inválida devuelve 400 y un correo duplicado devuelve 409.

## Microsoft Copilot

Incluyo ejemplos ilustrativos de prompts y posibles sugerencias de Microsoft Copilot en [Actividad2.md](Actividad2.md) y [Actividad3.md](Actividad3.md). No cuento con evidencia de una sesión directa de Copilot.

## Verificación y alcance

Verifiqué la compilación y ejecuté las pruebas HTTP. La actividad 1 pasó 13 comprobaciones y la actividad 2 pasó 24. Consulto [Actividad2.md](Actividad2.md) para los hallazgos y la medición de GET, y [Actividad3.md](Actividad3.md) para la verificación final.

La API usa un token compartido y almacenamiento en memoria. No incluye base de datos ni permisos por usuario. Los registros iniciales son ejemplos y los cambios se pierden al reiniciar.

## Publicación en GitHub

Para publicar este repositorio local, instala GitHub CLI (`gh`), inicia sesión con `gh auth login` y ejecuta desde esta carpeta

```powershell
gh repo create UserManagementAPI-Coursera --public --source . --remote origin --push
gh repo view --web
```

Si el nombre ya existe, elige otro nombre disponible. Comprueba la URL sin iniciar sesión antes de entregarla. La publicación requiere autorización de la cuenta y no se ha verificado desde esta copia local.
