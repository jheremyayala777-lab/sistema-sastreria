import 'notificaciones.dart';
import 'package:flutter/material.dart';
import 'package:sistema_sastreria/database.dart';
import 'package:sistema_sastreria/models.dart';

import 'clientes.dart';
import 'pagos.dart';
import 'calendario.dart';

class PedidosService {
  Future<int> registrarPedido({
    required int clienteId,
    required String descripcion,
    required DateTime fechaEntrega,
    required int precioTotal,
    String? observaciones,
    List<Prenda> prendas = const [],
  }) async {
    if (descripcion.trim().isEmpty) {
      throw ArgumentError('La descripción del pedido es obligatoria');
    }

    if (precioTotal < 0) {
      throw ArgumentError('El precio no puede ser negativo');
    }

    if (fechaEntrega.isBefore(DateTime.now())) {
      throw ArgumentError('La fecha de entrega no puede estar en el pasado');
    }

    final db = await DatabaseHelper.instance.database;

    return db.transaction((txn) async {
      final clientes = await txn.query(
        'clientes',
        columns: ['id'],
        where: 'id = ?',
        whereArgs: [clienteId],
      );

      if (clientes.isEmpty) {
        throw StateError('El cliente seleccionado no existe');
      }

      final pedidoId = await txn.insert('pedidos', {
        'cliente_id': clienteId,
        'descripcion': descripcion.trim(),
        'fecha_creacion': DateTime.now().toIso8601String(),
        'fecha_entrega': fechaEntrega.toIso8601String(),
        'estado_trabajo': 'pendiente',
        'precio_total': precioTotal,
        'observaciones': observaciones,
      });

      for (final prenda in prendas) {
        if (prenda.tipo.trim().isEmpty || prenda.cantidad <= 0) {
          throw ArgumentError('Revisa el tipo y cantidad de las prendas');
        }

        await txn.insert('prendas', {
          'pedido_id': pedidoId,
          'tipo': prenda.tipo.trim(),
          'cantidad': prenda.cantidad,
          'medidas': prenda.medidas,
          'observaciones': prenda.observaciones,
        });
      }

      return pedidoId;
    });
  }

  Future<List<Pedido>> obtenerPedidos() async {
    final db = await DatabaseHelper.instance.database;
    final resultados = await db.query(
      'pedidos',
      orderBy: 'fecha_entrega ASC',
    );

    return resultados.map((fila) => Pedido.fromMap(fila)).toList();
  }

  Future<List<Pedido>> obtenerPedidosCliente(int clienteId) async {
    final db = await DatabaseHelper.instance.database;
    final resultados = await db.query(
      'pedidos',
      where: 'cliente_id = ?',
      whereArgs: [clienteId],
      orderBy: 'fecha_creacion DESC',
    );

    return resultados.map((fila) => Pedido.fromMap(fila)).toList();
  }

  Future<Pedido?> obtenerPedidoPorId(int id) async {
    final db = await DatabaseHelper.instance.database;
    final resultados = await db.query(
      'pedidos',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );

    if (resultados.isEmpty) return null;
    return Pedido.fromMap(resultados.first);
  }

  Future<List<Prenda>> obtenerPrendas(int pedidoId) async {
    final db = await DatabaseHelper.instance.database;
    final resultados = await db.query(
      'prendas',
      where: 'pedido_id = ?',
      whereArgs: [pedidoId],
    );

    return resultados.map((fila) => Prenda.fromMap(fila)).toList();
  }

  Future<int> actualizarEstado(int pedidoId, String nuevoEstado) async {
    const estadosPermitidos = [
      'pendiente',
      'en_proceso',
      'listo',
      'entregado',
      'cancelado',
    ];

    if (!estadosPermitidos.contains(nuevoEstado)) {
      throw ArgumentError('Estado de trabajo no válido');
    }

    final db = await DatabaseHelper.instance.database;

    return db.update(
      'pedidos',
      {'estado_trabajo': nuevoEstado},
      where: 'id = ?',
      whereArgs: [pedidoId],
    );
  }

