# Actividad 2 · Revisión de UserManagementAPI

## Hallazgos y cambios

- Revisé la validación existente de nombres, correos, departamentos y duplicados, así como las respuestas 404. Conservé las reglas y amplié las pruebas con espacios, longitud máxima y JSON incompleto.
- Añadí un manejador global para registrar errores inesperados y responder 500 con un identificador de seguimiento. Los errores de JSON mantienen la respuesta 400.
- Detecté que GET ordenaba y copiaba los usuarios en cada solicitud. Cambié la lectura para reutilizar una copia ordenada que se actualiza al escribir. La serialización sigue recorriendo la lista.

## Verificación

Desde esta carpeta, ejecuta `./Probar-API.ps1` con PowerShell 7. La prueba compila y comprueba los cinco tipos de operación HTTP, estados 200, 201, 204, 400, 404 y 409, y que la lista refleje las modificaciones. Resultado observado después de los cambios con el SDK instalado 11.0.101 y destino .NET 10: 0 errores, 0 advertencias y 24 comprobaciones correctas.

No se provocó una excepción interna real durante las pruebas HTTP. El comportamiento de 500 se configuró mediante el middleware estándar y queda pendiente de una prueba de fallo inducido.

## Rendimiento de GET

Ejecuta `./Medir-GET.ps1 -Etiqueta actual` para repetir la medición. Usa HTTP local, dos usuarios iniciales, 50 solicitudes de calentamiento y 500 solicitudes secuenciales con `HttpClient`.

| Versión | Media | Percentil 95 |
|---|---:|---:|
| Antes | 0,477 ms | 0,717 ms |
| Después | 0,459 ms | 0,665 ms |

Se realizó una medición por versión. La diferencia puede deberse al ruido del entorno. La reducción del trabajo de ordenación por lectura es verificable en el código. Para evaluar capacidad real hacen falta más datos, concurrencia y varias repeticiones.

## Sugerencias simuladas de Microsoft Copilot

Presento estos ejemplos como simulaciones educativas. No los ejecuté en Microsoft Copilot ni representan evidencia de una sesión real.

| Prompt simulado | Sugerencia posible y aplicación |
|---|---|
| Revisa la validación de nombres y correos en esta API. | Mantener la validación existente y probar espacios, correos inválidos y duplicados. |
| ¿Cómo responder ante excepciones inesperadas en ASP.NET Core? | Incorporar el middleware de excepciones y evitar exponer detalles internos. |
| Revisa el coste de GET al listar usuarios. | Reutilizar una copia ordenada y actualizarla al escribir. Medir antes y después. |

Los cambios se contrastaron con el código y las pruebas indicadas. Los datos siguen en memoria y se pierden al reiniciar.
