using System.Diagnostics;
using OpinionesDW.Dimensiones.Extraccion;
using OpinionesDW.Dimensiones.Staging;

namespace OpinionesDW.Dimensiones.Procesos;

/// <summary>Una opinión normalizada, lista para staging.Opinion.</summary>
public sealed record OpinionStaging(string Fuente, string IdOriginal, int? IdCliente, int? IdProducto,
                                    DateTime Fecha, string Canal, byte IdClasificacion, int? Puntaje);

/// <summary>
/// Carga Fact_Opinion: une encuestas, comentarios y reseñas en un solo formato, deja todo en
/// staging.Opinion y llama a etl.sp_Cargar_Fact_Opinion, que solo inserta lo que cruza con las
/// dimensiones (decisión A) y registra en etl.Auditoria lo insertado y lo descartado por fuente.
/// </summary>
public sealed class PipelineHechos(LectorArchivos lector, CargadorStaging staging, EjecutorProcedimientos sp)
{
    public async Task<ResultadoDimension> EjecutarAsync()
    {
        var r = lector.Rutas;
        var opiniones = new List<OpinionStaging>();

        // Encuestas: IDs enteros, clasificación en texto y puntaje 1–5
        opiniones.AddRange(lector.Leer<EncuestaOrigen>(r.Encuestas).Select(e => new OpinionStaging(
            "E", e.IdOpinion.Trim(), Numero(e.IdCliente), Numero(e.IdProducto), e.Fecha.Date,
            e.Fuente.Trim(), PorTexto(e.Clasificacion), Valido(e.Puntaje))));

        // Redes sociales: sin clasificación ni puntaje; IdCliente puede venir vacío (anónimo)
        opiniones.AddRange(lector.Leer<ComentarioOrigen>(r.Comentarios).Select(c => new OpinionStaging(
            "S", c.IdComment.Trim(), Numero(c.IdCliente), Numero(c.IdProducto), c.Fecha.Date,
            c.Fuente.Trim(), 0, null)));

        // Reseñas web: canal fijo "Sitio web"; la clasificación sale del rating
        opiniones.AddRange(lector.Leer<ResenaOrigen>(r.Resenas).Select(w => new OpinionStaging(
            "W", w.IdReview.Trim(), Numero(w.IdCliente), Numero(w.IdProducto), w.Fecha.Date,
            "Sitio web", PorRating(w.Rating), Valido(w.Rating))));

        // Un ID repetido dentro del mismo archivo solo se toma una vez
        opiniones = opiniones.Where(o => o.IdOriginal.Length > 0).DistinctBy(o => (o.Fuente, o.IdOriginal)).ToList();

        var n = await staging.CargarAsync("staging.Opinion", opiniones,
            ("Fuente", o => o.Fuente), ("Id_Original", o => o.IdOriginal),
            ("Id_Cliente", o => o.IdCliente), ("Id_Producto", o => o.IdProducto),
            ("Fecha", o => o.Fecha), ("Canal", o => o.Canal),
            ("Id_Clasificacion", o => o.IdClasificacion), ("Puntaje", o => o.Puntaje));

        var reloj = Stopwatch.StartNew();
        var (ins, act) = await sp.EjecutarAsync("etl.sp_Cargar_Fact_Opinion");
        return new ResultadoDimension("Fact_Opinion", n, ins, act, reloj.ElapsedMilliseconds);
    }

    /// <summary>Quita el prefijo de letras (C019 → 19, P003 → 3). Vacío o no numérico → null.</summary>
    private static int? Numero(string? valor)
    {
        var v = (valor ?? "").Trim().TrimStart('C', 'P', 'c', 'p');
        return int.TryParse(v, out var x) && x > 0 ? x : null;
    }

    private static byte PorTexto(string? clasificacion) => (clasificacion ?? "").Trim().ToLowerInvariant() switch
    {
        "positiva" => 1,
        "neutra" => 2,
        "negativa" => 3,
        _ => 0
    };

    /// <summary>Rating 4–5 Positiva, 3 Neutra, 1–2 Negativa (mismos rangos de Dim_Clasificacion).</summary>
    private static byte PorRating(int? rating) => rating switch
    {
        >= 4 and <= 5 => 1,
        3 => 2,
        >= 1 and <= 2 => 3,
        _ => 0
    };

    private static int? Valido(int? puntaje) => puntaje is >= 1 and <= 5 ? puntaje : null;
}
