import { $, addRow, api, button, countText, dateRange, dates, list, nights, node, rub } from './common.js'
import { guest, guestName } from './profile.js'

const hotel = $('hotel'), arrival = $('arrival'), departure = $('departure')
const rooms = $('rooms'), chosen = []
let results, request = 0

const available = (hotel_id, { date_from, date_to }) =>
  list('/rooms/available', { hotel_id, date_from, date_to })

const isParking = s => s.name === 'Парковка (за сутки)' || s.name === 'Parking'

function estimate(room) {
  const extras = room.services.reduce((sum, s) => sum + s.unit_price * s.quantity, 0)
  return room.nightly_price * nights(room) + extras
}

function overlaps(roomID, stay, except) {
  return chosen.some(r => r !== except && r.room_id === roomID &&
    r.date_from < stay.date_to && stay.date_from < r.date_to)
}

function showRooms() {
  if (!results) return
  const { hotelID, types, free, stay } = results
  const duration = nights(stay)
  const period = countText(duration, 'ночь', 'ночи', 'ночей')
  $('period').textContent = 'За ' + period
  rooms.replaceChildren()
  for (const type of types) {
    const number = document.createElement('select')
    number.setAttribute('aria-label', 'Номер комнаты · ' + type.name)
    for (const room of free) {
      if (room.room_type_id === type.id && !overlaps(room.id, stay)) {
        number.add(new Option(room.number, room.id))
      }
    }
    if (!number.length) continue
    const add = button('Добавить', () => {
      const room = free.find(r => r.id === number.value)
      chosen.push({
        ...stay, room_id: room.id, number: room.number, name: type.name, hotelID,
        nightly_price: room.base_price, services: []
      })
      showDraft()
      showRooms()
    })
    const row = addRow(rooms, type.name, number, type.capacity, rub(type.base_price), rub(duration * type.base_price), add)
    row.cells[4].dataset.period = 'за ' + period
  }
  if (!rooms.rows.length) addRow(rooms, free.length
    ? 'Все доступные номера уже выбраны на пересекающиеся даты. Измените даты поиска или состав брони.'
    : 'На эти даты свободных номеров нет')
}

export async function searchRooms() {
  const revision = ++request
  results = null
  rooms.replaceChildren()
  $('error').textContent = ''
  if (!$('search').checkValidity() || !hotel.value) return
  const hotelID = hotel.value
  const stay = { date_from: arrival.value, date_to: departure.value }
  try {
    const [free, types] = await Promise.all([
      available(hotelID, stay),
      list('/room-types', { hotel_id: hotelID, sort: 'base_price' })
    ])
    if (revision !== request) return
    results = { hotelID, types, free, stay }
    $('address').textContent = hotel.selectedOptions[0].dataset.address
    showRooms()
  } catch (err) {
    if (revision === request) $('error').textContent = err.message
  }
}

export function showDraft() {
  $('draft').hidden = !chosen.length
  $('toDraft').hidden = !chosen.length
  hotel.disabled = chosen.length > 0
  $('draftError').textContent = ''
  $('items').replaceChildren()
  if (!chosen.length) return
  let total = 0
  for (const room of chosen) {
    const item = node('div', '', 'item')
    const info = node('div', '№ ' + room.number + ' · ' + room.name)
    info.append(node('small', dates(room)))
    const services = room.services.map(s => isParking(s) ? 'Парковка' : s.name).join(' · ')
    const actions = node('div', '', 'actions')
    actions.append(button('Даты и услуги', () => editRoom(room), 'secondary'),
      button('Убрать', () => {
        chosen.splice(chosen.indexOf(room), 1)
        showDraft()
        showRooms()
      }, 'link danger'))
    const price = estimate(room)
    total += price
    item.append(info, node('small', services || 'Без услуг'), node('strong', rub(price)), actions)
    $('items').append(item)
  }
  $('draftHotel').textContent = hotel.selectedOptions[0].textContent
  const uniqueRooms = new Set(chosen.map(r => r.room_id)).size
  const count = uniqueRooms === chosen.length
    ? countText(chosen.length, 'номер', 'номера', 'номеров')
    : countText(chosen.length, 'проживание', 'проживания', 'проживаний')
  $('total').textContent = count + ' · ' + rub(total)
  $('toDraft').textContent = 'К брони · ' + $('total').textContent
  $('owner').textContent = (guest ? guestName() + ' · ' : '') + 'Одна бронь и один платёж'
  $('book').disabled = !guest
}

