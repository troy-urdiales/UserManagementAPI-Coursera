# Actividad 2 · Revisión de UserManagementAPI

## Hallazgos y cambios

- Revisé la validación existente de nombres, correos, departamentos y duplicados, así como las respuestas 404. Conservé las reglas y amplié las pruebas con espacios, longitud máxima y JSON incompleto.
- Añadí un manejador global para registrar errores inesperados y responder 500 con un identificador de seguimiento. Los errores de JSON mantienen la respuesta 400.
- Detecté que GET ordenaba y copiaba los usuarios en cada solicitud. Cambié la lectura para reutilizar una copia ordenada que se actualiza al escribir. La serialización sigue recorriendo la lista.

## Verificación

Desde esta carpeta, ejecuta `./Probar-API.ps1` con PowerShell 7. La prueba compila y comprueba los cinco tipos de operación HTTP, estados 200, 201, 204, 400, 404 y 409, y que la lista refleje las modificaciones. Resultado observado después de los cambios con el SDK instalado 11.0.101 y destino .NET 10: 0 errores, 0 advertencias y 24 comprobaciones correctas.

En esta etapa configuré la respuesta 500. En la actividad 3 comprobé su comportamiento mediante un fallo controlado.

## Rendimiento de GET

Ejecuta `./Medir-GET.ps1 -Etiqueta actual` para repetir la medición. Usa HTTP local, dos usuarios iniciales, 50 solicitudes de calentamiento y 500 solicitudes secuenciales con `HttpClient`.

| Versión | Media | Percentil 95 |
|---|---:|---:|
| Antes | 0,477 ms | 0,717 ms |
| Después | 0,459 ms | 0,665 ms |

Se realizó una medición por versión. La diferencia puede deberse al ruido del entorno. La reducción del trabajo de ordenación por lectura es verificable en el código. Para evaluar capacidad real hacen falta más datos, concurrencia y varias repeticiones.

Los cambios se contrastaron con el código y las pruebas indicadas. Los datos siguen en memoria y se pierden al reiniciar.
