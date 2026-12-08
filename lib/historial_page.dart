
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import 'clientes.dart';
import 'models.dart';
import 'pedidos.dart';

class HistorialPage extends StatefulWidget {
  const HistorialPage({super.key});

  @override
  State<HistorialPage> createState() => _HistorialPageState();
}

class _HistorialPageState extends State<HistorialPage> {
  final PedidosService _pedidosService = PedidosService();
  final ClientesService _clientesService = ClientesService();
  final TextEditingController busquedaController = TextEditingController();

  List<Pedido> pedidos = [];
  List<Cliente> clientes = [];

  bool cargando = true;
  String? error;
  String filtro = 'todos';
  String busqueda = '';

  @override
  void initState() {
    super.initState();
    cargarDatos();
  }

  @override
  void dispose() {
    busquedaController.dispose();
    super.dispose();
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
        pedidos.sort(
          (a, b) => b.fechaCreacion.compareTo(a.fechaCreacion),
        );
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

  Cliente? buscarCliente(int clienteId) {
    for (final cliente in clientes) {
      if (cliente.id == clienteId) return cliente;
    }
    return null;
  }

  List<Pedido> get pedidosFiltrados {
    return pedidos.where((pedido) {
      final estado = pedido.estadoTrabajo.toLowerCase();

      bool coincideFiltro;

      switch (filtro) {
        case 'entregado':
          coincideFiltro = estado == 'entregado';
          break;
        case 'cancelado':
          coincideFiltro = estado == 'cancelado';
          break;
        default:
          coincideFiltro = true;
      }

      if (!coincideFiltro) return false;

      final cliente = buscarCliente(pedido.clienteId);
      final nombre = cliente?.nombre.toLowerCase() ?? '';
      final descripcion = pedido.descripcion.toLowerCase();
      final consulta = busqueda.toLowerCase();

      return nombre.contains(consulta) ||
          descripcion.contains(consulta);
    }).toList();
  }

  String nombreEstado(String estado) {
    switch (estado.toLowerCase()) {
      case 'entregado':
        return 'Entregado';
      case 'cancelado':
        return 'Cancelado';
      case 'listo':
        return 'Listo para entregar';
      case 'en_proceso':
        return 'En proceso';
      default:
        return 'Pendiente';
    }
  }

  Color colorEstado(String estado) {
    switch (estado.toLowerCase()) {
      case 'entregado':
        return Colors.green;
      case 'cancelado':
        return Colors.red;
      case 'listo':
        return Colors.blue;
      case 'en_proceso':
        return Colors.orange;
      default:
        return Colors.grey;
    }
  }

  String formatoFecha(String fecha) {
    final resultado = DateTime.tryParse(fecha);
    if (resultado == null) return 'Fecha no disponible';
    return DateFormat('dd/MM/yyyy').format(resultado);
  }

  void mostrarDetalle(Pedido pedido) {
    final cliente = buscarCliente(pedido.clienteId);
    final fechaEntrega = DateTime.tryParse(pedido.fechaEntrega);

    showDialog(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Detalle del pedido'),
          content: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                _detalle('Cliente', cliente?.nombre ?? 'No encontrado'),
                _detalle('Teléfono', cliente?.telefono ?? 'No disponible'),
                _detalle('Descripción', pedido.descripcion),
                _detalle(
                  'Fecha de registro',
                  formatoFecha(pedido.fechaCreacion),
                ),
                _detalle(
                  'Fecha de entrega',
                  fechaEntrega == null
                      ? 'No disponible'
                      : DateFormat('dd/MM/yyyy HH:mm').format(fechaEntrega),
                ),
                _detalle('Estado', nombreEstado(pedido.estadoTrabajo)),
                _detalle(
                  'Precio total',
                  'S/ ${(pedido.precioTotal / 100).toStringAsFixed(2)}',
                ),
                if (pedido.observaciones != null &&
                    pedido.observaciones!.trim().isNotEmpty)
                  _detalle('Observaciones', pedido.observaciones!),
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

  Widget _detalle(String titulo, String valor) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            titulo,
            style: const TextStyle(
              fontWeight: FontWeight.bold,
              color: Color(0xFF172B4D),
            ),
          ),
          const SizedBox(height: 3),
          Text(valor),
        ],
      ),
    );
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

    final lista = pedidosFiltrados;

    return RefreshIndicator(
      onRefresh: cargarDatos,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            'Historial de trabajos',
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.bold,
              color: Color(0xFF172B4D),
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'Consulta los pedidos registrados y sus estados.',
            style: TextStyle(color: Colors.grey),
          ),
          const SizedBox(height: 18),

          Row(
            children: [
              Expanded(
                child: _resumen(
                  'Total',
                  pedidos.length.toString(),
                  Icons.receipt_long,
                  const Color(0xFF2563EB),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _resumen(
                  'Entregados',
                  pedidos.where(
                    (p) => p.estadoTrabajo.toLowerCase() == 'entregado',
                  ).length.toString(),
                  Icons.check_circle_outline,
                  Colors.green,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _resumen(
                  'Cancelados',
                  pedidos.where(
                    (p) => p.estadoTrabajo.toLowerCase() == 'cancelado',
                  ).length.toString(),
                  Icons.cancel_outlined,
                  Colors.red,
                ),
              ),
            ],
          ),

          const SizedBox(height: 20),

          TextField(
            controller: busquedaController,
            decoration: InputDecoration(
              hintText: 'Buscar cliente o trabajo...',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: busqueda.isNotEmpty
                  ? IconButton(
                      onPressed: () {
                        busquedaController.clear();
                        setState(() => busqueda = '');
                      },
                      icon: const Icon(Icons.close),
                    )
                  : null,
              filled: true,
              fillColor: Colors.white,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide.none,
              ),
            ),
            onChanged: (valor) {
              setState(() => busqueda = valor.trim());
            },
          ),

          const SizedBox(height: 14),

          Wrap(
            spacing: 8,
            children: [
              _filtroBoton('Todos', 'todos'),
              _filtroBoton('Entregados', 'entregado'),
              _filtroBoton('Cancelados', 'cancelado'),
            ],
          ),

          const SizedBox(height: 18),

          Text(
            '${lista.length} resultados',
            style: const TextStyle(
              fontWeight: FontWeight.bold,
              color: Color(0xFF172B4D),
            ),
          ),

          const SizedBox(height: 10),

          if (lista.isEmpty)
            const Padding(
              padding: EdgeInsets.all(30),
              child: Column(
                children: [
                  Icon(Icons.history, size: 50, color: Colors.grey),
                  SizedBox(height: 12),
                  Text(
                    'No se encontraron pedidos.',
                    style: TextStyle(color: Colors.grey),
                  ),
                ],
              ),
            )
          else
            ...lista.map(_tarjetaPedido),
        ],
      ),
    );
  }

  Widget _resumen(
    String titulo,
    String valor,
    IconData icono,
    Color color,
  ) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          Icon(icono, color: color, size: 24),
          const SizedBox(height: 8),
          Text(
            valor,
            style: const TextStyle(
              fontSize: 21,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            titulo,
            style: const TextStyle(fontSize: 11, color: Colors.grey),
          ),
        ],
      ),
    );
  }

  Widget _filtroBoton(String titulo, String valor) {
    final seleccionado = filtro == valor;

    return ChoiceChip(
      label: Text(titulo),
      selected: seleccionado,
      onSelected: (_) {
        setState(() => filtro = valor);
      },
    );
  }

  Widget _tarjetaPedido(Pedido pedido) {
    final cliente = buscarCliente(pedido.clienteId);
    final color = colorEstado(pedido.estadoTrabajo);

    return Card(
      color: Colors.white,
      margin: const EdgeInsets.only(bottom: 10),
      child: ListTile(
        contentPadding: const EdgeInsets.all(14),
        leading: CircleAvatar(
          backgroundColor: color.withValues(alpha: 0.12),
          child: Icon(Icons.content_cut, color: color),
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
              Text('Registro: ${formatoFecha(pedido.fechaCreacion)}'),
              const SizedBox(height: 5),
              Text(
                'S/ ${(pedido.precioTotal / 100).toStringAsFixed(2)}',
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 7),
              Text(
                nombreEstado(pedido.estadoTrabajo),
                style: TextStyle(
                  color: color,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
        ),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => mostrarDetalle(pedido),
      ),
    );
  }
}
