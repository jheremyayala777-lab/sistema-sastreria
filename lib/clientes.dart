import 'package:flutter/material.dart';
import 'models.dart';
import 'package:sistema_sastreria/database.dart';

class ClientesService {
  Future<int> registrarCliente(Cliente cliente) async {
    final db = await DatabaseHelper.instance.database;

    if (cliente.nombre.trim().isEmpty) {
      throw ArgumentError('El nombre es obligatorio');
    }

    if (cliente.telefono.trim().isEmpty) {
      throw ArgumentError('El teléfono es obligatorio');
    }

    return db.insert('clientes', {
      'nombre': cliente.nombre.trim(),
      'telefono': cliente.telefono.trim(),
      'dni': cliente.dni,
      'direccion': cliente.direccion,
      'observaciones': cliente.observaciones,
      'fecha_registro': cliente.fechaRegistro,
    });
  }

  Future<List<Cliente>> obtenerClientes() async {
    final db = await DatabaseHelper.instance.database;

    final resultados = await db.query(
      'clientes',
      orderBy: 'nombre COLLATE NOCASE ASC',
    );

    return resultados.map((fila) => Cliente.fromMap(fila)).toList();
  }

  Future<Cliente?> obtenerClientePorId(int id) async {
    final db = await DatabaseHelper.instance.database;

    final resultados = await db.query(
      'clientes',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );

    if (resultados.isEmpty) return null;

    return Cliente.fromMap(resultados.first);
  }

  Future<List<Cliente>> buscarClientes(String texto) async {
    final db = await DatabaseHelper.instance.database;
    final busqueda = '%${texto.trim()}%';

    final resultados = await db.query(
      'clientes',
      where: 'nombre LIKE ? OR telefono LIKE ? OR dni LIKE ?',
      whereArgs: [busqueda, busqueda, busqueda],
      orderBy: 'nombre COLLATE NOCASE ASC',
    );

    return resultados.map((fila) => Cliente.fromMap(fila)).toList();
  }

  Future<int> actualizarCliente(Cliente cliente) async {
    if (cliente.id == null) {
      throw ArgumentError('El cliente no tiene un ID válido');
    }

    if (cliente.nombre.trim().isEmpty ||
        cliente.telefono.trim().isEmpty) {
      throw ArgumentError('Nombre y teléfono son obligatorios');
    }

    final db = await DatabaseHelper.instance.database;

    return db.update(
      'clientes',
      {
        'nombre': cliente.nombre.trim(),
        'telefono': cliente.telefono.trim(),
        'dni': cliente.dni,
        'direccion': cliente.direccion,
        'observaciones': cliente.observaciones,
      },
      where: 'id = ?',
      whereArgs: [cliente.id],
    );
  }

  Future<bool> eliminarCliente(int id) async {
    final db = await DatabaseHelper.instance.database;

    final pedidos = await db.query(
      'pedidos',
      columns: ['id'],
      where: 'cliente_id = ?',
      whereArgs: [id],
      limit: 1,
    );

    if (pedidos.isNotEmpty) {
      throw StateError(
        'No se puede eliminar un cliente que tiene pedidos registrados.',
      );
    }

    final eliminados = await db.delete(
      'clientes',
      where: 'id = ?',
      whereArgs: [id],
    );

    return eliminados > 0;
  }
}



class ClientesPage extends StatefulWidget {
  const ClientesPage({super.key});

  @override
  State<ClientesPage> createState() => _ClientesPageState();
}

class _ClientesPageState extends State<ClientesPage> {
  final ClientesService servicio = ClientesService();
  final TextEditingController buscador = TextEditingController();

  List<Cliente> clientes = [];
  bool cargando = true;

  @override
  void initState() {
    super.initState();
    cargarClientes();
  }

  @override
  void dispose() {
    buscador.dispose();
    super.dispose();
  }

