
import 'package:flutter/services.dart';

class CalendarioService {
  static const MethodChannel _channel =
      MethodChannel('sistema_sastreria/calendar');

  /// Obtiene los calendarios disponibles en el dispositivo.
  /// También solicita los permisos si todavía no se concedieron.
  static Future<List<Map<String, dynamic>>> obtenerCalendarios() async {
    try {
      final resultado =
          await _channel.invokeMethod<List<dynamic>>('getCalendars');

      if (resultado == null) return [];

      return resultado
          .map((calendario) =>
              Map<String, dynamic>.from(calendario as Map))
          .toList();
    } on PlatformException catch (e) {
      throw Exception(e.message ?? 'No se pudieron obtener los calendarios');
    }
  }

  /// Crea un evento en el calendario seleccionado.
  static Future<String?> crearEvento({
    required int calendarioId,
    required String titulo,
    required String descripcion,
    required DateTime fechaInicio,
    Duration duracion = const Duration(minutes: 30),
  }) async {
    try {
      // Comprobamos primero los permisos.
      await obtenerCalendarios();

      final fechaFin = fechaInicio.add(duracion);

      final resultado = await _channel.invokeMethod<String>(
        'insertEvent',
        {
          'calendarId': calendarioId,
          'title': titulo,
          'description': descripcion,
          'start': fechaInicio.millisecondsSinceEpoch,
          'end': fechaFin.millisecondsSinceEpoch,
        },
      );

      return resultado;
    } on PlatformException catch (e) {
      throw Exception(e.message ?? 'No se pudo crear el evento');
    }
  }

  /// Elimina un evento mediante el ID que guardó nuestra aplicación.
  static Future<bool> eliminarEvento(String eventoId) async {
    try {
      // Comprobamos primero los permisos.
      await obtenerCalendarios();

      final resultado = await _channel.invokeMethod<bool>(
        'deleteEvent',
        {'eventId': eventoId},
      );

      return resultado ?? false;
    } on PlatformException catch (e) {
      throw Exception(e.message ?? 'No se pudo eliminar el evento');
    }
  }
}
