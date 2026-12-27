const SELECTOR = "[data-manga-search-autocomplete]"

const classes = {
  option:
    "flex w-full items-center justify-between gap-3 rounded-button px-3 py-2.5 text-left text-[0.9375rem] text-fg transition-colors hover:bg-surface-3 focus:bg-surface-3 focus:outline-none",
  value: "min-w-0 truncate font-medium",
  kind: "shrink-0 rounded-md bg-surface px-2 py-0.5 text-xs font-medium text-fg-soft",
  empty: "px-3 py-2.5 text-[0.9375rem] text-fg-soft",
}

const normalize = value => value.trim().toLowerCase()

const fetchSuggestions = async url => {
  try {
    const response = await fetch(url)

    return response.ok ? await response.json() : []
  } catch (_error) {
    return []
  }
}

const tokenRange = input => {
  const cursor = input.selectionStart || input.value.length
  const before = input.value.slice(0, cursor)
  const after = input.value.slice(cursor)
  const tokenStart = before.search(/\S+$/u)
  const nextSpace = after.search(/\s/u)

  return {
    start: tokenStart === -1 ? cursor : tokenStart,
    end: nextSpace === -1 ? input.value.length : cursor + nextSpace,
  }
}

const currentToken = input => {
  const range = tokenRange(input)

  return input.value.slice(range.start, range.end).trim()
}

const matchingSuggestions = (suggestions, query) => {
  const normalizedQuery = normalize(query)

  if (normalizedQuery === "") return suggestions.slice(0, 8)

  return suggestions
    .filter(suggestion => {
      const value = normalize(suggestion.value || "")
      const label = normalize(suggestion.label || "")
      const kind = normalize(suggestion.kind || "")

      return value.includes(normalizedQuery) || label.includes(normalizedQuery) || kind.includes(normalizedQuery)
    })
    .slice(0, 8)
}

const showDropdown = (dropdown, input) => {
  dropdown.hidden = false
  input.setAttribute("aria-expanded", "true")
}

const hideDropdown = (dropdown, input) => {
  dropdown.hidden = true
  input.setAttribute("aria-expanded", "false")
}

const applySuggestion = (input, suggestion) => {
  const range = tokenRange(input)
  const before = input.value.slice(0, range.start)
  const after = input.value.slice(range.end)
  const prefix = before === "" || /\s$/u.test(before) ? before : `${before} `
  const suffix = after === "" ? " " : after.replace(/^\s*/u, " ")
  const value = suggestion.value || ""

  input.value = `${prefix}${value}${suffix}`

  const cursor = `${prefix}${value} `.length
  input.focus()
  input.setSelectionRange(cursor, cursor)
  input.dispatchEvent(new Event("input", {bubbles: true}))
  input.dispatchEvent(new Event("change", {bubbles: true}))
}

const makeOption = (input, dropdown, suggestion) => {
  const option = document.createElement("button")
  option.type = "button"
  option.className = classes.option
  option.setAttribute("role", "option")

  const value = document.createElement("span")
  value.className = classes.value
  value.textContent = suggestion.label || suggestion.value

  const kind = document.createElement("span")
  kind.className = classes.kind
  kind.textContent = suggestion.kind

  option.append(value, kind)
  option.addEventListener("mousedown", event => event.preventDefault())
  option.addEventListener("click", () => {
    applySuggestion(input, suggestion)
    hideDropdown(dropdown, input)
  })

  return option
}

const renderDropdown = (input, dropdown, suggestions) => {
  dropdown.replaceChildren()
  const matches = matchingSuggestions(suggestions, currentToken(input))

  if (matches.length === 0) {
    const empty = document.createElement("p")
    empty.className = classes.empty
    empty.textContent = dropdown.closest("[data-manga-search-autocomplete]").dataset.emptyLabel
    dropdown.append(empty)
    return
  }

  matches.forEach(suggestion => dropdown.append(makeOption(input, dropdown, suggestion)))
}

const initAutocomplete = root => {
  if (root.dataset.mangaSearchAutocompleteReady === "true") return

  const input = root.querySelector("[data-manga-search-input]")
  const dropdown = root.querySelector("[data-manga-search-options]")

  if (!input || !dropdown) return

  let suggestions = []
  let requested = false

  root.dataset.mangaSearchAutocompleteReady = "true"
  input.setAttribute("role", "combobox")
  input.setAttribute("aria-haspopup", "listbox")
  input.setAttribute("aria-expanded", "false")

  const load = async () => {
    requested = true
    suggestions = await fetchSuggestions(root.dataset.suggestionsUrl)
    if (document.activeElement === input) open()
  }

  const open = () => {
    if (!requested) return load()
    if (suggestions.length === 0) return

    renderDropdown(input, dropdown, suggestions)
    showDropdown(dropdown, input)
  }

  input.addEventListener("focus", open)
  input.addEventListener("input", open)
  input.addEventListener("click", open)
  input.addEventListener("keydown", event => {
    if (event.key === "Escape") hideDropdown(dropdown, input)
  })

  document.addEventListener("mousedown", event => {
    if (!root.contains(event.target)) hideDropdown(dropdown, input)
  })
}

export const initMangaSearchAutocomplete = () => {
  document.querySelectorAll(SELECTOR).forEach(initAutocomplete)
}
