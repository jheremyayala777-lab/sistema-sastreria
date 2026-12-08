
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'pedidos.dart';
import 'models.dart';
import 'clientes.dart';

class CalendarioPage extends StatefulWidget {
  const CalendarioPage({super.key});

  @override
  State<CalendarioPage> createState() => _CalendarioPageState();
}

class _CalendarioPageState extends State<CalendarioPage> {
  final PedidosService _pedidosService = PedidosService();
  final ClientesService _clientesService = ClientesService();

  DateTime mesSeleccionado = DateTime.now();
  DateTime diaSeleccionado = DateTime.now();

  List<Pedido> pedidos = [];
  List<Cliente> clientes = [];
  bool cargando = true;
  String? error;

  @override
  void initState() {
    super.initState();
    cargarDatos();
  }

  Future<void> cargarDatos() async {
    setState(() {
      cargando = true;
      error = null;
    });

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
      setState(() {
        error = e.toString();
        cargando = false;
      });
    }
  }

  Cliente? buscarCliente(int id) {
    for (final cliente in clientes) {
      if (cliente.id == id) return cliente;
    }
    return null;
  }

  DateTime fechaPedido(Pedido pedido) {
    return DateTime.tryParse(pedido.fechaEntrega) ?? DateTime.now();
  }

  List<Pedido> pedidosDelDia(DateTime fecha) {
    return pedidos.where((pedido) {
      final entrega = fechaPedido(pedido);
      return entrega.year == fecha.year &&
          entrega.month == fecha.month &&
          entrega.day == fecha.day;
    }).toList()
      ..sort((a, b) => fechaPedido(a).compareTo(fechaPedido(b)));
  }

  bool mismoDia(DateTime a, DateTime b) {
    return a.year == b.year &&
        a.month == b.month &&
        a.day == b.day;
  }

  void cambiarMes(int cantidad) {
    setState(() {
      mesSeleccionado = DateTime(
        mesSeleccionado.year,
        mesSeleccionado.month + cantidad,
      );
      diaSeleccionado = DateTime(
        mesSeleccionado.year,
        mesSeleccionado.month,
        1,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    if (cargando) {
      return const Center(child: CircularProgressIndicator());
    }

    if (error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.error_outline, size: 45, color: Colors.red),
              const SizedBox(height: 12),
              Text(error!, textAlign: TextAlign.center),
              const SizedBox(height: 12),
              ElevatedButton(
                onPressed: cargarDatos,
                child: const Text('Volver a intentar'),
              ),
            ],
          ),
        ),
      );
    }

    final pedidosDia = pedidosDelDia(diaSeleccionado);

    return RefreshIndicator(
      onRefresh: cargarDatos,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _construirEncabezado(),
          const SizedBox(height: 16),
          _construirCalendario(),
          const SizedBox(height: 22),
          Row(
            children: [
              const Icon(Icons.event_note, color: Color(0xFF172B4D)),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  DateFormat('EEEE d MMMM yyyy', 'es').format(diaSeleccionado),
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF172B4D),
                  ),
                ),
              ),
              Text('${pedidosDia.length} pedidos'),
            ],
          ),
          const SizedBox(height: 12),
          if (pedidosDia.isEmpty)
            _construirVacio()
          else
            ...pedidosDia.map(_construirTarjetaPedido),
          const SizedBox(height: 20),
        ],
      ),
    );
  }

  Widget _construirEncabezado() {
    return Row(
      children: [
        const Expanded(
          child: Text(
            'Calendario de entregas',
            style: TextStyle(
              fontSize: 21,
              fontWeight: FontWeight.bold,
              color: Color(0xFF172B4D),
            ),
          ),
        ),
        IconButton(
          tooltip: 'Actualizar',
          onPressed: cargarDatos,
          icon: const Icon(Icons.refresh),
        ),
        TextButton(
          onPressed: () {
            setState(() {
              mesSeleccionado = DateTime.now();
              diaSeleccionado = DateTime.now();
            });
          },
          child: const Text('Hoy'),
        ),
      ],
    );
  }

  Widget _construirCalendario() {
    final primerDia = DateTime(
      mesSeleccionado.year,
      mesSeleccionado.month,
      1,
    );

    final diasDelMes = DateTime(
      mesSeleccionado.year,
      mesSeleccionado.month + 1,
      0,
    ).day;

    final espaciosIniciales = primerDia.weekday - 1;
    final totalCeldas = ((espaciosIniciales + diasDelMes + 6) ~/ 7) * 7;

    const nombresDias = ['L', 'M', 'X', 'J', 'V', 'S', 'D'];

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          Row(
            children: [
              IconButton(
                onPressed: () => cambiarMes(-1),
                icon: const Icon(Icons.chevron_left),
              ),
              Expanded(
                child: Text(
                  DateFormat('MMMM yyyy', 'es').format(mesSeleccionado),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              IconButton(
                onPressed: () => cambiarMes(1),
                icon: const Icon(Icons.chevron_right),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: nombresDias.map((dia) {
              return Expanded(
                child: Center(
                  child: Text(
                    dia,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      color: Colors.grey,
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 8),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: totalCeldas,
            gridDelegate:
                const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 7,
              mainAxisSpacing: 5,
              crossAxisSpacing: 5,
            ),
            itemBuilder: (context, index) {
              final numeroDia = index - espaciosIniciales + 1;

              if (numeroDia < 1 || numeroDia > diasDelMes) {
                return const SizedBox.shrink();
              }

              final fecha = DateTime(
                mesSeleccionado.year,
                mesSeleccionado.month,
                numeroDia,
              );

              final seleccionado = mismoDia(fecha, diaSeleccionado);
              final hoy = mismoDia(fecha, DateTime.now());
              final tienePedidos = pedidos.any(
                (pedido) => mismoDia(fechaPedido(pedido), fecha),
              );

              return InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: () {
                  setState(() {
                    diaSeleccionado = fecha;
                  });
                },
                child: Container(
                  decoration: BoxDecoration(
                    color: seleccionado
                        ? const Color(0xFF172B4D)
                        : hoy
                            ? const Color(0xFFE0E7FF)
                            : Colors.transparent,
                    borderRadius: BorderRadius.circular(10),
                    border: hoy && !seleccionado
                        ? Border.all(color: const Color(0xFF2563EB))
                        : null,
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        '$numeroDia',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: seleccionado
                              ? Colors.white
                              : const Color(0xFF172B4D),
                        ),
                      ),
                      const SizedBox(height: 3),
                      if (tienePedidos)
                        Container(
                          width: 5,
                          height: 5,
                          decoration: BoxDecoration(
                            color: seleccionado
                                ? Colors.white
                                : const Color(0xFF0F766E),
                            shape: BoxShape.circle,
                          ),
                        )
                      else
                        const SizedBox(height: 5),
                    ],
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _construirVacio() {
    return Container(
      padding: const EdgeInsets.all(25),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
      ),
      child: const Column(
        children: [
          Icon(
            Icons.event_available,
            size: 45,
            color: Colors.grey,
          ),
          SizedBox(height: 10),
          Text(
            'No hay entregas para este día',
            style: TextStyle(
              color: Colors.grey,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  Widget _construirTarjetaPedido(Pedido pedido) {
    final cliente = buscarCliente(pedido.clienteId);
    final hora = DateFormat('HH:mm').format(fechaPedido(pedido));

    final estado = pedido.estadoTrabajo.toLowerCase();

    final Color colorEstado;
    switch (estado) {
      case 'entregado':
        colorEstado = Colors.green;
        break;
      case 'listo':
        colorEstado = Colors.blue;
        break;
      case 'en_proceso':
        colorEstado = Colors.orange;
        break;
      case 'cancelado':
        colorEstado = Colors.red;
        break;
      default:
        colorEstado = Colors.grey;
    }

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      color: Colors.white,
      child: ListTile(
        contentPadding: const EdgeInsets.all(12),
        leading: CircleAvatar(
          backgroundColor: colorEstado.withValues(alpha: 0.12),
          child: Icon(Icons.content_cut, color: colorEstado),
        ),
        title: Text(
          cliente?.nombre ?? 'Cliente no encontrado',
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(pedido.descripcion),
              const SizedBox(height: 5),
              Text('Hora de entrega: $hora'),
              const SizedBox(height: 5),
              Text(
                'Estado: ${pedido.estadoTrabajo}',
                style: TextStyle(
                  color: colorEstado,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
        trailing: const Icon(Icons.chevron_right),
        onTap: () {
          showDialog(
            context: context,
            builder: (context) => AlertDialog(
              title: const Text('Detalle del pedido'),
              content: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('Cliente: ${cliente?.nombre ?? "No encontrado"}'),
                    const SizedBox(height: 8),
                    Text('Descripción: ${pedido.descripcion}'),
                    const SizedBox(height: 8),
                    Text('Entrega: ${DateFormat('dd/MM/yyyy HH:mm').format(fechaPedido(pedido))}'),
                    const SizedBox(height: 8),
                    Text('Estado: ${pedido.estadoTrabajo}'),
                    const SizedBox(height: 8),
                    Text('Precio: S/ ${(pedido.precioTotal / 100).toStringAsFixed(2)}'),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Cerrar'),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
