
import 'package:sistema_sastreria/database.dart';
import 'package:sistema_sastreria/models.dart';

class HistorialService {
  Future<List<Map<String, dynamic>>> obtenerTrabajosEntregados() async {
    final db = await DatabaseHelper.instance.database;

    return db.rawQuery('''
      SELECT
        pedidos.*,
        clientes.nombre AS cliente_nombre,
        clientes.telefono AS cliente_telefono,
        COALESCE(
          (SELECT SUM(pagos.monto)
           FROM pagos
           WHERE pagos.pedido_id = pedidos.id),
          0
        ) AS total_pagado
      FROM pedidos
      INNER JOIN clientes ON clientes.id = pedidos.cliente_id
      WHERE pedidos.estado_trabajo = 'entregado'
      ORDER BY pedidos.fecha_entrega DESC
    ''');
  }

  Future<List<Map<String, dynamic>>> obtenerTrabajosPendientes() async {
    final db = await DatabaseHelper.instance.database;

    return db.rawQuery('''
      SELECT
        pedidos.*,
        clientes.nombre AS cliente_nombre,
        clientes.telefono AS cliente_telefono
      FROM pedidos
      INNER JOIN clientes ON clientes.id = pedidos.cliente_id
      WHERE pedidos.estado_trabajo IN ('pendiente', 'en_proceso', 'listo')
      ORDER BY pedidos.fecha_entrega ASC
    ''');
  }

  Future<List<Map<String, dynamic>>> obtenerTrabajosAtrasados() async {
    final db = await DatabaseHelper.instance.database;

    return db.rawQuery('''
      SELECT
        pedidos.*,
        clientes.nombre AS cliente_nombre,
        clientes.telefono AS cliente_telefono
      FROM pedidos
      INNER JOIN clientes ON clientes.id = pedidos.cliente_id
      WHERE pedidos.estado_trabajo IN ('pendiente', 'en_proceso', 'listo')
        AND pedidos.fecha_entrega < ?
      ORDER BY pedidos.fecha_entrega ASC
    ''', [DateTime.now().toIso8601String()]);
  }

  Future<Map<String, dynamic>> obtenerResumenGeneral() async {
    final db = await DatabaseHelper.instance.database;

    final resultado = await db.rawQuery('''
      SELECT
        COUNT(*) AS total_pedidos,
        SUM(CASE WHEN estado_trabajo = 'entregado'
            THEN 1 ELSE 0 END) AS entregados,
        SUM(CASE WHEN estado_trabajo IN ('pendiente', 'en_proceso', 'listo')
            THEN 1 ELSE 0 END) AS pendientes
      FROM pedidos
    ''');

    return resultado.first;
  }

  Future<Pedido?> obtenerDetallePedido(int pedidoId) async {
    final db = await DatabaseHelper.instance.database;

    final resultado = await db.query(
      'pedidos',
      where: 'id = ?',
      whereArgs: [pedidoId],
      limit: 1,
    );

    if (resultado.isEmpty) return null;

    return Pedido.fromMap(resultado.first);
  }
}