  Future<void> cargarClientes([String texto = '']) async {
    setState(() => cargando = true);

    try {
      final resultado = texto.trim().isEmpty
          ? await servicio.obtenerClientes()
          : await servicio.buscarClientes(texto.trim());

      if (!mounted) return;

      setState(() {
        clientes = resultado;
        cargando = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => cargando = false);
      mostrarMensaje('Error al cargar clientes: $e');
    }
  }

  void mostrarMensaje(String mensaje) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(mensaje)),
    );
  }

  Future<void> mostrarFormulario({Cliente? cliente}) async {
    final nombre = TextEditingController(text: cliente?.nombre ?? '');
    final telefono = TextEditingController(text: cliente?.telefono ?? '');
    final dni = TextEditingController(text: cliente?.dni ?? '');
    final direccion = TextEditingController(text: cliente?.direccion ?? '');
    final observaciones =
        TextEditingController(text: cliente?.observaciones ?? '');

    final formularioKey = GlobalKey<FormState>();

    final confirmado = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: Text(
            cliente == null ? 'Nuevo cliente' : 'Editar cliente',
          ),
          content: SizedBox(
            width: 450,
            child: SingleChildScrollView(
              child: Form(
                key: formularioKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextFormField(
                      controller: nombre,
                      decoration: const InputDecoration(
                        labelText: 'Nombre completo *',
                        prefixIcon: Icon(Icons.person_outline),
                      ),
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'Ingresa el nombre';
                        }
                        return null;
                      },
                    ),
                    TextFormField(
                      controller: telefono,
                      keyboardType: TextInputType.phone,
                      decoration: const InputDecoration(
                        labelText: 'Teléfono *',
                        prefixIcon: Icon(Icons.phone_outlined),
                      ),
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'Ingresa el teléfono';
                        }
                        return null;
                      },
                    ),
                    TextFormField(
                      controller: dni,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'DNI (opcional)',
                        prefixIcon: Icon(Icons.badge_outlined),
                      ),
                    ),
                    TextFormField(
                      controller: direccion,
                      decoration: const InputDecoration(
                        labelText: 'Dirección (opcional)',
                        prefixIcon: Icon(Icons.location_on_outlined),
                      ),
                    ),
                    TextFormField(
                      controller: observaciones,
                      maxLines: 2,
                      decoration: const InputDecoration(
                        labelText: 'Observaciones',
                        prefixIcon: Icon(Icons.notes),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () {
                if (formularioKey.currentState!.validate()) {
                  Navigator.pop(dialogContext, true);
                }
              },
              child: const Text('Guardar'),
            ),
          ],
        );
      },
    );

    if (confirmado == true) {
      try {
        final nuevoCliente = Cliente(
          id: cliente?.id,
          nombre: nombre.text.trim(),
          telefono: telefono.text.trim(),
          dni: dni.text.trim().isEmpty ? null : dni.text.trim(),
          direccion:
              direccion.text.trim().isEmpty ? null : direccion.text.trim(),
          observaciones: observaciones.text.trim().isEmpty
              ? null
              : observaciones.text.trim(),
          fechaRegistro: cliente?.fechaRegistro ??
              DateTime.now().toIso8601String(),
        );

        if (cliente == null) {
          await servicio.registrarCliente(nuevoCliente);
          mostrarMensaje('Cliente registrado correctamente');
        } else {
          await servicio.actualizarCliente(nuevoCliente);
          mostrarMensaje('Cliente actualizado correctamente');
        }

        await cargarClientes(buscador.text);
      } catch (e) {
        mostrarMensaje('No se pudo guardar el cliente: $e');
      }
    }

    nombre.dispose();
    telefono.dispose();
    dni.dispose();
    direccion.dispose();
    observaciones.dispose();
  }

  Future<void> eliminarCliente(Cliente cliente) async {
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Eliminar cliente'),
        content: Text('¿Deseas eliminar a ${cliente.nombre}?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );

    if (confirmar != true || cliente.id == null) return;

    try {
      final eliminado = await servicio.eliminarCliente(cliente.id!);

      if (eliminado) {
        mostrarMensaje('Cliente eliminado');
      } else {
        mostrarMensaje(
          'No se pudo eliminar. Comprueba si tiene pedidos asociados.',
        );
      }

      await cargarClientes(buscador.text);
    } catch (e) {
      mostrarMensaje('Error al eliminar: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => mostrarFormulario(),
        icon: const Icon(Icons.person_add),
        label: const Text('Nuevo cliente'),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            TextField(
              controller: buscador,
              onChanged: (texto) => cargarClientes(texto),
              decoration: InputDecoration(
                hintText: 'Buscar por nombre o teléfono...',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: IconButton(
                  onPressed: () {
                    buscador.clear();
                    cargarClientes();
                  },
                  icon: const Icon(Icons.close),
                ),
                filled: true,
                fillColor: Colors.white,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
            const SizedBox(height: 16),
            Expanded(
              child: cargando
                  ? const Center(child: CircularProgressIndicator())
                  : clientes.isEmpty
                      ? const Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.people_outline,
                                size: 60,
                                color: Colors.grey,
                              ),
                              SizedBox(height: 12),
                              Text('No hay clientes registrados'),
                            ],
                          ),
                        )
                      : ListView.separated(
                          itemCount: clientes.length,
                          separatorBuilder: (context, index) =>
                              const SizedBox(height: 8),
                          itemBuilder: (context, index) {
                            final cliente = clientes[index];

                            return Card(
                              color: Colors.white,
                              child: ListTile(
                                leading: CircleAvatar(
                                  child: Text(
                                    cliente.nombre.isNotEmpty
                                        ? cliente.nombre[0].toUpperCase()
                                        : '?',
                                  ),
                                ),
                                title: Text(
                                  cliente.nombre,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                subtitle: Text(
                                  'Teléfono: ${cliente.telefono}'
                                  '${cliente.dni == null ? '' : '\nDNI: ${cliente.dni}'}',
                                ),
                                isThreeLine: cliente.dni != null,
                                trailing: PopupMenuButton<String>(
                                  onSelected: (opcion) {
                                    if (opcion == 'editar') {
                                      mostrarFormulario(cliente: cliente);
                                    } else if (opcion == 'eliminar') {
                                      eliminarCliente(cliente);
                                    }
                                  },
                                  itemBuilder: (context) => const [
                                    PopupMenuItem(
                                      value: 'editar',
                                      child: Text('Editar'),
                                    ),
                                    PopupMenuItem(
                                      value: 'eliminar',
                                      child: Text('Eliminar'),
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
    );
  }
}
