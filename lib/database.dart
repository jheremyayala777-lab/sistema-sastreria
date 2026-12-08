
import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';

class DatabaseHelper {
  DatabaseHelper._();

  static final DatabaseHelper instance = DatabaseHelper._();

  Database? _database;

  Future<Database> get database async {
    if (_database != null) return _database!;

    final dbPath = await getDatabasesPath();
    final path = join(dbPath, 'sistema_sastreria.db');

    _database = await openDatabase(
      path,
      version: 1,
      onConfigure: (db) async {
        await db.execute('PRAGMA foreign_keys = ON');
      },
      onCreate: _createDatabase,
    );

    return _database!;
  }

  Future<void> _createDatabase(Database db, int version) async {
    await db.execute('''
      CREATE TABLE clientes (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        nombre TEXT NOT NULL,
        telefono TEXT NOT NULL,
        dni TEXT,
        direccion TEXT,
        observaciones TEXT,
        fecha_registro TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE pedidos (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        cliente_id INTEGER NOT NULL,
        descripcion TEXT NOT NULL,
        fecha_creacion TEXT NOT NULL,
        fecha_entrega TEXT NOT NULL,
        estado_trabajo TEXT NOT NULL DEFAULT 'pendiente',
        precio_total INTEGER NOT NULL DEFAULT 0,
        observaciones TEXT,
        calendar_event_id TEXT,
        FOREIGN KEY (cliente_id) REFERENCES clientes(id)
      )
    ''');

    await db.execute('''
      CREATE TABLE prendas (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        pedido_id INTEGER NOT NULL,
        tipo TEXT NOT NULL,
        cantidad INTEGER NOT NULL DEFAULT 1,
        medidas TEXT,
        observaciones TEXT,
        FOREIGN KEY (pedido_id) REFERENCES pedidos(id)
      )
    ''');

    await db.execute('''
      CREATE TABLE pagos (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        pedido_id INTEGER NOT NULL,
        monto INTEGER NOT NULL,
        metodo TEXT NOT NULL,
        fecha_pago TEXT NOT NULL,
        observaciones TEXT,
        FOREIGN KEY (pedido_id) REFERENCES pedidos(id)
      )
    ''');

    await db.execute('''
      CREATE TABLE configuracion (
        clave TEXT PRIMARY KEY,
        valor TEXT
      )
    ''');

    await db.execute(
      'CREATE INDEX idx_pedidos_cliente ON pedidos(cliente_id)',
    );

    await db.execute(
      'CREATE INDEX idx_prendas_pedido ON prendas(pedido_id)',
    );

    await db.execute(
      'CREATE INDEX idx_pagos_pedido ON pagos(pedido_id)',
    );

  }
}
