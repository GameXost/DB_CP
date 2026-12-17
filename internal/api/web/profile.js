import { $, api } from './common.js'

const demo = '10000000-0000-4000-8000-000000000001'
const storageKey = 'hotel.profiles'
const profile = $('profile'), select = $('profiles'), fields = ['name', 'email', 'phone']
const error = $('profileError')
const users = new Map()

export let guest
export const guestName = (user = guest) => user.id === demo ? 'Демо-гость' : user.name

function display(user) {
  const shared = user?.id === demo
  $('profileTitle').textContent = user ? 'Профиль гостя' : 'Новый профиль'
  select.parentElement.hidden = !user
  select.value = user?.id || ''
  for (const key of fields) {
    $(key).value = user?.[key] || ''
    $(key).readOnly = shared
  }
  $('profileHint').textContent = shared
    ? 'Общий демопрофиль. Создайте свой профиль для отдельных бронирований.'
    : 'Обязательно только имя. Профили этого браузера доступны без пароля.'
  $('removeProfile').hidden = !user || shared
  $('saveProfile').textContent = user ? 'Сохранить' : 'Создать'
  $('saveProfile').hidden = shared
  error.textContent = ''
}

export async function initProfiles(onChange) {
  let ids = []
  try {
    ids = JSON.parse(localStorage.getItem(storageKey) || '[]')
  } catch {
    ids = []
  }

  async function load(id) {
    try {
      return await api('/users/' + encodeURIComponent(id))
    } catch (err) {
      if (err.status !== 404) throw err
    }
  }

  const saved = await Promise.all([...new Set([...(Array.isArray(ids) ? ids : []), demo])].map(load))
  for (const user of saved) {
    if (user) users.set(user.id, user)
  }

  function activate(user) {
    guest = user
    if (!guest) {
      $('profileButton').textContent = 'Создать профиль'
      onChange()
      return
    }
    users.set(user.id, user)
    select.replaceChildren()
    for (const item of users.values()) select.add(new Option(guestName(item), item.id))
    select.value = guest.id
    $('profileButton').textContent = guestName() + ' · Профиль'
    try {
      localStorage.setItem(storageKey, JSON.stringify([guest.id, ...[...users.keys()].filter(id => id !== guest.id)]))
    } catch {
      $('error').textContent = 'Хранилище браузера недоступно. Выбор профиля действует до перезагрузки.'
    }
    onChange()
  }

  $('profileButton').disabled = false
  $('profileButton').onclick = () => {
    display(guest)
    profile.showModal()
  }
  select.onchange = () => {
    activate(users.get(select.value))
    display(guest)
  }
  $('newProfile').onclick = () => {
    display(null)
    $('name').focus()
  }

  $('contacts').onsubmit = async event => {
    event.preventDefault()
    const id = select.value
    if (id === demo) return
    const data = {}
    for (const key of fields) {
      const value = $(key).value.trim() || null
      if (!id || value !== guest[key]) data[key] = value
    }
    if (!Object.keys(data).length) return profile.close()
    if (!$('name').value.trim()) {
      error.textContent = 'Введите имя гостя.'
      return
    }
    profile.inert = true
    try {
      const user = id ? await api('/users/' + id, 'PATCH', data) : await api('/users', 'POST', data)
      activate(user)
      profile.close()
    } catch (err) {
      error.textContent = err.status === 409 ? 'Эта почта или телефон уже заняты.' : err.message
    } finally {
      profile.inert = false
    }
  }

  $('removeProfile').onclick = async () => {
    if (!select.value || guest.id === demo || !confirm('Удалить профиль «' + guest.name + '»?')) return
    profile.inert = true
    try {
      await api('/users/' + guest.id, 'DELETE')
      users.delete(guest.id)
      activate(users.get(demo) || users.values().next().value)
      profile.close()
    } catch (err) {
      error.textContent = err.status === 409
        ? 'У гостя есть брони. Даже после отмены они остаются в истории, поэтому удалить профиль нельзя.'
        : err.message
    } finally {
      profile.inert = false
    }
  }
  activate(users.values().next().value)
}
