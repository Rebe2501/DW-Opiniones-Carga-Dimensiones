using Microsoft.Extensions.Configuration;
using OpinionesDW.Dimensiones.Extraccion;
using OpinionesDW.Dimensiones.Procesos;
using OpinionesDW.Dimensiones.Staging;

var config = new ConfigurationBuilder()
    .SetBasePath(AppContext.BaseDirectory)
    .AddJsonFile("appsettings.json", optional: false)
    .AddEnvironmentVariables("OPINIONESDW_")
    .Build();

var conexion = config["ConexionDW"] ?? throw new InvalidOperationException("Falta ConexionDW en appsettings.json");
var rutas = config.GetSection("Archivos").Get<RutasArchivos>() ?? new RutasArchivos();

var lector = new LectorArchivos(rutas);
var staging = new CargadorStaging(conexion);
var sp = new EjecutorProcedimientos(conexion);
var pipeline = new PipelineDimensiones(lector, staging, sp);
var hechos = new PipelineHechos(lector, staging, sp);

Console.WriteLine($"Carga de dimensiones y hechos · DW_Opiniones_Rebeca · {DateTime.Now:yyyy-MM-dd HH:mm:ss}");
Console.WriteLine(new string('-', 78));
Console.WriteLine($"{"Dimensión",-18}{"Origen",8}{"Insertadas",12}{"Actualizadas",14}{"Tiempo (ms)",14}");
try
{
    var resultados = await pipeline.EjecutarAsync();
    resultados.Add(await hechos.EjecutarAsync());   // los hechos van después: dependen de las dimensiones
    foreach (var r in resultados)
        Console.WriteLine($"{r.Dimension,-18}{r.Origen,8}{r.Insertadas,12}{r.Actualizadas,14}{r.Milisegundos,14}");
    Console.WriteLine(new string('-', 78));
    Console.WriteLine($"Total insertadas: {resultados.Sum(r => r.Insertadas)} · actualizadas: {resultados.Sum(r => r.Actualizadas)}");
    return 0;
}
catch (Exception ex)
{
    Console.Error.WriteLine($"ERROR: {ex.Message}");
    return 1;
}
