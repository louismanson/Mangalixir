const SELECTOR = "select[data-searchable-multiselect]"

const classes = {
  root: "relative",
  control:
    "flex min-h-11 w-full cursor-text flex-wrap items-center gap-1.5 rounded-[0.625rem] border border-transparent bg-surface-2 px-2 py-1.5 text-[0.9375rem] text-fg transition-colors focus-within:border-accent",
  chip: "inline-flex max-w-full items-center gap-1 rounded-full bg-surface-3 py-1 pr-1 pl-2.5 text-sm font-medium text-fg",
  chipText: "truncate",
  chipButton: "grid size-5 shrink-0 place-items-center rounded-full text-fg-soft transition-colors hover:bg-accent hover:text-on-accent",
  search:
    "min-h-8 min-w-24 flex-1 border-0 bg-transparent px-1 text-[0.9375rem] text-fg outline-none placeholder:text-fg-soft focus:ring-0",
  dropdown:
    "absolute left-0 right-0 z-40 mt-1.5 max-h-56 overflow-y-auto rounded-xl bg-surface-2 p-1.5 shadow-xl",
  option: "flex w-full items-center rounded-lg px-2.5 py-2 text-left text-[0.9375rem] text-fg transition-colors hover:bg-surface-3",
  createOption:
    "flex w-full items-center gap-2 rounded-lg px-2.5 py-2 text-left text-[0.9375rem] font-medium text-accent transition-colors hover:bg-surface-3",
  empty: "px-2.5 py-2 text-[0.9375rem] text-fg-soft",
}

function selectedValues(select) {
  return new Set(Array.from(select.selectedOptions, option => option.value))
}

function allOptions(select) {
  return Array.from(select.options).filter(option => option.value)
}

function availableOptions(select, selected, query) {
  const normalizedQuery = query.trim().toLowerCase()
  const valueQuery = normalizeValue(query)

  return allOptions(select).filter(option => {
    if (selected.has(option.value)) {
      return false
    }

    return option.text.toLowerCase().includes(normalizedQuery) || option.value.includes(valueQuery)
  })
}

// Same rules as `MangaField.normalize_name/1`, so a typed value matches the saved one.
function normalizeValue(text) {
  return text.trim().toLowerCase().replace(/\s*:\s*/g, ":").replace(/\s+/g, "_")
}

function creatable(select) {
  return select.dataset.multiselectCreatable === "true"
}

// The value a creatable select would add for the query, or null when it adds nothing new.
function newValue(select, query) {
  const value = normalizeValue(query)
  if (!creatable(select) || value === "") return null

  const lowerQuery = query.trim().toLowerCase()
  const exists = allOptions(select).some(option =>
    option.value === value || option.text.trim().toLowerCase() === lowerQuery
  )

  return exists ? null : value
}

function texts(select) {
  return select.closest("[data-multiselect-search]").dataset
}

function labelFor(select) {
  return select.closest("label")?.querySelector(".label")?.textContent?.trim() || texts(select).multiselectAny
}

function syncSelected(select, selected) {
  allOptions(select).forEach(option => {
    option.selected = selected.has(option.value)
  })

  select.dispatchEvent(new Event("change", {bubbles: true}))
}

function makeButton(text, className) {
  const element = document.createElement("button")
  element.type = "button"
  element.className = className
  element.textContent = text
  return element
}

function findOption(select, value) {
  return allOptions(select).find(option => option.value === value)
}

function addOption(select, value, label) {
  if (findOption(select, value)) return

  const option = document.createElement("option")
  option.value = value
  option.textContent = label
  select.append(option)
}

