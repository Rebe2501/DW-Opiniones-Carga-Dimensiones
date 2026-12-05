using CsvHelper.Configuration.Attributes;

namespace OpinionesDW.Dimensiones.Extraccion;

public sealed record ClienteOrigen(int IdCliente, string Nombre, string? Email);

public sealed class ProductoOrigen
{
    public int IdProducto { get; set; }
    public string Nombre { get; set; } = "";
    [Name("Categoría")]
    public string Categoria { get; set; } = "";
}

public sealed class FuenteOrigen
{
    public string IdFuente { get; set; } = "";
    public string TipoFuente { get; set; } = "";
    public DateTime FechaCarga { get; set; }
}

/// <summary>Fila de surveys_part1.csv. IdCliente e IdProducto se leen como texto y se normalizan después.</summary>
public sealed class EncuestaOrigen
{
    public string IdOpinion { get; set; } = "";
    public string? IdCliente { get; set; }
    public string? IdProducto { get; set; }
    public DateTime Fecha { get; set; }
    [Name("Clasificación")]
    public string? Clasificacion { get; set; }
    [Name("PuntajeSatisfacción")]
    public int? Puntaje { get; set; }
    public string Fuente { get; set; } = "";
}

/// <summary>Fila de social_comments.csv (IdCliente C019 o vacío, IdProducto P003).</summary>
public sealed class ComentarioOrigen
{
    public string IdComment { get; set; } = "";
    public string? IdCliente { get; set; }
    public string? IdProducto { get; set; }
    public DateTime Fecha { get; set; }
    public string Fuente { get; set; } = "";
}

/// <summary>Fila de web_reviews.csv (IdCliente C007, IdProducto P016, Rating 1–5).</summary>
public sealed class ResenaOrigen
{
    public string IdReview { get; set; } = "";
    public string? IdCliente { get; set; }
    public string? IdProducto { get; set; }
    public DateTime Fecha { get; set; }
    public int? Rating { get; set; }
}

public sealed class RutasArchivos
{
    public string Clientes { get; set; } = "";
    public string Productos { get; set; } = "";
    public string Fuentes { get; set; } = "";
    public string Encuestas { get; set; } = "";
    public string Comentarios { get; set; } = "";
    public string Resenas { get; set; } = "";
}
