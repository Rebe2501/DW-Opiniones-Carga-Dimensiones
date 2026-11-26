using System.Data;
using Microsoft.Data.SqlClient;

namespace OpinionesDW.Dimensiones.Procesos;

public sealed record ResultadoDimension(string Dimension, int Origen, int Insertadas, int Actualizadas, long Milisegundos);

/// <summary>Ejecuta los procedimientos etl.sp_Cargar_Dim_* que hacen el MERGE o el SCD tipo 2 en el servidor.</summary>
public sealed class EjecutorProcedimientos(string conexion)
{
    public async Task<(int Insertadas, int Actualizadas)> EjecutarAsync(string procedimiento, params SqlParameter[] parametros)
    {
        await using var cn = new SqlConnection(conexion);
        await cn.OpenAsync();
        await using var cmd = new SqlCommand(procedimiento, cn) { CommandType = CommandType.StoredProcedure, CommandTimeout = 120 };
        cmd.Parameters.AddRange(parametros);
        await using var r = await cmd.ExecuteReaderAsync();
        await r.ReadAsync();
        return (r.GetInt32(0), r.GetInt32(1));
    }
}
