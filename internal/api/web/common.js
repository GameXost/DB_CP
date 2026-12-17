export const $ = id => document.getElementById(id)
export const rub = value => (value / 100).toLocaleString('ru-RU') + ' ₽'
const date = value => value.split('-').reverse().join('.')
export const dates = room => date(room.date_from) + ' — ' + date(room.date_to)
export const nights = room => (Date.parse(room.date_to) - Date.parse(room.date_from)) / 86400000

export function countText(count, one, few, many) {
  const plural = new Intl.PluralRules('ru').select(count)
  return count + ' ' + ({one, few, many})[plural]
}

export function dateRange(from, to) {
  const nextDay = value => new Date(Date.parse(value) + 86400000).toISOString().slice(0, 10)
  from.min = new Date().toLocaleDateString('sv-SE')
  from.value ||= from.min
  from.onchange = () => {
    to.min = nextDay(from.value || from.min)
    if (to.value < to.min) to.value = to.min
  }
  from.onchange()
}

export function node(tag, text, className = '') {
  const el = document.createElement(tag)
  el.className = className
  el.textContent = text
  return el
}

export function button(text, click, className = '') {
  const btn = node('button', text, className)
  btn.type = 'button'
  btn.onclick = click
  return btn
}

export function addRow(table, ...values) {
  const row = table.insertRow()
  for (const value of values) row.insertCell().append(value)
  if (values.length === 1) row.cells[0].colSpan = table.parentElement.tHead.rows[0].cells.length
  return row
}

export async function api(path, method = 'GET', data) {
  const options = { method }
  if (data) {
    options.headers = { 'Content-Type': 'application/json' }
    options.body = JSON.stringify(data)
  }
  let response
  try {
    response = await fetch(path, options)
  } catch {
    throw new Error('Нет связи с сервером. Проверьте подключение.')
  }
  if (!response.ok) {
    const message = {
      400: 'Проверьте введённые данные.',
      404: 'Запись не найдена. Обновите страницу.',
      409: 'Номер занят или статус брони изменился. Проверьте данные.'
    }[response.status] || 'Запрос не выполнен. Попробуйте ещё раз.'
    throw Object.assign(new Error(message), { status: response.status })
  }
  if (response.status !== 204) return response.json()
}

export async function list(path, filters) {
  const results = []
  for (;;) {
    const params = new URLSearchParams({ ...filters, limit: 100, offset: results.length })
    const page = await api(path + '?' + params)
    results.push(...page)
    if (page.length < 100) return results
  }
}
