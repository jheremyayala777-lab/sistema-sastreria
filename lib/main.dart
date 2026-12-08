import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import 'calendario_page.dart';
import 'clientes.dart';
import 'configuracion.dart';
import 'database.dart';
import 'historial_page.dart';
import 'notificaciones.dart';
import 'pedidos.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  try {
    await NotificacionesService.inicializar();
    await NotificacionesService.programarResumenDiario();
  } catch (e) {
    // Un fallo de notificaciones no debe impedir que abra la aplicación.
    debugPrint('No se pudieron inicializar las notificaciones: $e');
  }

  runApp(const SastreriaApp());
}

class SastreriaApp extends StatelessWidget {
  const SastreriaApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Sistema de Sastrería',
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF172B4D),
          brightness: Brightness.light,
        ),
        scaffoldBackgroundColor: const Color(0xFFF5F6FA),
        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xFF172B4D),
          foregroundColor: Colors.white,
          centerTitle: false,
        ),
      ),
      home: const PrincipalPage(),
    );
  }
}

class PrincipalPage extends StatefulWidget {
  const PrincipalPage({super.key});

  @override
  State<PrincipalPage> createState() => _PrincipalPageState();
}

class _PrincipalPageState extends State<PrincipalPage> {
  int paginaSeleccionada = 0;

  final List<Widget> paginas = const [
    InicioPage(),
    ClientesPage(),
    PedidosPage(),
    CalendarioPage(),
    HistorialPage(),
    ConfiguracionPage(),
  ];

  final List<String> titulos = [
    'Inicio',
    'Clientes',
    'Pedidos',
    'Calendario',
    'Historial',
    'Configuración',
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(titulos[paginaSeleccionada]),
        actions: [
          IconButton(
            onPressed: () => setState(() => paginaSeleccionada = 5),
            icon: const Icon(Icons.settings_outlined),
            tooltip: 'Configuración',
          ),
        ],
      ),
      body: paginas[paginaSeleccionada],
      bottomNavigationBar: NavigationBar(
        selectedIndex: paginaSeleccionada,
        onDestinationSelected: (index) {
          setState(() => paginaSeleccionada = index);
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home),
            label: 'Inicio',
          ),
          NavigationDestination(
            icon: Icon(Icons.people_outline),
            selectedIcon: Icon(Icons.people),
            label: 'Clientes',
          ),
          NavigationDestination(
            icon: Icon(Icons.receipt_long_outlined),
            selectedIcon: Icon(Icons.receipt_long),
            label: 'Pedidos',
          ),
          NavigationDestination(
            icon: Icon(Icons.calendar_month_outlined),
            selectedIcon: Icon(Icons.calendar_month),
            label: 'Calendario',
          ),
          NavigationDestination(
            icon: Icon(Icons.history),
            label: 'Historial',
          ),
          NavigationDestination(
            icon: Icon(Icons.settings_outlined),
            selectedIcon: Icon(Icons.settings),
            label: 'Ajustes',
          ),
        ],
      ),
    );
  }
}

class InicioPage extends StatefulWidget {
  const InicioPage({super.key});

  @override
  State<InicioPage> createState() => _InicioPageState();
}

class _InicioPageState extends State<InicioPage> {
  bool cargando = true;
  String? error;
  int totalClientes = 0;
  int totalPedidos = 0;
  int pedidosPendientes = 0;
  int pedidosEntregados = 0;
  int totalRecaudado = 0;
  int saldoPendiente = 0;
  List<Map<String, dynamic>> proximasEntregas = [];

  final NumberFormat formatoMoneda = NumberFormat.currency(
    locale: 'es_PE',
    symbol: 'S/ ',
    decimalDigits: 2,
  );

  @override
  void initState() {
    super.initState();
    cargarResumen();
  }

