const $ = (id) => document.getElementById(id);
let clients = [];
let orders = [];

async function api(path, options = {}) {
  const response = await fetch(path, {
    headers: { 'Content-Type': 'application/json', ...(options.headers || {}) },
    ...options,
  });
  const body = await response.json().catch(() => ({}));
  if (!response.ok) throw new Error(body.detail || 'No se pudo completar la operación.');
  return body;
}

function notify(message) {
  const toast = $('toast');
  toast.textContent = message;
  toast.classList.add('show');
  window.setTimeout(() => toast.classList.remove('show'), 2600);
}

function showTab(name) {
  document.querySelectorAll('.tab').forEach((button) => button.classList.toggle('active', button.dataset.tab === name));
  $('orders-panel').classList.toggle('hidden', name !== 'orders');
  $('clients-panel').classList.toggle('hidden', name !== 'clients');
}

document.querySelectorAll('.tab').forEach((button) => button.addEventListener('click', () => showTab(button.dataset.tab)));
$('show-order-form').addEventListener('click', () => {
  if (!clients.length) {
    showTab('clients');
    notify('Primero registra al cliente.');
    return;
  }
  $('order-form').classList.remove('hidden');
  $('order-form').scrollIntoView({ behavior: 'smooth', block: 'start' });
});
$('cancel-order').addEventListener('click', () => $('order-form').classList.add('hidden'));

function renderClients() {
  $('clients-list').innerHTML = clients.length ? clients.map((client) => `
    <tr><td>${escapeHtml(client.name)}</td><td>${escapeHtml(client.phone)}</td><td>${escapeHtml(client.address || '—')}</td></tr>`).join('') : '<tr><td colspan="3" class="empty">Todavía no hay clientes registrados.</td></tr>';
  $('order-client').innerHTML = '<option value="">Selecciona un cliente</option>' + clients.map((client) => `<option value="${client.id}">${escapeHtml(client.name)} — ${escapeHtml(client.phone)}</option>`).join('');
}

function renderOrders() {
  $('order-count').textContent = orders.length;
  $('orders-list').innerHTML = orders.length ? orders.map((order) => {
    const statusClass = order.status === 'Terminado' ? 'done' : order.status === 'Entregado' ? 'delivered' : '';
    return `<tr>
      <td><strong>${escapeHtml(order.client_name)}</strong><br><small>${escapeHtml(order.client_phone || '')}</small></td>
      <td>${escapeHtml(order.garment)}</td>
      <td>${formatDate(order.delivery_date)}${order.delivery_time ? `<br><small>${escapeHtml(order.delivery_time)}</small>` : ''}</td>
      <td>S/ ${money(order.total)}</td>
      <td>S/ ${money(order.balance)}</td>
      <td><select class="status-select" data-id="${order.id}" aria-label="Estado del pedido ${order.id}">
        ${['Pendiente','En proceso','Terminado','Entregado'].map((status) => `<option ${order.status === status ? 'selected' : ''}>${status}</option>`).join('')}
      </select></td>
    </tr>`;
  }).join('') : '<tr><td colspan="6" class="empty">Todavía no hay pedidos registrados.</td></tr>';
  document.querySelectorAll('.status-select').forEach((select) => select.addEventListener('change', async (event) => {
    try {
      await api(`/api/orders/${select.dataset.id}/status?status=${encodeURIComponent(event.target.value)}`, { method: 'PATCH' });
      await loadOrders();
      notify('Estado actualizado.');
    } catch (error) { notify(error.message); }
  }));
}

function escapeHtml(value) {
  return String(value ?? '').replace(/[&<>"']/g, (char) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[char]));
}
function money(value) { return Number(value || 0).toFixed(2); }
function formatDate(value) {
  if (!value) return '—';
  const [year, month, day] = value.split('-');
  return `${day}/${month}/${year}`;
}

async function loadClients() {
  clients = await api('/api/clients');
  renderClients();
}
async function loadOrders() {
  orders = await api('/api/orders');
  renderOrders();
}

$('client-form').addEventListener('submit', async (event) => {
  event.preventDefault();
  $('client-error').textContent = '';
  try {
    await api('/api/clients', { method: 'POST', body: JSON.stringify({
      name: $('client-name').value.trim(), phone: $('client-phone').value.trim(), address: $('client-address').value.trim(),
    }) });
    event.target.reset();
    await loadClients();
    notify('Cliente guardado correctamente.');
  } catch (error) { $('client-error').textContent = error.message; }
});

$('order-form').addEventListener('submit', async (event) => {
  event.preventDefault();
  $('order-error').textContent = '';
  try {
    await api('/api/orders', { method: 'POST', body: JSON.stringify({
      client_id: Number($('order-client').value), garment: $('garment').value.trim(),
      description: $('description').value.trim(), measurements: $('measurements').value.trim(),
      received_date: $('received-date').value, delivery_date: $('delivery-date').value,
      delivery_time: $('delivery-time').value, total: Number($('total').value), advance: Number($('advance').value),
    }) });
    event.target.reset();
    $('advance').value = '0';
    $('order-form').classList.add('hidden');
    await loadOrders();
    notify('Pedido guardado correctamente.');
  } catch (error) { $('order-error').textContent = error.message; }
});

async function start() {
  const today = new Date().toLocaleDateString('en-CA');
  $('received-date').value = today;
  $('delivery-date').value = today;
  try { await loadClients(); await loadOrders(); }
  catch (error) { notify(error.message); }
}
start();
