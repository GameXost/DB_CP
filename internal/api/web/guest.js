import { $, addRow, api, button, dates, list, nights, node, rub } from './common.js'
import { guest, initProfiles } from './profile.js'
import { initSearch, searchRooms, showDraft } from './selection.js'

const hotels = new Map()
const bookings = $('bookings'), details = $('details'), payment = $('payment')
const statuses = {
  pending: 'Ожидает оплаты', confirmed: 'Подтверждена',
  completed: 'Завершена', cancelled: 'Отменена'
}
const stayStatuses = { not_checked_in: 'Ожидает заезда', checked_in: 'Заселён', checked_out: 'Выселился' }
const localTime = value => new Date(value).toLocaleString('ru-RU', { dateStyle: 'short', timeStyle: 'short' })
const shortID = b => 'Бронь № ' + b.id.slice(0, 8)
const stayLabel = r => '№ ' + r.number + ' · ' + dates(r)
const hotelName = b => hotels.get(b.rooms[0]?.hotel_id) || 'Без номера'
const amount = b => b.payment ? rub(b.payment.amount) : 'Без платежа'
const isPaid = b => b.status === 'confirmed' && b.payment?.status === 'paid'
const canRefund = b => isPaid(b) && b.rooms.every(r => r.status === 'not_checked_in')

for (const close of document.querySelectorAll('.close')) {
  close.onclick = () => close.closest('dialog').close()
}

function status(b) {
  if (b.payment?.status === 'refunded') return 'Возврат выполнен'
  if (b.payment?.status === 'failed' && b.status === 'pending') return 'Оплата не прошла'
  return statuses[b.status]
}

async function transition(b, action, result) {
  payment.close()
  bookings.inert = true
  $('profileButton').disabled = true
  let message = ''
  try {
    await api('/bookings/' + b.id + '/' + action, 'POST', result ? { result } : undefined)
  } catch (err) {
    message = err.message
  } finally {
    await showBookings(message)
    bookings.inert = false
    $('profileButton').disabled = false
    searchRooms()
  }
}

async function changeStay(booking, stay, action) {
  const verb = action === 'check-in' ? 'Заселиться в номер' : 'Выехать из номера'
  const warning = action === 'check-in' && canRefund(booking) ? '\nПосле заезда вернуть деньги за всю бронь нельзя.' : ''
  if (!confirm(verb + ' № ' + stay.number + ' (' + dates(stay) + ')?' + warning)) return
  details.inert = true
  const path = '/bookings/' + booking.id
  try {
    const updated = await api(path + '/' + action, 'POST', { booking_room_id: stay.id })
    if (details.open) showDetails(updated)
  } catch (err) {
    $('stayError').textContent = err.status === 409 && action === 'check-in'
      ? 'Проверьте, оформлен ли предыдущий выезд из номера № ' + stay.number + '. Затем откройте бронь заново.'
      : err.message
  } finally {
    details.inert = false
    await showBookings()
  }
}

function pay(b) {
  $('payInfo').textContent = shortID(b) + ' · ' + hotelName(b)
  $('pay').textContent = 'Оплатить ' + amount(b)
  $('pay').onclick = () => transition(b, 'pay', 'paid')
  $('fail').onclick = () => transition(b, 'pay', 'failed')
  payment.showModal()
}

function stayActions(booking, stay, occupied) {
  const actions = node('div', '', 'stayActions')
  actions.append(node('span', stayStatuses[stay.status], 'status ' + stay.status))
  if (!isPaid(booking)) return actions
  if (stay.status === 'checked_in') {
    actions.append(button('Выехать', () => changeStay(booking, stay, 'check-out'), 'secondary'))
  } else if (stay.status === 'not_checked_in') {
    if (occupied.has(stay.room_id)) actions.append(node('small', 'Сначала оформите выезд из этого номера'))
    else actions.append(button('Заселиться', () => changeStay(booking, stay, 'check-in')))
  }
  return actions
}