  Future<void> cargarResumen() async {
    if (mounted) {
      setState(() {
        cargando = true;
        error = null;
      });
    }

    try {
      final db = await DatabaseHelper.instance.database;

      final resultadoClientes = await db.rawQuery(
        'SELECT COUNT(*) AS total FROM clientes',
      );
      final resultadoPedidos = await db.rawQuery('''
        SELECT
          COUNT(*) AS total,
          COALESCE(SUM(CASE
            WHEN estado_trabajo IN ('pendiente', 'en_proceso', 'listo')
            THEN 1 ELSE 0 END), 0) AS pendientes,
          COALESCE(SUM(CASE
            WHEN estado_trabajo = 'entregado'
            THEN 1 ELSE 0 END), 0) AS entregados
        FROM pedidos
      ''');
      final resultadoPagos = await db.rawQuery('''
        SELECT COALESCE(SUM(monto), 0) AS total
        FROM pagos
      ''');
      final resultadoSaldo = await db.rawQuery('''
        SELECT COALESCE(SUM(
          CASE
            WHEN pedidos.estado_trabajo = 'cancelado' THEN 0
            ELSE MAX(
              pedidos.precio_total - COALESCE((
                SELECT SUM(pagos.monto)
                FROM pagos
                WHERE pagos.pedido_id = pedidos.id
              ), 0),
              0
            )
          END
        ), 0) AS total
        FROM pedidos
      ''');
      final entregas = await db.rawQuery('''
        SELECT
          pedidos.id,
          pedidos.descripcion,
          pedidos.fecha_entrega,
          pedidos.estado_trabajo,
          clientes.nombre AS cliente_nombre
        FROM pedidos
        INNER JOIN clientes ON clientes.id = pedidos.cliente_id
        WHERE pedidos.estado_trabajo IN ('pendiente', 'en_proceso', 'listo')
        ORDER BY pedidos.fecha_entrega ASC
        LIMIT 5
      ''');

      final datosPedidos = resultadoPedidos.first;
      final nuevosClientes = (resultadoClientes.first['total'] as num).toInt();
      final nuevosPedidos = (datosPedidos['total'] as num).toInt();
      final nuevosPendientes = (datosPedidos['pendientes'] as num).toInt();
      final nuevosEntregados = (datosPedidos['entregados'] as num).toInt();
      final nuevaRecaudacion =
          (resultadoPagos.first['total'] as num).toInt();
      final nuevoSaldo = (resultadoSaldo.first['total'] as num).toInt();

      if (!mounted) return;
      setState(() {
        totalClientes = nuevosClientes;
        totalPedidos = nuevosPedidos;
        pedidosPendientes = nuevosPendientes;
        pedidosEntregados = nuevosEntregados;
        totalRecaudado = nuevaRecaudacion;
        saldoPendiente = nuevoSaldo;
        proximasEntregas = entregas;
        cargando = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        cargando = false;
        error = 'No se pudo cargar el resumen: $e';
      });
    }
  }

  String _dinero(int centimos) => formatoMoneda.format(centimos / 100);

  String _nombreEstado(String estado) {
    switch (estado) {
      case 'pendiente':
        return 'Pendiente';
      case 'en_proceso':
        return 'En proceso';
      case 'listo':
        return 'Listo para entregar';
      default:
        return estado;
    }
  }