async function editRoom(room) {
  const dialog = $('roomDialog'), form = $('roomOptions')
  const from = $('from'), to = $('to'), meal = $('meal')
  let services
  try {
    services = await list('/services', { hotel_id: room.hotelID, sort: 'unit_price' })
  } catch (err) {
    $('draftError').textContent = err.message
    return
  }
  if (dialog.open || !chosen.includes(room) || $('draft').inert) return
  $('roomTitle').textContent = 'Номер ' + room.number + ' · ' + room.name
  $('roomError').textContent = ''
  from.value = room.date_from
  to.value = room.date_to
  dateRange(from, to)
  meal.replaceChildren(new Option('Без питания', ''))
  $('extras').replaceChildren()
  for (const s of services) {
    const selected = room.services.some(item => item.id === s.id)
    if (s.kind === 'meal_plan') {
      if (s.name === 'Без питания') continue
      meal.add(new Option(s.name + ' · ' + rub(s.unit_price) + ' за ночь', s.id))
      if (selected) meal.value = s.id
    } else {
      const field = node('label', '')
      const input = document.createElement('input')
      input.type = 'checkbox'
      input.checked = selected
      input.name = s.id
      const parking = isParking(s)
      const price = rub(s.unit_price) + (parking ? ' в сутки' : '')
      field.append(input, parking ? 'Парковка на весь срок' : s.name, node('span', price))
      $('extras').append(field)
    }
  }
  meal.parentElement.hidden = meal.length === 1

  function changes() {
    const edited = { ...room, date_from: from.value, date_to: to.value, services: [] }
    for (const s of services) {
      if (s.id !== meal.value && !form.elements.namedItem(s.id)?.checked) continue
      const quantity = s.kind === 'meal_plan' || isParking(s) ? nights(edited) : 1
      edited.services.push({ ...s, quantity })
    }
    return edited
  }
  function updatePrice() {
    $('roomTotal').textContent = form.checkValidity() ? rub(estimate(changes())) : '—'
  }
  form.oninput = updatePrice
  form.onchange = updatePrice
  updatePrice()
  form.onsubmit = async event => {
    event.preventDefault()
    const edited = changes()
    if (overlaps(room.room_id, edited, room)) {
      $('roomError').textContent = 'Этот номер уже выбран на пересекающиеся даты.'
      return
    }
    form.inert = true
    try {
      const free = await available(room.hotelID, edited)
      if (!dialog.open || !chosen.includes(room)) return
      const current = free.find(r => r.id === room.room_id)
      if (!current) {
        $('roomError').textContent = 'На эти даты номер занят. Выберите другой период.'
        return
      }
      edited.nightly_price = current.base_price
      chosen[chosen.indexOf(room)] = edited
      showDraft()
      showRooms()
      dialog.close()
    } catch (err) {
      $('roomError').textContent = err.message
    } finally {
      form.inert = false
    }
  }
  dialog.showModal()
}

export function initSearch(hotels, onBooked) {
  for (const h of hotels) {
    const option = new Option(h.name, h.id)
    option.dataset.address = h.address
    hotel.add(option)
  }
  dateRange(arrival, departure)
  departure.valueAsNumber = arrival.valueAsNumber + 2 * 86400000
  $('search').oninput = () => {
    request++
    results = null
    rooms.replaceChildren()
    $('address').textContent = ''
    addRow(rooms, 'Нажмите «Найти номера», чтобы обновить список')
  }
  $('search').onsubmit = event => {
    event.preventDefault()
    searchRooms()
  }
  $('book').onclick = async () => {
    if (!chosen.length || !guest) return
    const items = chosen.map(({room_id, date_from, date_to, services}) => ({
      room_id, date_from, date_to,
      services: services.map(({id, kind, quantity}) =>
        kind === 'meal_plan' ? { service_id: id } : { service_id: id, quantity })
    }))
    $('draft').inert = true
    $('rooms').inert = true
    $('profileButton').disabled = true
    try {
      await api('/bookings', 'POST', { user_id: guest.id, rooms: items })
      chosen.length = 0
      showDraft()
      await onBooked()
    } catch (err) {
      $('draftError').textContent = err.status === 409
        ? 'Один из номеров уже занят. Бронь не создана. Измените даты или уберите занятый номер.'
        : err.message
    } finally {
      $('draft').inert = false
      $('rooms').inert = false
      $('profileButton').disabled = false
      searchRooms()
    }
  }
  return searchRooms()
}
