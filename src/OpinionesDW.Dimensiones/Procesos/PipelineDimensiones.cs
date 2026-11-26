using System.Diagnostics;
using System.Text.RegularExpressions;
using Microsoft.Data.SqlClient;
using OpinionesDW.Dimensiones.Extraccion;
using OpinionesDW.Dimensiones.Staging;

namespace OpinionesDW.Dimensiones.Procesos;

/// <summary>
/// Orquesta la carga: extrae de los CSV, limpia, deja los datos en staging
/// y llama al procedimiento de cada dimensión.
/// </summary>
public sealed partial class PipelineDimensiones(LectorArchivos lector, CargadorStaging staging, EjecutorProcedimientos sp)
{
    [GeneratedRegex(@"^[^@\s]+@[^@\s]+\.[a-z]{2,}$")]
    private static partial Regex Correo();

    public async Task<List<ResultadoDimension>> EjecutarAsync()
    {
        var resultados = new List<ResultadoDimension>();
        var r = lector.Rutas;

        // Dim_Tiempo: rango de fechas que realmente aparece en las opiniones y en las cargas
        var encuestas = lector.Leer<EncuestaOrigen>(r.Encuestas);
        var comentarios = lector.Leer<ComentarioOrigen>(r.Comentarios);
        var resenas = lector.Leer<ResenaOrigen>(r.Resenas);
        var fuentes = lector.Leer<FuenteOrigen>(r.Fuentes);
        var fechas = encuestas.Select(e => e.Fecha).Concat(comentarios.Select(c => c.Fecha))
                              .Concat(resenas.Select(x => x.Fecha)).Concat(fuentes.Select(f => f.FechaCarga)).ToList();
        var desde = new DateTime(fechas.Min().Year, 1, 1);
        var hasta = new DateTime(fechas.Max().Year, 12, 31);
        resultados.Add(await Medir("Dim_Tiempo", (hasta - desde).Days + 1, () =>
            sp.EjecutarAsync("etl.sp_Cargar_Dim_Tiempo", new SqlParameter("@Desde", desde), new SqlParameter("@Hasta", hasta))));

        // Dim_Cliente: sin duplicados, nombre obligatorio y correo válido en minúsculas
        var clientes = lector.Leer<ClienteOrigen>(r.Clientes)
            .Where(c => c.IdCliente > 0 && !string.IsNullOrWhiteSpace(c.Nombre))
            .GroupBy(c => c.IdCliente).Select(g => g.First())
            .Select(c => c with { Nombre = c.Nombre.Trim(), Email = Normalizar(c.Email) }).ToList();
        var nClientes = await staging.CargarAsync("staging.Cliente", clientes,
            ("Id_Cliente", c => c.IdCliente), ("Nombre", c => c.Nombre), ("Email", c => c.Email));
        resultados.Add(await Medir("Dim_Cliente", nClientes, () => sp.EjecutarAsync("etl.sp_Cargar_Dim_Cliente")));

        // Dim_Producto
        var productos = lector.Leer<ProductoOrigen>(r.Productos)
            .Where(p => p.IdProducto > 0).GroupBy(p => p.IdProducto).Select(g => g.First()).ToList();
        var nProductos = await staging.CargarAsync("staging.Producto", productos,
            ("Id_Producto", p => p.IdProducto), ("Nombre", p => p.Nombre.Trim()),
            ("Categoria", p => string.IsNullOrWhiteSpace(p.Categoria) ? "N/D" : p.Categoria.Trim()));
        resultados.Add(await Medir("Dim_Producto", nProductos, () => sp.EjecutarAsync("etl.sp_Cargar_Dim_Producto")));

        // Dim_Fuente
        var nFuentes = await staging.CargarAsync("staging.Fuente", fuentes.DistinctBy(f => f.IdFuente),
            ("Id_Fuente", f => f.IdFuente), ("Tipo_Fuente", f => f.TipoFuente), ("Fecha_Carga", f => f.FechaCarga));
        resultados.Add(await Medir("Dim_Fuente", nFuentes, () => sp.EjecutarAsync("etl.sp_Cargar_Dim_Fuente")));

        // Dim_Canal: canales distintos de las tres fuentes de opinión
        var canales = encuestas.Select(e => (Nombre: e.Fuente, Tipo: "ENCUESTA"))
            .Concat(comentarios.Select(c => (Nombre: c.Fuente, Tipo: "SOCIAL")))
            .Append((Nombre: "Sitio web", Tipo: "WEB"))
            .Where(c => !string.IsNullOrWhiteSpace(c.Nombre)).Distinct().ToList();
        var nCanales = await staging.CargarAsync("staging.Canal", canales,
            ("Nombre_Canal", c => c.Nombre), ("Tipo_Canal", c => c.Tipo));
        resultados.Add(await Medir("Dim_Canal", nCanales, () => sp.EjecutarAsync("etl.sp_Cargar_Dim_Canal")));

        // Dim_Clasificacion: catálogo fijo
        resultados.Add(await Medir("Dim_Clasificacion", 4, () => sp.EjecutarAsync("etl.sp_Cargar_Dim_Clasificacion")));
        return resultados;
    }

    private static string? Normalizar(string? correo)
    {
        var c = correo?.Trim().ToLowerInvariant();
        return c is not null && Correo().IsMatch(c) ? c : null;
    }

    private static async Task<ResultadoDimension> Medir(string dimension, int origen, Func<Task<(int, int)>> accion)
    {
        var reloj = Stopwatch.StartNew();
        var (ins, act) = await accion();
        return new ResultadoDimension(dimension, origen, ins, act, reloj.ElapsedMilliseconds);
    }
}
