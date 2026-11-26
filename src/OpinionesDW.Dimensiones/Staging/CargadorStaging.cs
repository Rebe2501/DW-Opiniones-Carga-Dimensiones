using System.Data;
using Microsoft.Data.SqlClient;

namespace OpinionesDW.Dimensiones.Staging;

/// <summary>Limpia una tabla del esquema staging y la llena con SqlBulkCopy.</summary>
public sealed class CargadorStaging(string conexion)
{
    public async Task<int> CargarAsync<T>(string tabla, IEnumerable<T> filas, params (string Columna, Func<T, object?> Valor)[] columnas)
    {
        var lista = filas.ToList();
        var dt = new DataTable();
        // El tipo de cada columna se toma del primer valor no nulo (int, DateTime o string)
        foreach (var c in columnas)
        {
            var muestra = lista.Select(c.Valor).FirstOrDefault(v => v is not null);
            dt.Columns.Add(c.Columna, muestra?.GetType() ?? typeof(string));
        }
        foreach (var f in lista)
            dt.Rows.Add(columnas.Select(c => c.Valor(f) ?? DBNull.Value).ToArray());

        await using var cn = new SqlConnection(conexion);
        await cn.OpenAsync();
        await using (var cmd = new SqlCommand($"TRUNCATE TABLE {tabla}", cn))
            await cmd.ExecuteNonQueryAsync();

        using var bulk = new SqlBulkCopy(cn) { DestinationTableName = tabla };
        foreach (DataColumn c in dt.Columns) bulk.ColumnMappings.Add(c.ColumnName, c.ColumnName);
        await bulk.WriteToServerAsync(dt);
        return dt.Rows.Count;
    }
}
