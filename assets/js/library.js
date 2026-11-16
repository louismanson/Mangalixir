const HISTORY_KEY = "mangalixir:reading"
const HISTORY_LIMIT = 20

const readHistory = () => {
  try {
    const entries = JSON.parse(window.localStorage.getItem(HISTORY_KEY) || "[]")
    return Array.isArray(entries) ? entries : []
  } catch (_error) {
    return []
  }
}

const writeHistory = entries => {
  try {
    window.localStorage.setItem(HISTORY_KEY, JSON.stringify(entries.slice(0, HISTORY_LIMIT)))
  } catch (_error) {
    // Private mode or storage full: reading still works, history is skipped.
  }
}

export function initReveal() {
  const elements = Array.from(document.querySelectorAll("[data-reveal]"))
  if (elements.length === 0) return

  const show = element => element.classList.add("is-in")

  if (!("IntersectionObserver" in window)) {
    elements.forEach(show)
    return
  }

  const observer = new IntersectionObserver(
    entries => {
      entries.forEach(entry => {
        if (!entry.isIntersecting) return
        show(entry.target)
        observer.unobserve(entry.target)
      })
    },
    {rootMargin: "0px 0px -5% 0px", threshold: 0.05},
  )

  elements.forEach(element => observer.observe(element))
}

export function recordReading() {
  const reader = document.getElementById("manga-reader")
  if (!reader || !reader.dataset.readingId) return

  const {
    readingId,
    readingTitle,
    readingName,
    readingNumber,
    readingCover,
    readingPage,
    readingCount,
    readingUrl,
  } = reader.dataset

  const entry = {
    id: readingId,
    title: readingTitle,
    name: readingName || readingTitle,
    number: readingNumber || null,
    cover: readingCover || null,
    page: Number(readingPage),
    count: Number(readingCount),
    url: readingUrl,
    at: Date.now(),
  }

  writeHistory([entry, ...readHistory().filter(item => item.id !== entry.id)])
}

const continueCard = entry => {
  const card = document.createElement("a")
  card.href = entry.url
  card.className = "card group"

  const cover = document.createElement("span")
  cover.className = "cover"

  if (entry.cover) {
    const image = document.createElement("img")
    image.src = entry.cover
    image.alt = ""
    image.loading = "lazy"
    cover.append(image)
  }

  const progress = document.createElement("span")
  progress.className = "progress"
  const bar = document.createElement("span")
  bar.style.width = `${Math.min(100, Math.round((entry.page / Math.max(entry.count, 1)) * 100))}%`
  progress.append(bar)
  cover.append(progress)

  const text = document.createElement("span")
  text.className = "min-w-0"

  // Only the name is cut short, so the chapter number stays visible
  const title = document.createElement("span")
  title.className = "card-title flex min-w-0 gap-x-[0.3em]"
  title.title = entry.title

  const name = document.createElement("span")
  name.className = "min-w-0 truncate"
  name.textContent = entry.name || entry.title
  title.append(name)

  if (entry.number) {
    const number = document.createElement("span")
    number.className = "tnum shrink-0"
    number.textContent = entry.number
    title.append(number)
  }

  const meta = document.createElement("span")
  meta.className = "card-meta tnum line-clamp-1"
  meta.textContent = `${entry.page} / ${entry.count}`

  text.append(title, meta)
  card.append(cover, text)
  return card
}

export function initContinueReading() {
  const section = document.querySelector("[data-continue-reading]")

  if (section) {
    const list = section.querySelector("[data-continue-reading-list]")
    const entries = readHistory().filter(entry => entry.page < entry.count)

    if (list && entries.length > 0) {
      list.replaceChildren(...entries.map(continueCard))
      section.hidden = false
    }

    section.querySelector("[data-continue-reading-clear]")?.addEventListener("click", () => {
      writeHistory([])
      section.hidden = true
    })
  }

  document.querySelectorAll("[data-continue-button]").forEach(button => {
    const entry = readHistory().find(item => item.id === button.dataset.continueButton)
    if (!entry || entry.page <= 1) return

    button.href = entry.url
    button.textContent = (button.dataset.continueLabel || "Continue").replace("{page}", entry.page)
    button.hidden = false
  })
}

export function initIndexFilter() {
  document.querySelectorAll("[data-filter-input]").forEach(input => {
    const target = document.getElementById(input.dataset.filterInput)
    if (!target) return

    const items = Array.from(target.querySelectorAll("[data-filter-text]"))
    const groups = Array.from(target.querySelectorAll("[data-filter-group]"))
    const empty = document.getElementById(`${input.dataset.filterInput}-no-match`)

    input.addEventListener("input", () => {
      const query = input.value.trim().toLowerCase()
      let visible = 0

      items.forEach(item => {
        const match = query === "" || item.dataset.filterText.includes(query)
        item.hidden = !match
        if (match) visible += 1
      })

      groups.forEach(group => {
        group.hidden = !group.querySelector("[data-filter-text]:not([hidden])")
      })

      if (empty) empty.hidden = visible > 0
    })
  })
}

export function registerServiceWorker() {
  if (!("serviceWorker" in navigator)) return

  window.addEventListener("load", () => {
    navigator.serviceWorker.register("/sw.js").catch(() => {})
  })
}

// Hides failed avatars so the broken-image icon doesn't cover the placeholder.
// Image errors don't bubble, and some fire before this script runs.
export function initAvatars() {
  document.querySelectorAll("img[data-avatar]").forEach(image => {
    if (image.complete && image.naturalWidth === 0) image.hidden = true
  })

  document.addEventListener(
    "error",
    event => {
      if (event.target.matches("img[data-avatar]")) event.target.hidden = true
    },
    true,
  )
}

export function initNavMenus() {
  const menus = Array.from(document.querySelectorAll("details[data-nav-more]"))
  if (menus.length === 0) return

  document.addEventListener("click", event => {
    const closer = event.target.closest("[data-nav-close]")

    menus.forEach(menu => {
      if (menu.open && (!menu.contains(event.target) || menu.contains(closer))) menu.open = false
    })
  })

  document.addEventListener("keydown", event => {
    if (event.key !== "Escape") return

    menus
      .filter(menu => menu.open)
      .forEach(menu => {
        menu.open = false
        menu.querySelector("summary")?.focus()
      })
  })
}
