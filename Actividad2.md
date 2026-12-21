# Actividad 2 · Revisión de UserManagementAPI

## Hallazgos y cambios

- La versión inicial ya validaba nombres vacíos, formato de correo, departamento y duplicados. También devolvía 404 para IDs inexistentes. Se conservaron estas reglas y se ampliaron las pruebas con espacios, longitud máxima, JSON incompleto y duplicados sin distinguir mayúsculas.
- No había un manejador global de excepciones. Se añadió el middleware de ASP.NET Core para registrar errores inesperados y responder 500 con un identificador de seguimiento, sin revelar detalles internos. Los errores de JSON se mantienen como respuestas 400.
- GET ordenaba y copiaba todos los usuarios dentro de un bloqueo en cada solicitud. Ahora lee una copia ordenada publicada al crear, actualizar o eliminar. Los registros son inmutables y cada modificación publica una nueva copia. La serialización sigue recorriendo la lista y las escrituras ahora tienen el coste de reconstruirla.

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

Estos ejemplos son simulaciones educativas. No se ejecutaron en Microsoft Copilot ni representan evidencia de su uso.

| Prompt simulado | Sugerencia posible y aplicación |
|---|---|
| Revisa la validación de nombres y correos en esta API. | Mantener la validación existente y probar espacios, correos inválidos y duplicados. |
| ¿Cómo responder ante excepciones inesperadas en ASP.NET Core? | Incorporar el middleware de excepciones y evitar exponer detalles internos. |
| Revisa el coste de GET al listar usuarios. | Reutilizar una copia ordenada y actualizarla al escribir. Medir antes y después. |

Los cambios se contrastaron con el código y las pruebas indicadas. Los datos siguen en memoria y se pierden al reiniciar.
