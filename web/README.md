# Sistema de Sastrería — versión web

Versión web sencilla para registrar clientes y pedidos. Esta carpeta no modifica ni reemplaza la aplicación Flutter existente.

## Requisitos
- Python 3.10 o superior

## Ejecutar en Windows

```powershell
cd web
py -m venv .venv
.venv\Scripts\activate
pip install -r requirements.txt
uvicorn app.main:app --reload
```

Abrir http://127.0.0.1:8000 en el navegador.

La base de datos SQLite se crea automáticamente en `web/data/sastreria.db`.

> Esta primera versión es para pruebas locales. Antes de publicarla en Internet hay que añadir autenticación y configurar copias de seguridad.