function initSelect(select) {
  if (select.dataset.searchableMultiselectReady === "true") {
    return
  }

  select.dataset.searchableMultiselectReady = "true"
  select.classList.add("sr-only")
  select.tabIndex = -1

  const selected = selectedValues(select)
  const root = document.createElement("div")
  root.className = classes.root

  const control = document.createElement("div")
  control.className = classes.control
  control.setAttribute("role", "combobox")
  control.setAttribute("aria-haspopup", "listbox")
  control.setAttribute("aria-expanded", "false")

  const search = document.createElement("input")
  search.type = "search"
  search.className = classes.search
  search.placeholder = texts(select).multiselectSearch.replace("{label}", labelFor(select).toLowerCase())
  search.autocomplete = "off"

  const dropdown = document.createElement("div")
  dropdown.className = classes.dropdown
  dropdown.hidden = true
  dropdown.setAttribute("role", "listbox")

  select.insertAdjacentElement("afterend", root)
  root.append(control, dropdown)

  function openDropdown() {
    dropdown.hidden = false
    control.setAttribute("aria-expanded", "true")
  }

  function closeDropdown() {
    dropdown.hidden = true
    control.setAttribute("aria-expanded", "false")
  }

  function renderControl() {
    control.replaceChildren()

    selected.forEach(value => {
      const option = findOption(select, value)
      if (!option) {
        return
      }

      const chip = document.createElement("span")
      chip.className = classes.chip

      const label = document.createElement("span")
      label.className = classes.chipText
      label.textContent = option.text

      const remove = makeButton("x", classes.chipButton)
      remove.setAttribute("aria-label", texts(select).multiselectRemove.replace("{option}", option.text))
      remove.addEventListener("click", event => {
        event.stopPropagation()
        selected.delete(value)
        syncSelected(select, selected)
        render()
        search.focus()
      })

      chip.append(label, remove)
      control.append(chip)
    })

    control.append(search)
  }

  function selectValue(value, label) {
    addOption(select, value, label)
    selected.add(value)
    search.value = ""
    syncSelected(select, selected)
    render()
    openDropdown()
    search.focus()
  }

  function createItem(value) {
    const item = makeButton(texts(select).multiselectAdd.replace("{option}", search.value.trim()), classes.createOption)
    item.setAttribute("role", "option")
    item.dataset.multiselectCreate = "true"
    item.addEventListener("mousedown", event => event.preventDefault())
    item.addEventListener("click", () => selectValue(value, search.value.trim()))
    return item
  }

  function renderDropdown() {
    dropdown.replaceChildren()
    const matches = availableOptions(select, selected, search.value)
    const value = newValue(select, search.value)

    if (value) dropdown.append(createItem(value))

    if (matches.length === 0 && value) return

    if (matches.length === 0) {
      const empty = document.createElement("p")
      empty.className = classes.empty
      empty.textContent = texts(select).multiselectEmpty
      dropdown.append(empty)
      return
    }

    matches.forEach(option => {
      const item = makeButton(option.text, classes.option)
      item.setAttribute("role", "option")
      item.addEventListener("mousedown", event => event.preventDefault())
      item.addEventListener("click", () => selectValue(option.value, option.text))
      dropdown.append(item)
    })
  }

  function render() {
    renderControl()
    renderDropdown()
  }

  control.addEventListener("click", () => {
    search.focus()
    openDropdown()
  })

  search.addEventListener("focus", openDropdown)
  search.addEventListener("input", () => {
    renderDropdown()
    openDropdown()
  })

  search.addEventListener("keydown", event => {
    if (event.key === "Backspace" && search.value === "" && selected.size > 0) {
      const lastValue = Array.from(selected).at(-1)
      selected.delete(lastValue)
      syncSelected(select, selected)
      render()
    }

    if (event.key === "Escape") {
      closeDropdown()
    }

    // In a creatable select, Enter adds what was typed instead of submitting the form.
    if (event.key === "Enter" && creatable(select) && search.value.trim() !== "") {
      event.preventDefault()
      enterValue()
    }
  })

  function enterValue() {
    const value = newValue(select, search.value)
    if (value) return selectValue(value, search.value.trim())

    const [match] = availableOptions(select, selected, search.value)
    if (match) selectValue(match.value, match.text)
  }

  select.addEventListener("mangalixir:select-values", event => {
    const values = Array.isArray(event.detail?.values) ? event.detail.values : []

    if (event.detail?.replace) selected.clear()

    values.forEach(({value, label}) => {
      if (!value) return

      addOption(select, value, label || value)
      selected.add(value)
    })

    syncSelected(select, selected)
    render()
  })

  document.addEventListener("click", event => {
    if (!root.contains(event.target)) {
      closeDropdown()
    }
  })

  render()
}

export function initSearchableMultiselects(root = document) {
  root.querySelectorAll(SELECTOR).forEach(initSelect)
}