  Future<int> actualizarPedido(Pedido pedido) async {
    if (pedido.id == null) {
      throw ArgumentError('El pedido no tiene un ID válido');
    }

    if (pedido.descripcion.trim().isEmpty || pedido.precioTotal < 0) {
      throw ArgumentError('Revisa la descripción y el precio');
    }

    final db = await DatabaseHelper.instance.database;

    return db.update(
      'pedidos',
      {
        'descripcion': pedido.descripcion.trim(),
        'fecha_entrega': pedido.fechaEntrega,
        'estado_trabajo': pedido.estadoTrabajo,
        'precio_total': pedido.precioTotal,
        'observaciones': pedido.observaciones,
      },
      where: 'id = ?',
      whereArgs: [pedido.id],
    );
  }

  Future<void> guardarEventoCalendario(
    int pedidoId,
    String eventoId,
  ) async {
    final db = await DatabaseHelper.instance.database;

    await db.update(
      'pedidos',
      {'calendar_event_id': eventoId},
      where: 'id = ?',
      whereArgs: [pedidoId],
    );
  }

  Future<String?> obtenerEventoCalendario(int pedidoId) async {
    final db = await DatabaseHelper.instance.database;

    final resultado = await db.query(
      'pedidos',
      columns: ['calendar_event_id'],
      where: 'id = ?',
      whereArgs: [pedidoId],
      limit: 1,
    );

    if (resultado.isEmpty) return null;
    return resultado.first['calendar_event_id'] as String?;
  }

  Future<void> crearEventoParaPedido({
    required int pedidoId,
    required int calendarioId,
    required String nombreCliente,
    required String descripcion,
    required DateTime fechaEntrega,
  }) async {
    final eventoExistente = await obtenerEventoCalendario(pedidoId);
    if (eventoExistente != null) return;

    final eventoId = await CalendarioService.crearEvento(
      calendarioId: calendarioId,
      titulo: 'Entrega de pedido #$pedidoId - $nombreCliente',
      descripcion: descripcion,
      fechaInicio: fechaEntrega,
    );

    if (eventoId != null) {
      await guardarEventoCalendario(pedidoId, eventoId);
    }
  }

  Future<void> entregarPedido(int pedidoId) async {
    final db = await DatabaseHelper.instance.database;

    final pedido = await db.query(
      'pedidos',
      columns: ['id', 'calendar_event_id'],
      where: 'id = ?',
      whereArgs: [pedidoId],
      limit: 1,
    );

    if (pedido.isEmpty) {
      throw Exception('El pedido no existe');
    }

    final eventoId = pedido.first['calendar_event_id'] as String?;

    // La entrega no debe bloquearse si el calendario no está disponible.
    if (eventoId != null) {
      try {
        await CalendarioService.eliminarEvento(eventoId);
        await db.update(
          'pedidos',
          {'calendar_event_id': null},
          where: 'id = ?',
          whereArgs: [pedidoId],
        );
      } catch (_) {
        // Se conserva el ID para poder intentar eliminar el evento después.
      }
    }

    await db.update(
      'pedidos',
      {'estado_trabajo': 'entregado'},
      where: 'id = ?',
      whereArgs: [pedidoId],
    );
  }
}

// ------------------------------------------------------------
// PANTALLA DE PEDIDOS
// ------------------------------------------------------------

class PedidosPage extends StatefulWidget {
  const PedidosPage({super.key});

  @override
  State<PedidosPage> createState() => _PedidosPageState();
}

class _PedidosPageState extends State<PedidosPage> {
  final PedidosService _pedidosService = PedidosService();
  final PagosService _pagosService = PagosService();
  final ClientesService _clientesService = ClientesService();

  List<Pedido> pedidos = [];
  List<Cliente> clientes = [];
  bool cargando = true;
  String filtro = 'todos';

  @override
  void initState() {
    super.initState();
    cargarDatos();
  }

