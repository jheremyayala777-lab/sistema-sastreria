
import 'package:sistema_sastreria/database.dart';
import 'package:sistema_sastreria/models.dart';

class PagosService {
  Future<int> registrarPago({
    required int pedidoId,
    required int monto,
    required String metodo,
    String? observaciones,
  }) async {
    if (monto <= 0) {
      throw ArgumentError('El monto debe ser mayor que cero');
    }

    const metodosPermitidos = [
      'efectivo',
      'transferencia',
      'yape',
      'plin',
    ];

    if (!metodosPermitidos.contains(metodo.toLowerCase())) {
      throw ArgumentError('Método de pago no válido');
    }

    final db = await DatabaseHelper.instance.database;

    return db.transaction((txn) async {
      final pedidos = await txn.query(
        'pedidos',
        columns: ['precio_total'],
        where: 'id = ?',
        whereArgs: [pedidoId],
        limit: 1,
      );

      if (pedidos.isEmpty) {
        throw StateError('El pedido no existe');
      }

      final precioTotal = pedidos.first['precio_total'] as int;

      final resultado = await txn.rawQuery(
        'SELECT COALESCE(SUM(monto), 0) AS total_pagado '
        'FROM pagos WHERE pedido_id = ?',
        [pedidoId],
      );

      final totalPagado = resultado.first['total_pagado'] as int;

      final saldoPendiente = precioTotal - totalPagado;

      if (monto > saldoPendiente) {
        throw StateError(
          'El pago supera el saldo pendiente de S/ '
          '${(saldoPendiente / 100).toStringAsFixed(2)}',
        );
      }

      return txn.insert('pagos', {
        'pedido_id': pedidoId,
        'monto': monto,
        'metodo': metodo.toLowerCase(),
        'fecha_pago': DateTime.now().toIso8601String(),
        'observaciones': observaciones,
      });
    });
  }

  Future<List<Pago>> obtenerPagos(int pedidoId) async {
    final db = await DatabaseHelper.instance.database;

    final resultados = await db.query(
      'pagos',
      where: 'pedido_id = ?',
      whereArgs: [pedidoId],
      orderBy: 'fecha_pago DESC',
    );

    return resultados.map((fila) => Pago.fromMap(fila)).toList();
  }

  Future<int> obtenerTotalPagado(int pedidoId) async {
    final db = await DatabaseHelper.instance.database;

    final resultado = await db.rawQuery(
      'SELECT COALESCE(SUM(monto), 0) AS total '
      'FROM pagos WHERE pedido_id = ?',
      [pedidoId],
    );

    return resultado.first['total'] as int;
  }

  Future<int> obtenerSaldoPendiente(int pedidoId) async {
    final db = await DatabaseHelper.instance.database;

    final pedidos = await db.query(
      'pedidos',
      columns: ['precio_total'],
      where: 'id = ?',
      whereArgs: [pedidoId],
      limit: 1,
    );

    if (pedidos.isEmpty) {
      throw StateError('El pedido no existe');
    }

    final precioTotal = pedidos.first['precio_total'] as int;
    final totalPagado = await obtenerTotalPagado(pedidoId);

    return precioTotal - totalPagado;
  }

  Future<Map<String, int>> obtenerResumen(int pedidoId) async {
    final db = await DatabaseHelper.instance.database;

    final pedidos = await db.query(
      'pedidos',
      columns: ['precio_total'],
      where: 'id = ?',
      whereArgs: [pedidoId],
      limit: 1,
    );

    if (pedidos.isEmpty) {
      throw StateError('El pedido no existe');
    }

    final precioTotal = pedidos.first['precio_total'] as int;
    final totalPagado = await obtenerTotalPagado(pedidoId);

    return {
      'precio_total': precioTotal,
      'total_pagado': totalPagado,
      'saldo_pendiente': precioTotal - totalPagado,
    };
  }
}
