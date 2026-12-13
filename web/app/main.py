from pathlib import Path
import sqlite3
from contextlib import contextmanager
from datetime import date

from fastapi import FastAPI, HTTPException
from fastapi.responses import FileResponse
from fastapi.staticfiles import StaticFiles
from pydantic import BaseModel, Field

BASE_DIR = Path(__file__).resolve().parent.parent
DATA_DIR = BASE_DIR / "data"
DB_PATH = DATA_DIR / "sastreria.db"
STATIC_DIR = BASE_DIR / "static"
DATA_DIR.mkdir(exist_ok=True)

app = FastAPI(title="Sistema de Sastrería", version="0.1.0")


@contextmanager
def connection():
    conn = sqlite3.connect(DB_PATH)
    conn.row_factory = sqlite3.Row
    try:
        yield conn
        conn.commit()
    finally:
        conn.close()


def initialize_database():
    with connection() as conn:
        conn.execute("""
            CREATE TABLE IF NOT EXISTS clients (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                name TEXT NOT NULL,
                phone TEXT NOT NULL,
                address TEXT DEFAULT '',
                created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP
            )
        """)
        conn.execute("""
            CREATE TABLE IF NOT EXISTS orders (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                client_id INTEGER NOT NULL,
                garment TEXT NOT NULL,
                description TEXT DEFAULT '',
                measurements TEXT DEFAULT '',
                received_date TEXT NOT NULL,
                delivery_date TEXT NOT NULL,
                delivery_time TEXT DEFAULT '',
                total REAL NOT NULL CHECK(total >= 0),
                advance REAL NOT NULL DEFAULT 0 CHECK(advance >= 0),
                status TEXT NOT NULL DEFAULT 'Pendiente',
                created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
                FOREIGN KEY(client_id) REFERENCES clients(id)
            )
        """)


class ClientInput(BaseModel):
    name: str = Field(min_length=2, max_length=120)
    phone: str = Field(min_length=6, max_length=25)
    address: str = Field(default="", max_length=250)


class OrderInput(BaseModel):
    client_id: int
    garment: str = Field(min_length=2, max_length=80)
    description: str = Field(default="", max_length=1000)
    measurements: str = Field(default="", max_length=1000)
    received_date: date
    delivery_date: date
    delivery_time: str = Field(default="", max_length=10)
    total: float = Field(ge=0)
    advance: float = Field(default=0, ge=0)


@app.on_event("startup")
def startup():
    initialize_database()


@app.get("/api/clients")
def list_clients():
    with connection() as conn:
        rows = conn.execute("SELECT * FROM clients ORDER BY name COLLATE NOCASE").fetchall()
        return [dict(row) for row in rows]


@app.post("/api/clients", status_code=201)
def create_client(data: ClientInput):
    with connection() as conn:
        cursor = conn.execute(
            "INSERT INTO clients (name, phone, address) VALUES (?, ?, ?)",
            (data.name.strip(), data.phone.strip(), data.address.strip()),
        )
        row = conn.execute("SELECT * FROM clients WHERE id = ?", (cursor.lastrowid,)).fetchone()
        return dict(row)


@app.get("/api/orders")
def list_orders():
    with connection() as conn:
        rows = conn.execute("""
            SELECT orders.*, clients.name AS client_name, clients.phone AS client_phone,
                   (orders.total - orders.advance) AS balance
            FROM orders JOIN clients ON clients.id = orders.client_id
            ORDER BY orders.delivery_date ASC, orders.id DESC
        """).fetchall()
        return [dict(row) for row in rows]


@app.post("/api/orders", status_code=201)
def create_order(data: OrderInput):
    if data.advance > data.total:
        raise HTTPException(status_code=400, detail="El adelanto no puede superar el precio total.")
    if data.delivery_date < data.received_date:
        raise HTTPException(status_code=400, detail="La entrega no puede ser anterior a la recepción.")
    with connection() as conn:
        client = conn.execute("SELECT id FROM clients WHERE id = ?", (data.client_id,)).fetchone()
        if not client:
            raise HTTPException(status_code=404, detail="No se encontró el cliente.")
        cursor = conn.execute("""
            INSERT INTO orders
            (client_id, garment, description, measurements, received_date, delivery_date,
             delivery_time, total, advance)
            VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)
        """, (
            data.client_id, data.garment.strip(), data.description.strip(), data.measurements.strip(),
            data.received_date.isoformat(), data.delivery_date.isoformat(), data.delivery_time,
            data.total, data.advance,
        ))
        order_id = cursor.lastrowid
        row = conn.execute("""
            SELECT orders.*, clients.name AS client_name,
                   (orders.total - orders.advance) AS balance
            FROM orders JOIN clients ON clients.id = orders.client_id WHERE orders.id = ?
        """, (order_id,)).fetchone()
        return dict(row)


@app.patch("/api/orders/{order_id}/status")
def update_order_status(order_id: int, status: str):
    allowed = {"Pendiente", "En proceso", "Terminado", "Entregado"}
    if status not in allowed:
        raise HTTPException(status_code=400, detail="Estado no válido.")
    with connection() as conn:
        cursor = conn.execute("UPDATE orders SET status = ? WHERE id = ?", (status, order_id))
        if cursor.rowcount == 0:
            raise HTTPException(status_code=404, detail="No se encontró el pedido.")
    return {"ok": True}


app.mount("/static", StaticFiles(directory=STATIC_DIR), name="static")


@app.get("/")
def home():
    return FileResponse(STATIC_DIR / "index.html")
