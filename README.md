# Sistema de Sastrería

Aplicación Android desarrollada con Flutter para administrar clientes, pedidos, pagos, entregas, calendario e historial de una sastrería.

## Requisitos de desarrollo

- Flutter 3.41.5 (stable) o compatible con Dart 3.11.3.
- Android SDK instalado mediante Flutter/Android SDK.
- Java 17 para compilar Android.

## Ejecutar en desarrollo

Desde la carpeta raíz del proyecto:

```powershell
flutter pub get
flutter analyze
flutter test
flutter run
```

## Generar un APK local

```powershell
flutter build apk --release
```

El archivo se genera en:

```text
build/app/outputs/flutter-apk/app-release.apk
```

## Generar el APK desde GitHub

El repositorio incluye `.github/workflows/build-apk.yml`. Se ejecuta automáticamente al subir cambios a `main` o manualmente desde GitHub:

1. Abre el repositorio en GitHub.
2. Entra en **Actions**.
3. Selecciona **Compilar APK Android**.
4. Pulsa **Run workflow** si deseas iniciar la compilación manualmente.
5. Cuando termine correctamente, abre la ejecución y descarga el artefacto **sistema-sastreria-apk**.

El APK de este flujo está firmado con la clave de depuración para permitir su instalación privada. Para publicar en Play Store o instalar futuras actualizaciones sin desinstalar la versión anterior, se deberá configurar una clave de firma propia y persistente.

## Copias de seguridad

Desde Configuración se puede crear o restaurar un archivo `.scbak` cifrado. La contraseña es necesaria para restaurar los datos. La restauración reemplaza los datos locales actuales; crea una copia antes de restaurar otro respaldo.

## Almacenamiento

La base de datos SQLite se guarda localmente en el dispositivo Android. No se utiliza servidor ni almacenamiento en la nube.
