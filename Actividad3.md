# Actividad 3 · Seguridad y auditoría

## Flujo de una solicitud

1. `AuditMiddleware` envuelve el resto de la solicitud y registra método, ruta, estado e identificador al finalizar.
2. `ErrorMiddleware` captura excepciones inesperadas antes de enviar la respuesta y devuelve JSON 500 sin detalles internos.
3. La autenticación comprueba el token Bearer. El prefijo `/api/users` se protege antes del enrutamiento para que incluso un POST sin tipo de contenido reciba 401 si falta el token.
4. El enrutador selecciona la operación y la autorización exige una identidad autenticada. La operación valida los datos y responde.
5. El control de estados sin cuerpo añade el JSON de error. Al volver por la cadena, la auditoría observa también los rechazos y errores.

El registro queda por fuera de errores y autenticación porque estos componentes pueden terminar la solicitud sin llamar al siguiente. La protección previa del prefijo y la autorización del grupo cubren tanto el rechazo temprano como las operaciones seleccionadas.

## Configuración

Consulta el inicio rápido en [README.md](README.md). `Auth__Token` corresponde a la clave de configuración `Auth:Token`. La aplicación no inicia si falta o tiene menos de 32 caracteres o contiene espacios. Genera un secreto aleatorio, mantenlo fuera del repositorio y configura el mismo valor en el cliente. Los scripts generan un secreto temporal para su proceso de prueba.

La comparación usa hashes SHA-256 de longitud fija y una comparación de tiempo constante. Este token compartido es apropiado para la demostración local. Para producción se necesitan HTTPS, gestión y rotación de secretos, identidad individual y permisos por rol.

## Respuestas y registros

Los errores contienen `status`, `message`, `traceId` y `errors`. El último campo puede incluir errores de validación. La cabecera `X-Request-ID` permite correlacionar la respuesta con la auditoría.

La auditoría escribe una línea JSON con prefijo `AUDIT` en la salida estándar. Incluye método, ruta, estado y `traceId`. Se excluyen consultas, cabeceras y cuerpos. La ruta puede contener identificadores, por lo que el acceso y la retención de registros deben controlarse. La salida estándar no ofrece almacenamiento duradero por sí sola.

## Pruebas ejecutadas

Desde esta carpeta, con PowerShell 7 y SDK compatible con .NET 10

```powershell
./Probar-API.ps1 -Production
./Probar-API.ps1
```

Ambas ejecuciones compilaron con 0 errores y 0 advertencias. La primera pasó 27 comprobaciones HTTP y de auditoría en la API de producción. Confirmó que la ruta de fallo devuelve 404. La segunda pasó 28 en un servidor de ensayo que reutiliza la aplicación y añade una ruta de fallo autenticada. Esa ruta provoca una excepción controlada y devuelve 500 sin exponer su detalle privado. Solo existe en el ejecutable `PruebasServidor`.

Se comprobaron CRUD con token válido, ausencia y token inválido con 401, validación 400, duplicados 409 y recursos inexistentes 404. Cada respuesta comprobada se correlacionó con una única entrada de auditoría por identificador, método, ruta y estado. Se verificó el formato JSON de los errores. Los datos siguen en memoria y se reinician al detener el servidor.

## Sugerencias simuladas de Microsoft Copilot

No se verificó uso directo de Microsoft Copilot. Los siguientes ejemplos son simulaciones educativas y no evidencias de una sesión real.

| Prompt simulado | Sugerencia posible |
|---|---|
| ¿Cómo auditar solicitudes rechazadas por autenticación? | Colocar auditoría alrededor de errores y autenticación. |
| ¿Cómo proteger la API con un token local? | Leer un secreto de configuración y comparar sin exponerlo. |
| ¿Cómo probar errores sin publicar una ruta peligrosa? | Usar un ejecutable de pruebas separado con una excepción controlada. |
