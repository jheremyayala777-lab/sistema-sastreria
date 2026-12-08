import 'package:flutter/material.dart';
import 'package:sqflite/sqflite.dart';

import 'calendario.dart';
import 'copias_seguridad.dart';
import 'database.dart';
import 'notificaciones.dart';

class ConfiguracionPage extends StatefulWidget {
  const ConfiguracionPage({super.key});

  @override
  State<ConfiguracionPage> createState() => _ConfiguracionPageState();
}

class _ConfiguracionPageState extends State<ConfiguracionPage> {
  List<Map<String, dynamic>> calendarios = [];
  int? calendarioSeleccionado;
  String nombreCalendario = '';
  bool cargando = true;
  bool guardando = false;
  bool gestionandoCopia = false;
  String? error;

  @override
  void initState() {
    super.initState();
    cargarConfiguracion();
  }

  Future<void> cargarConfiguracion() async {
    try {
      final db = await DatabaseHelper.instance.database;
      final configuracion = await db.query(
        'configuracion',
        where: 'clave IN (?, ?)',
        whereArgs: ['calendario_id', 'calendario_nombre'],
      );

      for (final item in configuracion) {
        if (item['clave'] == 'calendario_id') {
          calendarioSeleccionado = int.tryParse(
            item['valor']?.toString() ?? '',
          );
        }
        if (item['clave'] == 'calendario_nombre') {
          nombreCalendario = item['valor']?.toString() ?? '';
        }
      }
    } catch (e) {
      error = 'No se pudo cargar la configuración: $e';
    } finally {
      if (mounted) {
        setState(() => cargando = false);
      }
    }
  }

  Future<void> cargarCalendarios() async {
    setState(() {
      cargando = true;
      error = null;
    });

    try {
      final resultado = await CalendarioService.obtenerCalendarios();
      if (!mounted) return;

      setState(() {
        calendarios = resultado;
        cargando = false;
        if (resultado.isEmpty) {
          error = 'No se encontraron calendarios disponibles.';
        }
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        cargando = false;
        error = e.toString();
      });
    }
  }

