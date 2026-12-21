// Este ejecutable independiente se usa solo para pruebas. La API de producción no registra esta ruta.
var app = ApiApplication.Build(args);
app.MapGet("/__test/failure", (HttpContext _) => Fail()).RequireAuthorization();
static IResult Fail() => throw new InvalidOperationException("Detalle privado de prueba");
app.Run();
