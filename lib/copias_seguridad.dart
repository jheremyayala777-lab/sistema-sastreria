
import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:file_picker/file_picker.dart';

import 'database.dart';

class CopiasSeguridadService {
  static final AesGcm _cifrado = AesGcm.with256bits();

  static final Pbkdf2 _derivador = Pbkdf2(
    macAlgorithm: Hmac.sha256(),
    iterations: 100000,
    bits: 256,
  );

  static Future<void> crearCopia({
    required String contrasena,
  }) async {
    if (contrasena.length < 8) {
      throw Exception(
        'La contraseña debe tener al menos 8 caracteres.',
      );
    }

    final db = await DatabaseHelper.instance.database;

    final datos = <String, dynamic>{
      'version': 1,
      'fecha': DateTime.now().toIso8601String(),
      'clientes': await db.query('clientes'),
      'pedidos': await db.query('pedidos'),
      'prendas': await db.query('prendas'),
      'pagos': await db.query('pagos'),
      'configuracion': await db.query('configuracion'),
    };

    final contenido = utf8.encode(jsonEncode(datos));
    final aleatorio = Random.secure();

    final salt = List<int>.generate(
      16,
      (_) => aleatorio.nextInt(256),
    );

    final clave = await _derivador.deriveKey(
      secretKey: SecretKey(utf8.encode(contrasena)),
      nonce: salt,
    );

    final resultado = await _cifrado.encrypt(
      contenido,
      secretKey: clave,
    );

    final archivo = <String, dynamic>{
      'formato': 'SASTRERIA_BACKUP',
      'version': 1,
      'salt': base64Encode(salt),
      'nonce': base64Encode(resultado.nonce),
      'mac': base64Encode(resultado.mac.bytes),
      'datos': base64Encode(resultado.cipherText),
    };

    final bytes = Uint8List.fromList(
      utf8.encode(jsonEncode(archivo)),
    );

    final ruta = await FilePicker.saveFile(
      dialogTitle: 'Guardar copia de seguridad',
      fileName: 'respaldo_sastreria.scbak',
      bytes: bytes,
    );

    if (ruta == null) {
      throw Exception(
        'No se guardó la copia de seguridad.',
      );
    }
  }

  static Future<void> restaurarCopia({
    required String contrasena,
  }) async {
    if (contrasena.isEmpty) {
      throw Exception(
        'Introduce la contraseña de la copia.',
      );
    }

    final seleccion = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: const ['scbak'],
    );

    if (seleccion == null) {
      throw Exception(
        'No se seleccionó ningún archivo.',
      );
    }

    final bytes = await seleccion.readAsBytes();

    late final Map<String, dynamic> archivo;

    try {
      archivo = jsonDecode(utf8.decode(bytes))
          as Map<String, dynamic>;
    } catch (_) {
      throw Exception(
        'El archivo de respaldo está dañado.',
      );
    }

    if (archivo['formato'] != 'SASTRERIA_BACKUP' ||
        archivo['version'] != 1) {
      throw Exception(
        'El archivo no es una copia compatible.',
      );
    }

    final salt = base64Decode(archivo['salt'] as String);
    final nonce = base64Decode(archivo['nonce'] as String);
    final mac = base64Decode(archivo['mac'] as String);
    final contenido = base64Decode(archivo['datos'] as String);

    final clave = await _derivador.deriveKey(
      secretKey: SecretKey(utf8.encode(contrasena)),
      nonce: salt,
    );

    late final List<int> textoDescifrado;

    try {
      textoDescifrado = await _cifrado.decrypt(
        SecretBox(
          contenido,
          nonce: nonce,
          mac: Mac(mac),
        ),
        secretKey: clave,
      );
    } catch (_) {
      throw Exception(
        'Contraseña incorrecta o copia dañada.',
      );
    }

    late final Map<String, dynamic> datos;

    try {
      datos = jsonDecode(utf8.decode(textoDescifrado))
          as Map<String, dynamic>;
    } catch (_) {
      throw Exception(
        'Los datos de la copia no son válidos.',
      );
    }

    if (datos['version'] != 1) {
      throw Exception(
        'Versión de respaldo no compatible.',
      );
    }

    final tablas = [
      'clientes',
      'pedidos',
      'prendas',
      'pagos',
      'configuracion',
    ];

    for (final tabla in tablas) {
      if (datos[tabla] is! List) {
        throw Exception(
          'La copia está incompleta: $tabla.',
        );
      }
    }

    final db = await DatabaseHelper.instance.database;

    await db.transaction((txn) async {
      await txn.delete('pagos');
      await txn.delete('prendas');
      await txn.delete('pedidos');
      await txn.delete('clientes');
      await txn.delete('configuracion');

      for (final fila in datos['clientes'] as List) {
        await txn.insert(
          'clientes',
          Map<String, dynamic>.from(fila),
        );
      }

      for (final fila in datos['pedidos'] as List) {
        await txn.insert(
          'pedidos',
          Map<String, dynamic>.from(fila),
        );
      }

      for (final fila in datos['prendas'] as List) {
        await txn.insert(
          'prendas',
          Map<String, dynamic>.from(fila),
        );
      }

      for (final fila in datos['pagos'] as List) {
        await txn.insert(
          'pagos',
          Map<String, dynamic>.from(fila),
        );
      }

      for (final fila in datos['configuracion'] as List) {
        await txn.insert(
          'configuracion',
          Map<String, dynamic>.from(fila),
        );
      }
    });
  }
}
