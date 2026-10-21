const SELECTOR = "select[data-searchable-multiselect]"

const classes = {
  root: "relative",
  control:
    "flex min-h-11 w-full cursor-text flex-wrap items-center gap-1.5 rounded-md border border-zinc-300 bg-white px-2 py-1.5 text-sm text-zinc-950 shadow-sm transition focus-within:border-purple-500 focus-within:ring-2 focus-within:ring-purple-500/20",
  chip:
    "inline-flex max-w-full items-center gap-1 rounded-md bg-purple-50 px-2 py-1 text-xs font-semibold text-purple-700",
  chipText: "truncate",
  chipButton:
    "grid size-4 shrink-0 place-items-center rounded-sm text-purple-700 transition hover:bg-purple-100",
  search:
    "min-h-7 min-w-24 flex-1 border-0 bg-transparent px-1 text-sm text-zinc-950 outline-none placeholder:text-zinc-400 focus:ring-0",
  dropdown:
    "absolute left-0 right-0 z-40 mt-1 max-h-48 overflow-y-auto rounded-md border border-zinc-200 bg-white p-1 shadow-lg",
  option:
    "flex w-full items-center rounded-md px-2 py-2 text-left text-sm text-zinc-700 transition hover:bg-purple-50 hover:text-purple-800",
  empty: "px-2 py-2 text-sm text-zinc-500",
}

function selectedValues(select) {
  return new Set(Array.from(select.selectedOptions, option => option.value))
}

function allOptions(select) {
  return Array.from(select.options).filter(option => option.value)
}

function availableOptions(select, selected, query) {
  const normalizedQuery = query.trim().toLowerCase()

  return allOptions(select).filter(option => {
    if (selected.has(option.value)) {
      return false
    }

    return option.text.toLowerCase().includes(normalizedQuery)
  })
}

function labelFor(select) {
  return select.closest("label")?.querySelector(".label")?.textContent?.trim() || "options"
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
  search.placeholder = `Search ${labelFor(select).toLowerCase()}`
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
      remove.setAttribute("aria-label", `Remove ${option.text}`)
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

  function renderDropdown() {
    dropdown.replaceChildren()
    const matches = availableOptions(select, selected, search.value)

    if (matches.length === 0) {
      const empty = document.createElement("p")
      empty.className = classes.empty
      empty.textContent = "No options"
      dropdown.append(empty)
      return
    }

    matches.forEach(option => {
      const item = makeButton(option.text, classes.option)
      item.setAttribute("role", "option")
      item.addEventListener("mousedown", event => event.preventDefault())
      item.addEventListener("click", () => {
        selected.add(option.value)
        search.value = ""
        syncSelected(select, selected)
        render()
        openDropdown()
        search.focus()
      })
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
  })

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