  Future<void> guardarCalendario(
    Map<String, dynamic> calendario,
  ) async {
    final id = (calendario['id'] as num).toInt();
    final nombre = calendario['name']?.toString() ?? 'Calendario';

    setState(() {
      guardando = true;
      error = null;
    });

    try {
      final db = await DatabaseHelper.instance.database;
      await db.transaction((txn) async {
        await txn.insert(
          'configuracion',
          {'clave': 'calendario_id', 'valor': id.toString()},
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
        await txn.insert(
          'configuracion',
          {'clave': 'calendario_nombre', 'valor': nombre},
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      });

      if (!mounted) return;
      setState(() {
        calendarioSeleccionado = id;
        nombreCalendario = nombre;
        guardando = false;
      });
      _mensaje('Calendario guardado correctamente.');
    } catch (e) {
      if (!mounted) return;
      setState(() {
        guardando = false;
        error = 'No se pudo guardar el calendario: $e';
      });
    }
  }

  Future<String?> _pedirContrasena({
    required String titulo,
    required String descripcion,
  }) async {
    final controller = TextEditingController();
    final resultado = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(titulo),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(descripcion),
            const SizedBox(height: 14),
            TextField(
              controller: controller,
              obscureText: true,
              autofocus: true,
              textInputAction: TextInputAction.done,
              decoration: const InputDecoration(
                labelText: 'Contraseña',
                border: OutlineInputBorder(),
              ),
              onSubmitted: (_) {
                Navigator.pop(dialogContext, controller.text);
              },
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(
              dialogContext,
              controller.text,
            ),
            child: const Text('Continuar'),
          ),
        ],
      ),
    );
    controller.dispose();
    return resultado;
  }

  Future<bool> _confirmarRestauracion() async {
    return await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: const Text('Restaurar copia de seguridad'),
            content: const Text(
              'Esta acción reemplazará los clientes, pedidos, prendas, pagos '
              'y configuración actuales por los datos del respaldo. '
              'Se recomienda crear una copia antes de continuar.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: const Text('Cancelar'),
              ),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: Colors.red.shade700,
                ),
                onPressed: () => Navigator.pop(dialogContext, true),
                child: const Text('Continuar'),
              ),
            ],
          ),
        ) ??
        false;
  }

  Future<void> crearCopia() async {
    final contrasena = await _pedirContrasena(
      titulo: 'Crear copia de seguridad',
      descripcion:
          'Establece una contraseña de al menos 8 caracteres. '
          'La necesitarás para restaurar este respaldo.',
    );
    if (contrasena == null) return;
    if (contrasena.length < 8) {
      _mensaje('La contraseña debe tener al menos 8 caracteres.');
      return;
    }

    setState(() => gestionandoCopia = true);
    try {
      await CopiasSeguridadService.crearCopia(
        contrasena: contrasena,
      );
      if (!mounted) return;
      _mensaje('Copia de seguridad creada correctamente.');
    } catch (e) {
      if (!mounted) return;
      _mensaje(_limpiarError(e));
    } finally {
      if (mounted) setState(() => gestionandoCopia = false);
    }
  }

  Future<void> restaurarCopia() async {
    final confirmado = await _confirmarRestauracion();
    if (!confirmado) return;

    final contrasena = await _pedirContrasena(
      titulo: 'Contraseña del respaldo',
      descripcion: 'Escribe la contraseña usada al crear la copia.',
    );
    if (contrasena == null) return;
    if (contrasena.isEmpty) {
      _mensaje('Introduce la contraseña de la copia.');
      return;
    }

    setState(() => gestionandoCopia = true);
    try {
      await CopiasSeguridadService.restaurarCopia(
        contrasena: contrasena,
      );

      String mensajeFinal = 'Copia restaurada correctamente.';
      try {
        await _reprogramarRecordatorios();
      } catch (e) {
        mensajeFinal +=
            ' No se pudieron reprogramar todos los recordatorios: ${_limpiarError(e)}';
      }

      await cargarConfiguracion();
      if (!mounted) return;
      _mensaje(mensajeFinal);
    } catch (e) {
      if (!mounted) return;
      _mensaje(_limpiarError(e));
    } finally {
      if (mounted) setState(() => gestionandoCopia = false);
    }
  }

  Future<void> _reprogramarRecordatorios() async {
    final db = await DatabaseHelper.instance.database;
    await NotificacionesService.cancelarTodas();

    final pedidos = await db.rawQuery('''
      SELECT pedidos.id, pedidos.fecha_entrega, clientes.nombre AS cliente_nombre
      FROM pedidos
      INNER JOIN clientes ON clientes.id = pedidos.cliente_id
      WHERE pedidos.estado_trabajo IN ('pendiente', 'en_proceso', 'listo')
    ''');

    for (final pedido in pedidos) {
      final id = pedido['id'] as int;
      final fecha = DateTime.tryParse(
        pedido['fecha_entrega']?.toString() ?? '',
      );
      if (fecha == null) continue;

      await NotificacionesService.programarRecordatoriosPedido(
        pedidoId: id,
        nombreCliente: pedido['cliente_nombre']?.toString() ?? 'Cliente',
        fechaEntrega: fecha,
      );
    }

    await NotificacionesService.programarResumenDiario();
  }

  String _limpiarError(Object error) {
    return error.toString().replaceFirst('Exception: ', '');
  }

  void _mensaje(String texto) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(texto)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: cargando
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                const Text(
                  'Configuración',
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Personaliza el funcionamiento de tu sistema de sastrería.',
                ),
                const SizedBox(height: 24),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Row(
                          children: [
                            Icon(Icons.calendar_month),
                            SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                'Calendario de entregas',
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        const Text(
                          'Selecciona el calendario de Android donde se guardarán las fechas de entrega.',
                        ),
                        const SizedBox(height: 16),
                        if (calendarioSeleccionado != null) ...[
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: const Icon(
                              Icons.check_circle,
                              color: Colors.green,
                            ),
                            title: const Text('Calendario seleccionado'),
                            subtitle: Text(
                              nombreCalendario.isEmpty
                                  ? 'ID: $calendarioSeleccionado'
                                  : nombreCalendario,
                            ),
                          ),
                          const Divider(),
                        ],
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton.icon(
                            onPressed: guardando || gestionandoCopia
                                ? null
                                : cargarCalendarios,
                            icon: const Icon(Icons.sync),
                            label: const Text('Buscar calendarios'),
                          ),
                        ),
                        if (calendarios.isNotEmpty) ...[
                          const SizedBox(height: 16),
                          const Text(
                            'Calendarios disponibles:',
                            style: TextStyle(fontWeight: FontWeight.bold),
                          ),
                          const SizedBox(height: 8),
                          RadioGroup<int>(
                            groupValue: calendarioSeleccionado,
                            onChanged: (int? id) {
                              if (id == null || guardando || gestionandoCopia) {
                                return;
                              }
                              final seleccionado = calendarios.firstWhere(
                                (calendario) =>
                                    (calendario['id'] as num).toInt() == id,
                              );
                              guardarCalendario(seleccionado);
                            },
                            child: Column(
                              children: calendarios.map((calendario) {
                                final id =
                                    (calendario['id'] as num).toInt();
                                final nombre =
                                    calendario['name']?.toString() ??
                                        'Calendario';
                                final cuenta =
                                    calendario['account']?.toString() ?? '';
                                return RadioListTile<int>(
                                  value: id,
                                  title: Text(nombre),
                                  subtitle: Text(cuenta),
                                  enabled: !guardando && !gestionandoCopia,
                                );
                              }).toList(),
                            ),
                          ),
                        ],
                        if (guardando) ...[
                          const SizedBox(height: 12),
                          const LinearProgressIndicator(),
                        ],
                        if (error != null) ...[
                          const SizedBox(height: 12),
                          Text(
                            error!,
                            style: const TextStyle(color: Colors.red),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: Icon(Icons.notifications_active_outlined),
                          title: Text(
                            'Notificaciones',
                            style: TextStyle(fontWeight: FontWeight.bold),
                          ),
                          subtitle: Text(
                            'Activa los avisos y prueba su funcionamiento.',
                          ),
                        ),
                        const SizedBox(height: 8),
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton.icon(
                            onPressed: gestionandoCopia
                                ? null
                                : () async {
                                    try {
                                      final permitido =
                                          await NotificacionesService
                                              .solicitarPermiso();
                                      if (!mounted) return;
                                      _mensaje(
                                        permitido
                                            ? 'Permiso de notificaciones concedido.'
                                            : 'Permiso no concedido. Revisa los ajustes de Android.',
                                      );
                                    } catch (e) {
                                      _mensaje('Error: ${_limpiarError(e)}');
                                    }
                                  },
                            icon: const Icon(Icons.notifications),
                            label: const Text('Activar notificaciones'),
                          ),
                        ),
                        const SizedBox(height: 8),
                        SizedBox(
                          width: double.infinity,
                          child: OutlinedButton.icon(
                            onPressed: gestionandoCopia
                                ? null
                                : () async {
                                    try {
                                      await NotificacionesService.mostrarPrueba();
                                      if (!mounted) return;
                                      _mensaje('Notificación de prueba enviada.');
                                    } catch (e) {
                                      _mensaje('Error: ${_limpiarError(e)}');
                                    }
                                  },
                            icon: const Icon(Icons.send),
                            label: const Text(
                              'Enviar notificación de prueba',
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: Icon(Icons.backup_outlined),
                          title: Text(
                            'Copias de seguridad',
                            style: TextStyle(fontWeight: FontWeight.bold),
                          ),
                          subtitle: Text(
                            'Guarda o recupera tus datos mediante un archivo cifrado con contraseña.',
                          ),
                        ),
                        const SizedBox(height: 8),
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton.icon(
                            onPressed: gestionandoCopia ? null : crearCopia,
                            icon: const Icon(Icons.save_alt),
                            label: const Text('Crear copia de seguridad'),
                          ),
                        ),
                        const SizedBox(height: 8),
                        SizedBox(
                          width: double.infinity,
                          child: OutlinedButton.icon(
                            onPressed:
                                gestionandoCopia ? null : restaurarCopia,
                            icon: const Icon(Icons.restore),
                            label: const Text('Restaurar copia de seguridad'),
                          ),
                        ),
                        if (gestionandoCopia) ...[
                          const SizedBox(height: 14),
                          const LinearProgressIndicator(),
                          const SizedBox(height: 6),
                          const Text(
                            'Procesando respaldo…',
                            style: TextStyle(color: Colors.grey),
                          ),
                        ],
                        const SizedBox(height: 8),
                        const Text(
                          'Conserva la contraseña en un lugar seguro. Sin ella no podrás descifrar el respaldo.',
                          style: TextStyle(fontSize: 12, color: Colors.grey),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}