function showDetails(b) {
  const scroll = details.open ? details.scrollTop : 0
  $('bookingTitle').textContent = shortID(b)
  $('stayError').textContent = ''
  const body = $('breakdown')
  body.replaceChildren(node('strong', hotelName(b)), node('small', 'ID брони · ' + b.id))
  const occupied = new Set(b.rooms.filter(r => r.status === 'checked_in').map(r => r.room_id))
  for (const r of b.rooms) {
    const room = node('div', '', 'stay')
    room.append(node('strong', stayLabel(r)))
    if (r.nightly_price != null) room.append(node('p', 'Проживание · ' + nights(r) + ' × ' + rub(r.nightly_price)))
    for (const s of r.services) {
      const count = s.quantity > 1 ? s.quantity + ' × ' : ''
      room.append(node('p', s.name + ' · ' + count + rub(s.unit_price)))
    }
    if (b.status === 'confirmed' || b.status === 'completed') {
      room.append(stayActions(b, r, occupied))
      if (r.checked_in_at) room.append(node('small', 'Заезд отмечен · ' + localTime(r.checked_in_at)))
      if (r.checked_out_at) room.append(node('small', 'Выезд отмечен · ' + localTime(r.checked_out_at)))
    }
    body.append(room)
  }
  body.append(node('strong', status(b) + ' · ' + amount(b)))
  if (b.payment) body.append(node('small', 'ID платежа · ' + b.payment.id))
  if (!details.open) details.showModal()
  details.scrollTop = scroll
}

function bookingRow(b) {
  const name = node('div', hotelName(b))
  name.append(button(shortID(b), () => showDetails(b), 'link'))
  const stays = node('div', '', 'periods')
  for (const r of b.rooms) stays.append(node('p', stayLabel(r)))
  const actions = node('div', '', 'actions')
  if (b.status === 'pending') {
    if (b.payment) actions.append(button(b.payment.status === 'failed' ? 'Повторить оплату' : 'Оплатить', () => pay(b)))
    actions.append(button('Отменить', () => {
      if (confirm('Отменить бронь № ' + b.id.slice(0, 8) + ' целиком?')) transition(b, 'cancel')
    }, 'secondary'))
  }
  if (canRefund(b)) {
    actions.append(button('Отменить с возвратом', () => {
      if (confirm('Отменить всю бронь и вернуть ' + amount(b) + '?')) transition(b, 'refund')
    }, 'secondary'))
  }
  addRow(bookings, name, stays, amount(b), node('span', status(b), 'status ' + b.status), actions)
}

let revision = 0, visible = 6
async function showBookings(message = '') {
  const current = ++revision
  $('historyError').textContent = message
  $('more').hidden = true
  if (!guest) {
    addRow(bookings, 'Создайте профиль, чтобы забронировать номер')
    return
  }
  try {
    const items = await list('/bookings', { user_id: guest.id })
    items.sort((a, b) => b.created_at.localeCompare(a.created_at))
    const data = await Promise.all(items.slice(0, visible).map(b => api('/bookings/' + b.id)))
    if (revision !== current) return
    bookings.replaceChildren()
    if (!data.length) addRow(bookings, 'У вас пока нет бронирований')
    for (const b of data) bookingRow(b)
    $('more').hidden = items.length <= visible
  } catch (err) {
    if (revision === current) $('historyError').textContent = err.message
  }
}

$('more').onclick = () => {
  visible += 6
  showBookings()
}

try {
  const all = await list('/hotels')
  all.sort((a, b) => a.name.localeCompare(b.name, 'ru'))
  for (const h of all) hotels.set(h.id, h.name)
  await Promise.all([
    initSearch(all, async () => {
      await showBookings()
      bookings.rows[0]?.scrollIntoView({ block: 'nearest' })
    }),
    initProfiles(() => {
      bookings.replaceChildren()
      visible = 6
      showDraft()
      showBookings()
    })
  ])
} catch (err) {
  $('error').textContent = err.message
}
