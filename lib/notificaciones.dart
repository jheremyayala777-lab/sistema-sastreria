
import 'database.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

class NotificacionesService {
  static final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  static const AndroidNotificationChannel _canal =
      AndroidNotificationChannel(
    'sastreria_recordatorios',
    'Recordatorios de sastrería',
    description: 'Avisos de pedidos y fechas de entrega',
    importance: Importance.max,
  );

  static const AndroidNotificationDetails _detallesAndroid =
      AndroidNotificationDetails(
    'sastreria_recordatorios',
    'Recordatorios de sastrería',
    channelDescription: 'Avisos de pedidos y fechas de entrega',
    importance: Importance.max,
    priority: Priority.high,
    icon: '@mipmap/ic_launcher',
  );

  static const NotificationDetails _detalles =
      NotificationDetails(android: _detallesAndroid);

  static Future<void> inicializar() async {
    tz_data.initializeTimeZones();
    tz.setLocalLocation(tz.getLocation('America/Lima'));

    const configuracion = InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
    );

    await _plugin.initialize(configuracion);

    final android = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();

    await android?.createNotificationChannel(_canal);
  }

  static Future<bool> solicitarPermiso() async {
    final android = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();

    return await android?.requestNotificationsPermission() ?? false;
  }

  static Future<void> mostrarPrueba() async {
    await _plugin.show(
      1,
      'Sistema de Sastrería',
      'Las notificaciones están funcionando correctamente.',
      _detalles,
    );
  }

  static Future<void> programarRecordatorio({
    required int id,
    required String titulo,
    required String mensaje,
    required DateTime fecha,
  }) async {
    if (!fecha.isAfter(DateTime.now())) return;

    await _plugin.zonedSchedule(
      id,
      titulo,
      mensaje,
      tz.TZDateTime.from(fecha, tz.local),
      _detalles,
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
    );
  }

  static Future<void> programarRecordatoriosPedido({
    required int pedidoId,
    required String nombreCliente,
    required DateTime fechaEntrega,
  }) async {
    await programarRecordatorio(
      id: pedidoId * 2,
      titulo: 'Entrega mañana',
      mensaje: 'Pedido #$pedidoId de $nombreCliente.',
      fecha: fechaEntrega.subtract(const Duration(days: 1)),
    );

    await programarRecordatorio(
      id: pedidoId * 2 + 1,
      titulo: 'Entrega próxima',
      mensaje: 'El pedido #$pedidoId de $nombreCliente debe entregarse pronto.',
      fecha: fechaEntrega.subtract(const Duration(hours: 2)),
    );
  }

  static Future<void> cancelarRecordatoriosPedido(int pedidoId) async {
    await cancelar(pedidoId * 2);
    await cancelar(pedidoId * 2 + 1);
  }

  static Future<void> cancelar(int id) async {
    await _plugin.cancel(id);
  }

  static Future<void> cancelarTodas() async {
    await _plugin.cancelAll();
  }

  // Consultar pedidos pendientes en SQLite.
  static Future<int> obtenerCantidadPendiente() async {
    final db = await DatabaseHelper.instance.database;

    final resultado = await db.rawQuery('''
      SELECT COUNT(*) AS total
      FROM pedidos
      WHERE estado_trabajo NOT IN ('entregado', 'cancelado')
    ''');

    return resultado.first['total'] as int? ?? 0;
  }

  // Mostrar el resumen actualizado.
  static Future<void> enviarResumenDiario() async {
    final total = await obtenerCantidadPendiente();

    await _plugin.show(
      999998,
      'Resumen diario de sastrería',
      'Tienes $total pedidos pendientes de entrega.',
      _detalles,
    );
  }

  // Programar el resumen diario a las 8:00 a. m.
  static Future<void> programarResumenDiario() async {
    final total = await obtenerCantidadPendiente();
    final ahora = DateTime.now();

    var proximaEjecucion = DateTime(
      ahora.year,
      ahora.month,
      ahora.day,
      8,
    );

    if (!proximaEjecucion.isAfter(ahora)) {
      proximaEjecucion = proximaEjecucion.add(
        const Duration(days: 1),
      );
    }

    await _plugin.zonedSchedule(
      999999,
      'Resumen diario de sastrería',
      'Tienes $total pedidos pendientes de entrega.',
      tz.TZDateTime.from(proximaEjecucion, tz.local),
      _detalles,
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      matchDateTimeComponents: DateTimeComponents.time,
    );
  }
}
