using System.Security.Claims;
using System.Security.Cryptography;
using System.Text;
using System.Text.Encodings.Web;
using System.Text.Json;
using Microsoft.AspNetCore.Authentication;
using Microsoft.Extensions.Options;

public sealed class TokenSecret
{
    private readonly byte[] hash;
    public TokenSecret(string token) => hash = SHA256.HashData(Encoding.UTF8.GetBytes(token));
    public bool Matches(string candidate) => CryptographicOperations.FixedTimeEquals(
        hash, SHA256.HashData(Encoding.UTF8.GetBytes(candidate)));
}

public sealed class TokenAuthentication(
    IOptionsMonitor<AuthenticationSchemeOptions> options, ILoggerFactory logger, UrlEncoder encoder,
    TokenSecret secret) : AuthenticationHandler<AuthenticationSchemeOptions>(options, logger, encoder)
{
    protected override Task<AuthenticateResult> HandleAuthenticateAsync()
    {
        var header = Request.Headers.Authorization;
        if (header.Count == 0) return Task.FromResult(AuthenticateResult.NoResult());
        var value = header.ToString();
        if (header.Count != 1 || !value.StartsWith("Bearer ", StringComparison.OrdinalIgnoreCase) ||
            !secret.Matches(value[7..]))
            return Task.FromResult(AuthenticateResult.Fail("Token inválido."));
        var identity = new ClaimsIdentity([new Claim(ClaimTypes.NameIdentifier, "techhive-client")], Scheme.Name);
        return Task.FromResult(AuthenticateResult.Success(new AuthenticationTicket(new ClaimsPrincipal(identity), Scheme.Name)));
    }
}

public static class ApiErrors
{
    private static string Message(int status) => status switch
    {
        400 => "Solicitud inválida.", 401 => "Se requiere un token válido.",
        403 => "Acceso denegado.", 404 => "Recurso no encontrado.",
        405 => "Método no permitido.", 409 => "Conflicto con el estado actual.",
        415 => "Tipo de contenido no admitido.", 500 => "Error interno del servidor.",
        _ => "No fue posible completar la solicitud."
    };
    private static object Payload(HttpContext context, int status, object? details = null) =>
        new { status, message = Message(status), traceId = context.TraceIdentifier, errors = details };

    public static IResult Result(HttpContext context, int status, object? details = null) =>
        Results.Json(Payload(context, status, details), statusCode: status);
    public static Task Write(HttpContext context, int status) =>
        context.Response.WriteAsJsonAsync(Payload(context, status));
}

public sealed class ErrorMiddleware(RequestDelegate next, ILogger<ErrorMiddleware> logger)
{
    public async Task InvokeAsync(HttpContext context)
    {
        try { await next(context); }
        catch (Exception ex) when (!context.Response.HasStarted && !context.RequestAborted.IsCancellationRequested)
        {
            logger.LogError("Excepción {ExceptionType}. TraceId {TraceId}", ex.GetType().Name, context.TraceIdentifier);
            context.Response.Clear();
            context.Response.StatusCode = StatusCodes.Status500InternalServerError;
            await ApiErrors.Write(context, 500);
        }
    }
}

public sealed class AuditMiddleware(RequestDelegate next)
{
    public async Task InvokeAsync(HttpContext context)
    {
        context.Response.OnStarting(() =>
        {
            context.Response.Headers["X-Request-ID"] = context.TraceIdentifier;
            return Task.CompletedTask;
        });
        try { await next(context); }
        finally
        {
            // No se registran consultas, cabeceras, cuerpos ni tokens.
            var entry = new { method = context.Request.Method, path = context.Request.Path.Value,
                status = context.Response.StatusCode, traceId = context.TraceIdentifier };
            Console.WriteLine("AUDIT " + JsonSerializer.Serialize(entry));
        }
    }
}
