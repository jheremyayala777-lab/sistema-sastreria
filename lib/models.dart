
class Cliente {
  final int? id;
  final String nombre;
  final String telefono;
  final String? dni;
  final String? direccion;
  final String? observaciones;
  final String fechaRegistro;

  const Cliente({
    this.id,
    required this.nombre,
    required this.telefono,
    this.dni,
    this.direccion,
    this.observaciones,
    required this.fechaRegistro,
  });

  Map<String, dynamic> toMap() => {
        'id': id,
        'nombre': nombre,
        'telefono': telefono,
        'dni': dni,
        'direccion': direccion,
        'observaciones': observaciones,
        'fecha_registro': fechaRegistro,
      };

  factory Cliente.fromMap(Map<String, dynamic> map) => Cliente(
        id: map['id'] as int?,
        nombre: map['nombre'] as String,
        telefono: map['telefono'] as String,
        dni: map['dni'] as String?,
        direccion: map['direccion'] as String?,
        observaciones: map['observaciones'] as String?,
        fechaRegistro: map['fecha_registro'] as String,
      );
}

class Pedido {
  final int? id;
  final int clienteId;
  final String descripcion;
  final String fechaCreacion;
  final String fechaEntrega;
  final String estadoTrabajo;
  final int precioTotal;
  final String? observaciones;
  final String? calendarEventId;

  const Pedido({
    this.id,
    required this.clienteId,
    required this.descripcion,
    required this.fechaCreacion,
    required this.fechaEntrega,
    this.estadoTrabajo = 'pendiente',
    this.precioTotal = 0,
    this.observaciones,
    this.calendarEventId,
  });

  Map<String, dynamic> toMap() => {
        'id': id,
        'cliente_id': clienteId,
        'descripcion': descripcion,
        'fecha_creacion': fechaCreacion,
        'fecha_entrega': fechaEntrega,
        'estado_trabajo': estadoTrabajo,
        'precio_total': precioTotal,
        'observaciones': observaciones,
        'calendar_event_id': calendarEventId,
      };

  factory Pedido.fromMap(Map<String, dynamic> map) => Pedido(
        id: map['id'] as int?,
        clienteId: map['cliente_id'] as int,
        descripcion: map['descripcion'] as String,
        fechaCreacion: map['fecha_creacion'] as String,
        fechaEntrega: map['fecha_entrega'] as String,
        estadoTrabajo: map['estado_trabajo'] as String,
        precioTotal: map['precio_total'] as int,
        observaciones: map['observaciones'] as String?,
        calendarEventId: map['calendar_event_id'] as String?,
      );
}

class Prenda {
  final int? id;
  final int pedidoId;
  final String tipo;
  final int cantidad;
  final String? medidas;
  final String? observaciones;

  const Prenda({
    this.id,
    required this.pedidoId,
    required this.tipo,
    this.cantidad = 1,
    this.medidas,
    this.observaciones,
  });

  Map<String, dynamic> toMap() => {
        'id': id,
        'pedido_id': pedidoId,
        'tipo': tipo,
        'cantidad': cantidad,
        'medidas': medidas,
        'observaciones': observaciones,
      };

  factory Prenda.fromMap(Map<String, dynamic> map) => Prenda(
        id: map['id'] as int?,
        pedidoId: map['pedido_id'] as int,
        tipo: map['tipo'] as String,
        cantidad: map['cantidad'] as int,
        medidas: map['medidas'] as String?,
        observaciones: map['observaciones'] as String?,
      );
}

class Pago {
  final int? id;
  final int pedidoId;
  final int monto;
  final String metodo;
  final String fechaPago;
  final String? observaciones;

  const Pago({
    this.id,
    required this.pedidoId,
    required this.monto,
    required this.metodo,
    required this.fechaPago,
    this.observaciones,
  });

  Map<String, dynamic> toMap() => {
        'id': id,
        'pedido_id': pedidoId,
        'monto': monto,
        'metodo': metodo,
        'fecha_pago': fechaPago,
        'observaciones': observaciones,
      };

  factory Pago.fromMap(Map<String, dynamic> map) => Pago(
        id: map['id'] as int?,
        pedidoId: map['pedido_id'] as int,
        monto: map['monto'] as int,
        metodo: map['metodo'] as String,
        fechaPago: map['fecha_pago'] as String,
        observaciones: map['observaciones'] as String?,
      );
}