  Color _colorEstado(String estado) {
    switch (estado) {
      case 'pendiente':
        return Colors.orange.shade800;
      case 'en_proceso':
        return Colors.blue.shade700;
      case 'listo':
        return Colors.green.shade700;
      default:
        return Colors.grey;
    }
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
              const Icon(Icons.error_outline, color: Colors.red, size: 42),
              const SizedBox(height: 12),
              Text(error!, textAlign: TextAlign.center),
              const SizedBox(height: 12),
              ElevatedButton.icon(
                onPressed: cargarResumen,
                icon: const Icon(Icons.refresh),
                label: const Text('Reintentar'),
              ),
            ],
          ),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: cargarResumen,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(20),
        children: [
          const Text(
            'Sistema de Sastrería',
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.bold,
              color: Color(0xFF172B4D),
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'Controla tus clientes, pedidos y entregas.',
            style: TextStyle(color: Colors.grey),
          ),
          const SizedBox(height: 24),
          const Text(
            'Resumen general',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: ResumenCard(
                  titulo: 'Clientes',
                  valor: totalClientes.toString(),
                  icono: Icons.people_outline,
                  color: const Color(0xFF2563EB),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: ResumenCard(
                  titulo: 'Pedidos',
                  valor: totalPedidos.toString(),
                  icono: Icons.receipt_long_outlined,
                  color: const Color(0xFF0F766E),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: ResumenCard(
                  titulo: 'Pendientes',
                  valor: pedidosPendientes.toString(),
                  icono: Icons.pending_actions,
                  color: const Color(0xFFD97706),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: ResumenCard(
                  titulo: 'Entregados',
                  valor: pedidosEntregados.toString(),
                  icono: Icons.check_circle_outline,
                  color: const Color(0xFF16A34A),
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          const Text(
            'Resumen económico',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _TarjetaEconomica(
                  titulo: 'Total cobrado',
                  valor: _dinero(totalRecaudado),
                  icono: Icons.payments_outlined,
                  color: Colors.green.shade700,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _TarjetaEconomica(
                  titulo: 'Por cobrar',
                  valor: _dinero(saldoPendiente),
                  icono: Icons.account_balance_wallet_outlined,
                  color: Colors.deepOrange.shade700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          const Text(
            'Entregas pendientes',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 10),
          if (proximasEntregas.isEmpty)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Row(
                  children: [
                    Icon(Icons.event_available, color: Colors.grey.shade600),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Text('No tienes entregas pendientes.'),
                    ),
                  ],
                ),
              ),
            )
          else
            ...proximasEntregas.map((pedido) {
              final fecha = DateTime.tryParse(
                pedido['fecha_entrega']?.toString() ?? '',
              );
              final fechaTexto = fecha == null
                  ? 'Fecha no disponible'
                  : DateFormat('dd/MM/yyyy - HH:mm').format(fecha);
              final estado = pedido['estado_trabajo']?.toString() ?? '';
              final nombre =
                  pedido['cliente_nombre']?.toString() ?? 'Cliente';
              final descripcion =
                  pedido['descripcion']?.toString() ?? 'Pedido';

              return Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  leading: const CircleAvatar(
                    child: Icon(Icons.content_cut),
                  ),
                  title: Text(
                    nombre,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  subtitle: Text('$descripcion\n$fechaTexto'),
                  isThreeLine: true,
                  trailing: Text(
                    _nombreEstado(estado),
                    textAlign: TextAlign.end,
                    style: TextStyle(
                      color: _colorEstado(estado),
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              );
            }),
          const SizedBox(height: 16),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: const Color(0xFF172B4D),
              borderRadius: BorderRadius.circular(16),
            ),
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.content_cut, color: Colors.white, size: 32),
                SizedBox(height: 12),
                Text(
                  'Bienvenido',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                SizedBox(height: 6),
                Text(
                  'Tu negocio organizado en un solo lugar.',
                  style: TextStyle(color: Colors.white70),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class ResumenCard extends StatelessWidget {
  final String titulo;
  final String valor;
  final IconData icono;
  final Color color;

  const ResumenCard({
    super.key,
    required this.titulo,
    required this.valor,
    required this.icono,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icono, color: color, size: 28),
          const SizedBox(height: 14),
          Text(
            valor,
            style: const TextStyle(
              fontSize: 25,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            titulo,
            style: const TextStyle(color: Colors.grey, fontSize: 13),
          ),
        ],
      ),
    );
  }
}

class _TarjetaEconomica extends StatelessWidget {
  final String titulo;
  final String valor;
  final IconData icono;
  final Color color;

  const _TarjetaEconomica({
    required this.titulo,
    required this.valor,
    required this.icono,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icono, color: color, size: 26),
          const SizedBox(height: 12),
          Text(
            valor,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            titulo,
            style: const TextStyle(color: Colors.grey, fontSize: 12),
          ),
        ],
      ),
    );
  }
}

class ModuloPage extends StatelessWidget {
  final String titulo;
  final String descripcion;
  final IconData icono;

  const ModuloPage({
    super.key,
    required this.titulo,
    required this.descripcion,
    required this.icono,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icono, size: 65, color: const Color(0xFF172B4D)),
            const SizedBox(height: 16),
            Text(
              titulo,
              style: const TextStyle(
                fontSize: 23,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              descripcion,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.grey),
            ),
            const SizedBox(height: 18),
            const Text(
              'Módulo en desarrollo',
              style: TextStyle(
                color: Color(0xFF2563EB),
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