  Future<void> cargarDatos() async {
    setState(() => cargando = true);

    try {
      final resultados = await Future.wait([
        _pedidosService.obtenerPedidos(),
        _clientesService.obtenerClientes(),
      ]);

      if (!mounted) return;

      setState(() {
        pedidos = resultados[0] as List<Pedido>;
        clientes = resultados[1] as List<Cliente>;
        cargando = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => cargando = false);
      mensaje('No se pudieron cargar los pedidos: $e');
    }
  }

  void mensaje(String texto) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(texto)),
    );
  }

  String nombreCliente(int clienteId) {
    final cliente = clientes.where((c) => c.id == clienteId);
    return cliente.isEmpty ? 'Cliente no encontrado' : cliente.first.nombre;
  }

  List<Pedido> get pedidosFiltrados {
    if (filtro == 'todos') return pedidos;

    return pedidos
        .where((pedido) => pedido.estadoTrabajo == filtro)
        .toList();
  }

  String formatoDinero(int centimos) {
    return 'S/ ${(centimos / 100).toStringAsFixed(2)}';
  }

  String formatoFecha(String fecha) {
    final date = DateTime.tryParse(fecha);
    if (date == null) return fecha;

    return '${date.day.toString().padLeft(2, '0')}/'
        '${date.month.toString().padLeft(2, '0')}/'
        '${date.year} - '
        '${date.hour.toString().padLeft(2, '0')}:'
        '${date.minute.toString().padLeft(2, '0')}';
  }

  String textoEstado(String estado) {
    switch (estado) {
      case 'pendiente':
        return 'Pendiente';
      case 'en_proceso':
        return 'En proceso';
      case 'listo':
        return 'Listo para entregar';
      case 'entregado':
        return 'Entregado';
      case 'cancelado':
        return 'Cancelado';
      default:
        return estado;
    }
  }

  Color colorEstado(String estado) {
    switch (estado) {
      case 'pendiente':
        return Colors.orange;
      case 'en_proceso':
        return Colors.blue;
      case 'listo':
        return Colors.green;
      case 'entregado':
        return Colors.teal;
      case 'cancelado':
        return Colors.red;
      default:
        return Colors.grey;
    }
  }

  Future<void> abrirFormulario() async {
    if (clientes.isEmpty) {
      mensaje('Primero debes registrar al menos un cliente.');
      return;
    }

    final creado = await showDialog<bool>(
      context: context,
      builder: (_) => FormularioPedido(clientes: clientes),
    );

    if (creado == true) {
      await cargarDatos();
      mensaje('Pedido registrado correctamente.');
    }
  }

  Future<void> cambiarEstado(Pedido pedido, String estado) async {
    try {
      if (estado == 'entregado') {
        await _pedidosService.entregarPedido(pedido.id!);
      } else {
        await _pedidosService.actualizarEstado(pedido.id!, estado);
      }

      try {
        if (estado == 'entregado' || estado == 'cancelado') {
          await NotificacionesService.cancelarRecordatoriosPedido(
            pedido.id!,
          );
        } else {
          final fecha = DateTime.tryParse(pedido.fechaEntrega);
          if (fecha != null) {
            await NotificacionesService.programarRecordatoriosPedido(
              pedidoId: pedido.id!,
              nombreCliente: nombreCliente(pedido.clienteId),
              fechaEntrega: fecha,
            );
          }
        }
        await NotificacionesService.programarResumenDiario();
      } catch (e) {
        // No impedir la actualización del pedido si falla una notificación.
        debugPrint('No se pudo actualizar el recordatorio: $e');
      }

      await cargarDatos();
      mensaje('Estado del pedido actualizado.');
    } catch (e) {
      mensaje('No se pudo actualizar el pedido: $e');
    }
  }

  Future<void> registrarOtroPago(Pedido pedido) async {
    final montoController = TextEditingController();
    String metodo = 'efectivo';

    final confirmado = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, actualizarDialogo) {
            return AlertDialog(
              title: const Text('Registrar pago'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('Pedido #${pedido.id}'),
                  const SizedBox(height: 12),
                  TextField(
                    controller: montoController,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: const InputDecoration(
                      labelText: 'Monto en soles',
                      prefixText: 'S/ ',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    initialValue: metodo,
                    decoration: const InputDecoration(
                      labelText: 'Método de pago',
                      border: OutlineInputBorder(),
                    ),
                    items: const [
                      DropdownMenuItem(
                        value: 'efectivo',
                        child: Text('Efectivo'),
                      ),
                      DropdownMenuItem(
                        value: 'transferencia',
                        child: Text('Transferencia'),
                      ),
                      DropdownMenuItem(
                        value: 'yape',
                        child: Text('Yape'),
                      ),
                      DropdownMenuItem(
                        value: 'plin',
                        child: Text('Plin'),
                      ),
                    ],
                    onChanged: (value) {
                      if (value != null) {
                        actualizarDialogo(() => metodo = value);
                      }
                    },
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext, false),
                  child: const Text('Cancelar'),
                ),
                FilledButton(
                  onPressed: () => Navigator.pop(dialogContext, true),
                  child: const Text('Guardar pago'),
                ),
              ],
            );
          },
        );
      },
    );

    if (confirmado != true) {
      montoController.dispose();
      return;
    }

    try {
      final monto = double.parse(
        montoController.text.trim().replaceAll(',', '.'),
      );

      await _pagosService.registrarPago(
        pedidoId: pedido.id!,
        monto: (monto * 100).round(),
        metodo: metodo,
      );

      await cargarDatos();
      mensaje('Pago registrado correctamente.');
    } catch (e) {
      mensaje('No se pudo registrar el pago: $e');
    } finally {
      montoController.dispose();
    }
  }

  Future<void> verDetalle(Pedido pedido) async {
    final prendas = await _pedidosService.obtenerPrendas(pedido.id!);
    final resumen = await _pagosService.obtenerResumen(pedido.id!);
    final pagos = await _pagosService.obtenerPagos(pedido.id!);

    if (!mounted) return;

    showDialog(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: Text('Pedido #${pedido.id}'),
          content: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  nombreCliente(pedido.clienteId),
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                Text('Descripción: ${pedido.descripcion}'),
                const SizedBox(height: 8),
                Text('Entrega: ${formatoFecha(pedido.fechaEntrega)}'),
                const SizedBox(height: 8),
                Text('Estado: ${textoEstado(pedido.estadoTrabajo)}'),
                if (pedido.observaciones?.isNotEmpty == true) ...[
                  const SizedBox(height: 8),
                  Text('Observaciones: ${pedido.observaciones}'),
                ],
                const Divider(height: 24),
                const Text(
                  'Prendas',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                if (prendas.isEmpty)
                  const Text('No se registraron prendas.')
                else
                  ...prendas.map(
                    (prenda) => Text('${prenda.cantidad} × ${prenda.tipo}'),
                  ),
                const Divider(height: 24),
                const Text(
                  'Resumen de pagos',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                Text('Precio: ${formatoDinero(resumen['precio_total']!)}'),
                Text('Pagado: ${formatoDinero(resumen['total_pagado']!)}'),
                Text(
                  'Saldo: ${formatoDinero(resumen['saldo_pendiente']!)}',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 12),
                const Text(
                  'Historial de pagos',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                if (pagos.isEmpty)
                  const Text('Todavía no hay pagos.')
                else
                  ...pagos.map(
                    (pago) => Text(
                      '${formatoDinero(pago.monto)} · ${pago.metodo}',
                    ),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cerrar'),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final lista = pedidosFiltrados;

    return Scaffold(
      body: cargando
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: cargarDatos,
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                    child: Row(
                      children: [
                        Expanded(
                          child: DropdownButtonFormField<String>(
                            initialValue: filtro,
                            decoration: const InputDecoration(
                              labelText: 'Filtrar pedidos',
                              border: OutlineInputBorder(),
                              contentPadding: EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 10,
                              ),
                            ),
                            items: const [
                              DropdownMenuItem(
                                value: 'todos',
                                child: Text('Todos'),
                              ),
                              DropdownMenuItem(
                                value: 'pendiente',
                                child: Text('Pendientes'),
                              ),
                              DropdownMenuItem(
                                value: 'en_proceso',
                                child: Text('En proceso'),
                              ),
                              DropdownMenuItem(
                                value: 'listo',
                                child: Text('Listos'),
                              ),
                              DropdownMenuItem(
                                value: 'entregado',
                                child: Text('Entregados'),
                              ),
                              DropdownMenuItem(
                                value: 'cancelado',
                                child: Text('Cancelados'),
                              ),
                            ],
                            onChanged: (value) {
                              if (value != null) {
                                setState(() => filtro = value);
                              }
                            },
                          ),
                        ),
                        const SizedBox(width: 10),
                        IconButton.filled(
                          onPressed: cargarDatos,
                          icon: const Icon(Icons.refresh),
                          tooltip: 'Actualizar',
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: lista.isEmpty
                        ? ListView(
                            children: const [
                              SizedBox(height: 100),
                              Icon(
                                Icons.receipt_long_outlined,
                                size: 60,
                                color: Colors.grey,
                              ),
                              SizedBox(height: 12),
                              Center(
                                child: Text('No hay pedidos para mostrar.'),
                              ),
                            ],
                          )
                        : ListView.separated(
                            padding: const EdgeInsets.all(16),
                            itemCount: lista.length,
                            separatorBuilder: (context, index) =>
                                const SizedBox(height: 10),
                            itemBuilder: (context, index) {
                              final pedido = lista[index];

                              return Card(
                                child: Padding(
                                  padding: const EdgeInsets.all(14),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Expanded(
                                            child: Text(
                                              'Pedido #${pedido.id}',
                                              style: const TextStyle(
                                                fontWeight: FontWeight.bold,
                                                fontSize: 16,
                                              ),
                                            ),
                                          ),
                                          PopupMenuButton<String>(
                                            onSelected: (estado) =>
                                                cambiarEstado(pedido, estado),
                                            itemBuilder: (context) => const [
                                              PopupMenuItem(
                                                value: 'pendiente',
                                                child: Text('Pendiente'),
                                              ),
                                              PopupMenuItem(
                                                value: 'en_proceso',
                                                child: Text('En proceso'),
                                              ),
                                              PopupMenuItem(
                                                value: 'listo',
                                                child: Text('Listo'),
                                              ),
                                              PopupMenuItem(
                                                value: 'entregado',
                                                child: Text('Entregado'),
                                              ),
                                              PopupMenuItem(
                                                value: 'cancelado',
                                                child: Text('Cancelado'),
                                              ),
                                            ],
                                          ),
                                        ],
                                      ),
                                      Text(
                                        nombreCliente(pedido.clienteId),
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      const SizedBox(height: 6),
                                      Text(pedido.descripcion),
                                      const SizedBox(height: 8),
                                      Row(
                                        children: [
                                          const Icon(
                                            Icons.calendar_today_outlined,
                                            size: 16,
                                          ),
                                          const SizedBox(width: 6),
                                          Expanded(
                                            child: Text(
                                              formatoFecha(pedido.fechaEntrega),
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 10),
                                      Row(
                                        children: [
                                          Chip(
                                            label: Text(
                                              textoEstado(pedido.estadoTrabajo),
                                            ),
                                            backgroundColor:
                                                colorEstado(pedido.estadoTrabajo)
                                                    .withValues(alpha: 0.12),
                                            labelStyle: TextStyle(
                                              color: colorEstado(
                                                pedido.estadoTrabajo,
                                              ),
                                            ),
                                          ),
                                          const Spacer(),
                                          Text(
                                            formatoDinero(pedido.precioTotal),
                                            style: const TextStyle(
                                              fontWeight: FontWeight.bold,
                                              fontSize: 16,
                                            ),
                                          ),
                                        ],
                                      ),
                                      FutureBuilder<int>(
                                        future: _pagosService
                                            .obtenerSaldoPendiente(pedido.id!),
                                        builder: (context, snapshot) {
                                          if (!snapshot.hasData) {
                                            return const SizedBox.shrink();
                                          }

                                          final saldo = snapshot.data!;

                                          return Row(
                                            children: [
                                              Expanded(
                                                child: Text(
                                                  saldo <= 0
                                                      ? 'Pagado completamente'
                                                      : 'Saldo pendiente: ${formatoDinero(saldo)}',
                                                  style: TextStyle(
                                                    color: saldo <= 0
                                                        ? Colors.green
                                                        : Colors.deepOrange,
                                                    fontWeight: FontWeight.w600,
                                                  ),
                                                ),
                                              ),
                                              if (saldo > 0)
                                                TextButton.icon(
                                                  onPressed: () =>
                                                      registrarOtroPago(pedido),
                                                  icon: const Icon(
                                                    Icons.payments_outlined,
                                                  ),
                                                  label: const Text('Abonar'),
                                                ),
                                            ],
                                          );
                                        },
                                      ),
                                      Align(
                                        alignment: Alignment.centerRight,
                                        child: TextButton.icon(
                                          onPressed: () => verDetalle(pedido),
                                          icon: const Icon(
                                            Icons.visibility_outlined,
                                          ),
                                          label: const Text('Ver detalle'),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                  ),
                ],
              ),
            ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: abrirFormulario,
        icon: const Icon(Icons.add),
        label: const Text('Nuevo pedido'),
      ),
    );
  }
}

// ------------------------------------------------------------
// FORMULARIO PARA REGISTRAR PEDIDOS
// ------------------------------------------------------------

class FormularioPedido extends StatefulWidget {
  final List<Cliente> clientes;

  const FormularioPedido({
    super.key,
    required this.clientes,
  });

  @override
  State<FormularioPedido> createState() => _FormularioPedidoState();
}

class _FormularioPedidoState extends State<FormularioPedido> {
  final _formKey = GlobalKey<FormState>();
  final _descripcionController = TextEditingController();
  final _observacionesController = TextEditingController();
  final _precioController = TextEditingController();
  final _adelantoController = TextEditingController();
  final _prendaController = TextEditingController();
  final _cantidadController = TextEditingController(text: '1');

  final PedidosService _pedidosService = PedidosService();
  final PagosService _pagosService = PagosService();

  int? clienteSeleccionado;
  DateTime fechaEntrega = DateTime.now().add(const Duration(days: 1));
  TimeOfDay horaEntrega = const TimeOfDay(hour: 17, minute: 0);

  String metodoPago = 'efectivo';
  bool guardando = false;

  final List<Prenda> prendas = [];

  @override
  void initState() {
    super.initState();
    if (widget.clientes.isNotEmpty) {
      clienteSeleccionado = widget.clientes.first.id;
    }
  }

  @override
  void dispose() {
    _descripcionController.dispose();
    _observacionesController.dispose();
    _precioController.dispose();
    _adelantoController.dispose();
    _prendaController.dispose();
    _cantidadController.dispose();
    super.dispose();
  }

  String fechaTexto(DateTime fecha) {
    return '${fecha.day.toString().padLeft(2, '0')}/'
        '${fecha.month.toString().padLeft(2, '0')}/'
        '${fecha.year}';
  }

  Future<void> seleccionarFecha() async {
    final seleccion = await showDatePicker(
      context: context,
      initialDate: fechaEntrega,
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 3650)),
    );

    if (seleccion != null) {
      setState(() => fechaEntrega = seleccion);
    }
  }

  Future<void> seleccionarHora() async {
    final seleccion = await showTimePicker(
      context: context,
      initialTime: horaEntrega,
    );

    if (seleccion != null) {
      setState(() => horaEntrega = seleccion);
    }
  }

  void agregarPrenda() {
    final tipo = _prendaController.text.trim();
    final cantidad = int.tryParse(_cantidadController.text.trim());

    if (tipo.isEmpty || cantidad == null || cantidad <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Escribe una prenda y una cantidad válida.'),
        ),
      );
      return;
    }

    setState(() {
      prendas.add(
        Prenda(
          pedidoId: 0,
          tipo: tipo,
          cantidad: cantidad,
        ),
      );

      _prendaController.clear();
      _cantidadController.text = '1';
    });
  }

  Future<void> guardarPedido() async {
    if (!_formKey.currentState!.validate()) return;

    if (clienteSeleccionado == null) return;

    final precio = double.parse(
      _precioController.text.trim().replaceAll(',', '.'),
    );

    final adelantoTexto = _adelantoController.text.trim();
    final adelanto = adelantoTexto.isEmpty
        ? 0.0
        : double.parse(adelantoTexto.replaceAll(',', '.'));

    if (adelanto < 0 || adelanto > precio) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('El adelanto no puede superar el precio total.'),
        ),
      );
      return;
    }

    final fechaCompleta = DateTime(
      fechaEntrega.year,
      fechaEntrega.month,
      fechaEntrega.day,
      horaEntrega.hour,
      horaEntrega.minute,
    );

    if (fechaCompleta.isBefore(DateTime.now())) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Selecciona una fecha y hora futura.'),
        ),
      );
      return;
    }

    setState(() => guardando = true);

    try {
      final pedidoId = await _pedidosService.registrarPedido(
        clienteId: clienteSeleccionado!,
        descripcion: _descripcionController.text,
        fechaEntrega: fechaCompleta,
        precioTotal: (precio * 100).round(),
        observaciones: _observacionesController.text.trim().isEmpty
            ? null
            : _observacionesController.text.trim(),
        prendas: prendas,
      );

      if (adelanto > 0) {
        await _pagosService.registrarPago(
          pedidoId: pedidoId,
          monto: (adelanto * 100).round(),
          metodo: metodoPago,
          observaciones: 'Adelanto inicial',
        );
      }


      // Crear evento en el calendario Android seleccionado.
      try {
        final db = await DatabaseHelper.instance.database;

        final configuracion = await db.query(
          'configuracion',
          where: 'clave = ?',
          whereArgs: ['calendario_id'],
          limit: 1,
        );

        if (configuracion.isNotEmpty) {
          final calendarioId = int.tryParse(
            configuracion.first['valor']?.toString() ?? '',
          );

          if (calendarioId != null) {
            final cliente = widget.clientes.firstWhere(
              (c) => c.id == clienteSeleccionado,
            );

            await _pedidosService.crearEventoParaPedido(
              pedidoId: pedidoId,
              calendarioId: calendarioId,
              nombreCliente: cliente.nombre,
              descripcion: _descripcionController.text.trim(),
              fechaEntrega: fechaCompleta,
            );
          }
        }
      } catch (e) {
        debugPrint('No se pudo crear el evento de calendario: $e');
      }

      // Programar avisos locales para la fecha de entrega.
      try {
        final cliente = widget.clientes.firstWhere(
          (c) => c.id == clienteSeleccionado,
        );
        await NotificacionesService.programarRecordatoriosPedido(
          pedidoId: pedidoId,
          nombreCliente: cliente.nombre,
          fechaEntrega: fechaCompleta,
        );
        await NotificacionesService.programarResumenDiario();
      } catch (e) {
        // Un fallo de notificaciones no debe impedir guardar el pedido.
        debugPrint('No se pudieron programar las notificaciones: $e');
      }

      if (!mounted) return;
      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error al guardar el pedido: $e')),
      );
    } finally {
      if (mounted) {
        setState(() => guardando = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Registrar nuevo pedido'),
      content: SizedBox(
        width: 500,
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                DropdownButtonFormField<int>(
                  initialValue: clienteSeleccionado,
                  decoration: const InputDecoration(
                    labelText: 'Cliente',
                    border: OutlineInputBorder(),
                  ),
                  items: widget.clientes.map((cliente) {
                    return DropdownMenuItem<int>(
                      value: cliente.id,
                      child: Text(
                        cliente.nombre,
                        overflow: TextOverflow.ellipsis,
                      ),
                    );
                  }).toList(),
                  onChanged: (value) {
                    setState(() => clienteSeleccionado = value);
                  },
                  validator: (value) =>
                      value == null ? 'Selecciona un cliente' : null,
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: _descripcionController,
                  decoration: const InputDecoration(
                    labelText: 'Descripción del trabajo',
                    hintText: 'Ej. Confección de traje completo',
                    border: OutlineInputBorder(),
                  ),
                  maxLines: 2,
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'La descripción es obligatoria';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 18),
                const Text(
                  'Prendas',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      flex: 3,
                      child: TextField(
                        controller: _prendaController,
                        decoration: const InputDecoration(
                          labelText: 'Tipo de prenda',
                          hintText: 'Ej. Pantalón',
                          border: OutlineInputBorder(),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: _cantidadController,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Cant.',
                          border: OutlineInputBorder(),
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: agregarPrenda,
                      icon: const Icon(Icons.add_circle),
                      tooltip: 'Agregar prenda',
                    ),
                  ],
                ),
                if (prendas.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  ...prendas.asMap().entries.map((entry) {
                    final index = entry.key;
                    final prenda = entry.value;

                    return ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: Text(prenda.tipo),
                      subtitle: Text('Cantidad: ${prenda.cantidad}'),
                      trailing: IconButton(
                        icon: const Icon(
                          Icons.delete_outline,
                          color: Colors.red,
                        ),
                        onPressed: () {
                          setState(() => prendas.removeAt(index));
                        },
                      ),
                    );
                  }),
                ],
                const SizedBox(height: 18),
                const Text(
                  'Fecha y hora de entrega',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: seleccionarFecha,
                        icon: const Icon(Icons.calendar_month),
                        label: Text(fechaTexto(fechaEntrega)),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: seleccionarHora,
                        icon: const Icon(Icons.access_time),
                        label: Text(horaEntrega.format(context)),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                TextFormField(
                  controller: _precioController,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: const InputDecoration(
                    labelText: 'Precio total',
                    prefixText: 'S/ ',
                    border: OutlineInputBorder(),
                  ),
                  validator: (value) {
                    final numero = double.tryParse(
                      (value ?? '').trim().replaceAll(',', '.'),
                    );

                    if (numero == null || numero < 0) {
                      return 'Escribe un precio válido';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: _adelantoController,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: const InputDecoration(
                    labelText: 'Adelanto inicial (opcional)',
                    prefixText: 'S/ ',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: metodoPago,
                  decoration: const InputDecoration(
                    labelText: 'Método del adelanto',
                    border: OutlineInputBorder(),
                  ),
                  items: const [
                    DropdownMenuItem(
                      value: 'efectivo',
                      child: Text('Efectivo'),
                    ),
                    DropdownMenuItem(
                      value: 'transferencia',
                      child: Text('Transferencia'),
                    ),
                    DropdownMenuItem(
                      value: 'yape',
                      child: Text('Yape'),
                    ),
                    DropdownMenuItem(
                      value: 'plin',
                      child: Text('Plin'),
                    ),
                  ],
                  onChanged: (value) {
                    if (value != null) {
                      setState(() => metodoPago = value);
                    }
                  },
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: _observacionesController,
                  decoration: const InputDecoration(
                    labelText: 'Observaciones (opcional)',
                    border: OutlineInputBorder(),
                  ),
                  maxLines: 2,
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: guardando ? null : () => Navigator.pop(context, false),
          child: const Text('Cancelar'),
        ),
        FilledButton.icon(
          onPressed: guardando ? null : guardarPedido,
          icon: guardando
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.save),
          label: Text(guardando ? 'Guardando...' : 'Guardar pedido'),
        ),
      ],
    );
  }
}
