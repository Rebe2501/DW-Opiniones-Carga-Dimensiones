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

/// <summary>Solo las columnas de las opiniones que alimentan dimensiones (fecha y canal).</summary>
public sealed class EncuestaOrigen
{
    public DateTime Fecha { get; set; }
    public string Fuente { get; set; } = "";
}

public sealed class ComentarioOrigen
{
    public DateTime Fecha { get; set; }
    public string Fuente { get; set; } = "";
}

public sealed class ResenaOrigen
{
    public DateTime Fecha { get; set; }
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
