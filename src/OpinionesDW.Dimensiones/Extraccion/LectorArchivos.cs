using System.Globalization;
using CsvHelper;
using CsvHelper.Configuration;

namespace OpinionesDW.Dimensiones.Extraccion;

/// <summary>Extrae registros tipados de los CSV de origen ignorando columnas que no se usan.</summary>
public sealed class LectorArchivos(RutasArchivos rutas)
{
    private static readonly CsvConfiguration Config = new(CultureInfo.InvariantCulture)
    {
        TrimOptions = TrimOptions.Trim,
        HeaderValidated = null,
        MissingFieldFound = null
    };

    public RutasArchivos Rutas => rutas;

    public List<T> Leer<T>(string archivo)
    {
        var ruta = Path.Combine(AppContext.BaseDirectory, archivo);
        using var sr = new StreamReader(ruta, System.Text.Encoding.UTF8);
        using var csv = new CsvReader(sr, Config);
        return csv.GetRecords<T>().ToList();
    }
}
