using System.Net.Mail;
using Microsoft.AspNetCore.Authentication;

ApiApplication.Build(args).Run();

public static class ApiApplication
{
    public static WebApplication Build(string[] args)
    {
        var builder = WebApplication.CreateBuilder(args);
        builder.Logging.AddFilter("Microsoft.AspNetCore.Hosting.Diagnostics", LogLevel.Warning);
        var token = builder.Configuration["Auth:Token"];
        if (string.IsNullOrWhiteSpace(token) || token.Length < 32 || token.Any(char.IsWhiteSpace))
            throw new InvalidOperationException("Configura Auth:Token con un secreto de al menos 32 caracteres sin espacios.");
        builder.Services.AddSingleton(new TokenSecret(token));
        builder.Services.AddAuthentication("Bearer")
            .AddScheme<AuthenticationSchemeOptions, TokenAuthentication>("Bearer", _ => { });
        builder.Services.AddAuthorization();
        builder.Services.AddSingleton<UserStore>();
        builder.Services.Configure<Microsoft.AspNetCore.Routing.RouteHandlerOptions>(options => options.ThrowOnBadRequest = false);
        var app = builder.Build();

        // Auditoría envuelve errores y autenticación para observar también sus respuestas.
        app.UseMiddleware<AuditMiddleware>();
        app.UseMiddleware<ErrorMiddleware>();
        app.UseStatusCodePages(async status => await ApiErrors.Write(status.HttpContext,
            status.HttpContext.Response.StatusCode));
        app.UseAuthentication();
        // El enrutador puede rechazar el Content-Type antes de seleccionar un endpoint.
        // Se protege el prefijo antes del enrutamiento para responder primero con 401.
        app.Use(async (context, next) =>
        {
            if (context.Request.Path.StartsWithSegments("/api/users") && context.User.Identity?.IsAuthenticated != true)
            {
                await context.ChallengeAsync();
                return;
            }
            await next(context);
        });
        app.UseRouting();
        app.UseAuthorization();

        var users = app.MapGroup("/api/users").RequireAuthorization();
        users.MapGet("/", (UserStore store) => Results.Ok(store.List()));
        users.MapGet("/{id:int}", (int id, UserStore store) =>
            store.Find(id) is { } user ? Results.Ok(user) : Results.NotFound());
        users.MapPost("/", (UserInput input, UserStore store, HttpContext context) => store.Save(null, input, context));
        users.MapPut("/{id:int}", (int id, UserInput input, UserStore store, HttpContext context) => store.Save(id, input, context));
        users.MapDelete("/{id:int}", (int id, UserStore store) =>
            store.Delete(id) ? Results.NoContent() : Results.NotFound());

        return app;
    }
}

public record UserInput(string? Name, string? Email, string? Department);
public record User(int Id, string Name, string Email, string Department);

public class UserStore
{
    private readonly object gate = new();
    private readonly Dictionary<int, User> users = new()
    {
        [1] = new(1, "Ana López", "ana@techhive.example", "Recursos Humanos"),
        [2] = new(2, "Luis Pérez", "luis@techhive.example", "TI")
    };
    private int nextId = 3;
    private User[] snapshot;

    public UserStore() { snapshot = BuildSnapshot(); }

    private User[] BuildSnapshot() => users.Values.OrderBy(u => u.Id).ToArray();
    public User[] List() => Volatile.Read(ref snapshot);
    public User? Find(int id) { lock (gate) return users.GetValueOrDefault(id); }
    public bool Delete(int id)
    {
        lock (gate)
        {
            if (!users.Remove(id)) return false;
            Volatile.Write(ref snapshot, BuildSnapshot());
            return true;
        }
    }

    public IResult Save(int? id, UserInput input, HttpContext context)
    {
        lock (gate)
        {
            if (id.HasValue && !users.ContainsKey(id.Value)) return Results.NotFound();
            var name = input.Name?.Trim();
            var email = input.Email?.Trim();
            var department = input.Department?.Trim();
            var errors = new Dictionary<string, string[]>();
            if (string.IsNullOrWhiteSpace(name) || name.Length > 100)
                errors["name"] = ["El nombre es obligatorio y admite hasta 100 caracteres."];
            if (string.IsNullOrWhiteSpace(email) || email.Length > 254 ||
                !MailAddress.TryCreate(email, out var address) || address.Address != email)
                errors["email"] = ["El correo electrónico no es válido."];
            if (department != "Recursos Humanos" && department != "TI")
                errors["department"] = ["El departamento debe ser Recursos Humanos o TI."];
            if (errors.Count > 0) return ApiErrors.Result(context, 400, errors);
            if (users.Values.Any(u => u.Id != id && string.Equals(u.Email, email, StringComparison.OrdinalIgnoreCase)))
                return ApiErrors.Result(context, 409);
            var user = new User(id ?? nextId++, name!, email!, department!);
            users[user.Id] = user;
            Volatile.Write(ref snapshot, BuildSnapshot());
            return id.HasValue ? Results.Ok(user) : Results.Created($"/api/users/{user.Id}", user);
        }
    }
}
