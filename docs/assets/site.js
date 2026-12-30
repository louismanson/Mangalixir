// Mangalixir landing, v2. No dependencies.
// Every block returns early when its markup is missing.

const $ = (selector, root = document) => root.querySelector(selector)
const $$ = (selector, root = document) => [...root.querySelectorAll(selector)]
const clamp = (value, min, max) => Math.min(max, Math.max(min, value))
const escapeHtml = text => text.replace(/[&<>"]/g, char => ({"&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;"})[char])
const reducedMotion = window.matchMedia("(prefers-reduced-motion: reduce)").matches

// ---------- Sample library (invented titles, drawn covers) ----------

const SERIES = [
  {title: "Kaze no Tabi", jp: "風の旅", cv: "", author: "Sample Author", status: "Ongoing", chapters: 4},
  {title: "Tsuki no Niwa", jp: "月の庭", cv: "cv-2", author: "Another Author", status: "Completed", chapters: 10},
  {title: "Tetsu no Machi", jp: "鉄の街", cv: "cv-3", author: "Third Author", status: "Ongoing", chapters: 2},
  {title: "Yukiguni", jp: "雪国", cv: "cv-4", author: "Sample Author", status: "Ongoing", chapters: 4},
]

const MANGAS = [
  {type: "manga", title: "Akari no Kaidan", jp: "灯りの階段", cv: "cv-8", artist: "fourth artist", circle: "", tags: ["fantasy"], series: "", characters: [], language: "japanese", pages: 190},
  {type: "doujinshi", title: "Umi no Koe", jp: "海の声", cv: "cv-5", artist: "sample artist", circle: "paper moon", tags: ["comedy", "slice_of_life"], series: "Kaze no Tabi", characters: ["sample hero"], language: "english", pages: 24},
  {type: "manhwa", title: "Angae Suriso", jp: "안개", lang: "ko", cv: "cv-7", artist: "fifth artist", circle: "", tags: ["drama", "fantasy"], series: "", characters: [], language: "korean", pages: 64},
  {type: "doujinshi", title: "Natsu no Owari", jp: "夏の終わり", cv: "cv-6", artist: "sample artist", circle: "paper moon", tags: ["drama"], series: "Kaze no Tabi", characters: ["sample hero", "sample rival"], language: "spanish", pages: 32},
  {type: "manhua", title: "Zhihe Mache", jp: "纸鹤马车", lang: "zh-Hans", cv: "cv-9", artist: "sixth artist", circle: "", tags: ["adventure"], series: "", characters: [], language: "chinese", pages: 52},
  {type: "comic", title: "Tin Cartographer", jp: "TIN MAP", lang: "en", cv: "cv-4", artist: "seventh artist", circle: "", tags: ["adventure"], series: "", characters: [], language: "english", pages: 28},
  {type: "doujinshi", title: "Hoshi no Mise", jp: "星の店", cv: "cv-2", artist: "second artist", circle: "demo circle", tags: ["fantasy", "comedy"], series: "Tsuki no Niwa", characters: ["sample rival"], language: "english", pages: 18},
  {type: "ebook", title: "Slow Comet Notes", jp: "COMET", lang: "en", cv: "cv-2", artist: "eighth artist", circle: "", tags: ["slice_of_life"], series: "", characters: [], language: "english", pages: 212},
  {type: "doujinshi", title: "Ame no Hi", jp: "雨の日", cv: "", artist: "second artist", circle: "demo circle", tags: ["slice_of_life"], series: "Tetsu no Machi", characters: ["sample hero"], language: "korean", pages: 20},
  {type: "gallery", title: "Rooftop Lantern Studies", jp: "LANTERN", lang: "en", cv: "cv-7", artist: "ninth artist", circle: "", tags: ["fantasy"], series: "", characters: [], language: "english", pages: 36},
  {type: "doujinshi", title: "Kumo no Ue", jp: "雲の上", cv: "cv-4", artist: "third artist", circle: "ink works", tags: ["adventure", "fantasy"], series: "Tetsu no Machi", characters: ["sample mentor"], language: "english", pages: 48},
  {type: "doujinshi", title: "Garasu Kakashi", jp: "硝子案山子", cv: "cv-6", artist: "third artist", circle: "ink works", tags: ["drama", "adventure"], series: "Tetsu no Machi", characters: ["sample mentor"], language: "spanish", pages: 26},
  {type: "doujinshi", title: "Yoru no Eki", jp: "夜の駅", cv: "cv-5", artist: "sample artist", circle: "paper moon", tags: ["comedy"], series: "Yukiguni", characters: ["sample rival"], language: "english", pages: 16},
]

const FACETS = {
  artists: {label: "Artists", one: "Artist", values: manga => [manga.artist], route: "/artists"},
  circles: {label: "Circles", one: "Circle", values: manga => [manga.circle].filter(Boolean), route: "/circles"},
  tags: {label: "Tags", one: "Tag", values: manga => manga.tags, route: "/tags"},
  characters: {label: "Characters", one: "Character", values: manga => manga.characters, route: "/characters"},
  languages: {label: "Languages", one: "Language", values: manga => [manga.language], route: "/languages"},
  types: {label: "Types", one: "Type", values: manga => [manga.type], route: "/types"},
}

const plural = (count, one, many) => `${count} ${count === 1 ? one : many}`
const capitalize = text => text[0].toUpperCase() + text.slice(1)
const PARODIES = MANGAS.filter(manga => manga.type === "doujinshi")
const parodiesOf = series => PARODIES.filter(manga => manga.series === series.title).length

const facetCounts = kind => {
  const counts = new Map()
  MANGAS.forEach(manga => FACETS[kind].values(manga).forEach(value => counts.set(value, (counts.get(value) || 0) + 1)))
  return [...counts].sort((a, b) => b[1] - a[1] || a[0].localeCompare(b[0]))
}

const seriesCard = (series, index) => `
  <article class="app-card" style="--i:${index}">
    <span class="cv ${series.cv}"><i lang="ja">${series.jp}</i>
      <span class="bdg bdg-kind">Series</span>
      <span class="bdg bdg-count">${plural(series.chapters, "chapter", "chapters")}</span>
      <span class="bdg-num" title="${plural(parodiesOf(series), "parody", "parodies")}">${parodiesOf(series)}</span>
    </span>
    <p class="app-card-title">${series.title}</p>
    <p class="app-card-meta">${series.author} · ${series.status}</p>
  </article>`

const mangaCard = (manga, index) => `
  <article class="app-card" style="--i:${index}">
    <span class="cv ${manga.cv}"><i lang="${manga.lang || "ja"}">${manga.jp}</i>
      <span class="bdg ${manga.type === "doujinshi" ? "bdg-kind" : "bdg-type"}">${capitalize(manga.type)}</span>
      <span class="bdg bdg-count">${manga.pages} pages</span>
    </span>
    <p class="app-card-title">${manga.title}</p>
    <p class="app-card-meta">${[manga.artist, manga.circle].filter(Boolean).join(" · ")}</p>
  </article>`

// ---------- Library mockup ----------

const initApp = () => {
  const app = $("[data-app]")
  if (!app) return

  const body = $("[data-body]", app)
  const search = $("[data-search]", app)
  const toast = $("[data-toast]", app)
  const moreButton = $("[data-more]", app)
  const menu = $("#app-menu", app)
  const state = {view: "library", value: null, query: ""}

  const grid = cards => `<div class="app-grid">${cards.join("")}</div>`
  const head = (title, sub, action = "") => `<div class="app-head"><div><p class="app-h1">${title}</p><p class="app-sub">${sub}</p></div>${action}</div>`
  const empty = (title, text) => `<p class="app-empty"><b>${title}</b>${text}</p>`

  const views = {
    library: () =>
      head("Library", `${plural(MANGAS.length, "manga", "mangas")} · ${SERIES.length} series`) +
      `<div class="app-row"><p class="app-h2">Series</p><button type="button" class="app-link" data-view="series">View all</button></div>` +
      grid(SERIES.map(seriesCard)) +
      `<div class="app-row"><p class="app-h2">All mangas</p></div>` +
      grid(MANGAS.map((manga, index) => mangaCard(manga, index + SERIES.length))),

    series: () => head("Series", `${SERIES.length} series`) + grid(SERIES.map(seriesCard)),

    parodies: () => head("Parodies", `${PARODIES.length} doujinshi`) + grid(PARODIES.map(mangaCard)),
  }

  const facetView = kind => {
    const facet = FACETS[kind]

    if (state.value) {
      const matches = MANGAS.filter(manga => facet.values(manga).includes(state.value))
      const back = `<button type="button" class="app-link" data-view="${kind}">All ${facet.label.toLowerCase()}</button>`
      return head(state.value, `${facet.one} · ${plural(matches.length, "manga", "mangas")}`, back) + grid(matches.map(mangaCard))
    }

    const chips = facetCounts(kind).map(
      ([value, count], index) => `<button type="button" class="app-chip" style="--i:${index}" data-value="${escapeHtml(value)}">${escapeHtml(value)}<b>${count}</b></button>`,
    )
    return head(facet.label, `${chips.length} in this library`) + `<div class="app-chips">${chips.join("")}</div>`
  }

  const searchView = () => {
    const query = state.query.toLowerCase()
    const hit = fields => fields.some(field => field.toLowerCase().includes(query))
    const series = SERIES.filter(item => hit([item.title, item.author]))
    const mangas = MANGAS.filter(item => hit([item.title, item.type, item.artist, item.circle, item.series, ...item.tags]))
    const total = series.length + mangas.length
    const title = `Results for “${escapeHtml(state.query)}”`

    if (!total) return head(title, "0 mangas") + empty("No mangas match your search", "Try another title, artist, circle or tag.")

    return (
      head(title, plural(total, "result", "results")) +
      grid([...series.map(seriesCard), ...mangas.map((manga, index) => mangaCard(manga, index + series.length))])
    )
  }

  const render = () => {
    body.innerHTML = state.query ? searchView() : views[state.view] ? views[state.view]() : facetView(state.view)
    body.scrollTop = 0

    $$(".app-tabs > [data-view]", app).forEach(tab => tab.setAttribute("aria-pressed", String(!state.query && tab.dataset.view === state.view)))
    moreButton.setAttribute("aria-pressed", String(!state.query && $$("[data-view]", menu).some(item => item.dataset.view === state.view)))
  }

  const closeMenu = () => {
    menu.hidden = true
    moreButton.setAttribute("aria-expanded", "false")
  }

  app.addEventListener("click", event => {
    const viewButton = event.target.closest("[data-view]")
    const chip = event.target.closest("[data-value]")

    if (viewButton) {
      Object.assign(state, {view: viewButton.dataset.view, value: null, query: ""})
      search.value = ""
      closeMenu()
      render()
    } else if (chip) {
      state.value = chip.dataset.value
      render()
    }
  })

  moreButton.addEventListener("click", event => {
    event.stopPropagation()
    menu.hidden = !menu.hidden
    moreButton.setAttribute("aria-expanded", String(!menu.hidden))
  })

  document.addEventListener("click", event => {
    if (!menu.hidden && !menu.contains(event.target)) closeMenu()
  })

  app.addEventListener("keydown", event => {
    if (event.key === "Escape" && !menu.hidden) {
      closeMenu()
      moreButton.focus()
    }
  })

  search.addEventListener("input", () => {
    state.query = search.value.trim()
    render()
  })

  let toastTimer
  $("[data-admin]", app).addEventListener("click", () => {
    toast.textContent = "Admin needs an admin account. It holds import, library scan and settings."
    toast.classList.add("show")
    clearTimeout(toastTimer)
    toastTimer = setTimeout(() => toast.classList.remove("show"), 3200)
  })

  render()
}

// ---------- Scroll: --scroll-y and the frame tilt ----------

const initScroll = () => {
  const root = document.documentElement
  const frame = $("[data-frame]")

  // Scroll events already fire once per frame, so this runs without a rAF queue.
  const update = () => {
    root.style.setProperty("--scroll-y", String(Math.round(window.scrollY)))

    if (frame && !reducedMotion) {
      const top = frame.getBoundingClientRect().top
      const viewport = window.innerHeight
      frame.style.setProperty("--tilt", clamp((top - viewport * 0.14) / (viewport * 0.5), 0, 1).toFixed(3))
    }
  }

  window.addEventListener("scroll", update, {passive: true})
  window.addEventListener("resize", update)
  update()
}

// ---------- In-view observers ----------

const onView = (elements, options, callback) => {
  if (!elements.length) return

  if (!("IntersectionObserver" in window)) {
    elements.forEach(element => callback(element, true))
    return
  }

  const observer = new IntersectionObserver(entries => entries.forEach(entry => callback(entry.target, entry.isIntersecting, observer)), options)
  elements.forEach(element => observer.observe(element))
}

const initReveal = () => {
  onView($$("[data-rise]"), {rootMargin: "0px 0px -8% 0px", threshold: 0.05}, (element, visible, observer) => {
    if (!visible) return
    element.classList.add("in")
    observer?.unobserve(element)
  })

  onView($$("[data-flow]"), {threshold: 0.12}, (element, visible, observer) => {
    if (!visible) return
    element.classList.add("lit")
    observer?.unobserve(element)
  })

  onView($$("[data-live]"), {threshold: 0.2}, (element, visible) => element.classList.toggle("live", visible))
}

const initNavSpy = () => {
  const links = $$(".nav-links a")
  const targets = links.map(link => $(link.getAttribute("href"))).filter(Boolean)

  onView(targets, {rootMargin: "-40% 0px -55% 0px"}, (element, visible) => {
    if (!visible) return
    links.forEach(link => {
      link.getAttribute("href") === `#${element.id}` ? link.setAttribute("aria-current", "true") : link.removeAttribute("aria-current")
    })
  })
}

// ---------- Reader simulator ----------

const PAGE_COUNT = 12
const initReader = () => {
  const reader = $("[data-rd]")
  if (!reader) return

  const card = reader.closest(".cell")
  const stage = $("[data-rd-stage]", reader)
  const count = $("[data-rd-count]", reader)
  const rule = $("[data-rd-rule]", reader)
  const next = $("[data-rd-next]", reader)
  const prev = $("[data-rd-prev]", reader)
  const dirButtons = $$("button[data-dir]", card)
  const modeButtons = $$("[data-mode]", card).filter(button => button.tagName === "BUTTON")
  let page = 1
  let mode = "single"
  let dir = "rtl"

  const pageHtml = number => `<div class="pg" data-layout="${number % 3}" role="img" aria-label="Sample page ${number}"><span></span><span></span><span></span><span></span><span></span></div>`

  const ticks = Array.from({length: PAGE_COUNT}, (_unused, index) => {
    const tick = document.createElement("button")
    tick.type = "button"
    tick.setAttribute("aria-label", `Page ${index + 1}`)
    tick.addEventListener("click", () => goTo(index + 1))
    rule.append(tick)
    return tick
  })

  const step = () => (mode === "spread" ? 2 : 1)
  const shown = () => (mode === "spread" ? [page, page + 1].filter(number => number <= PAGE_COUNT) : [page])

  const render = () => {
    reader.dataset.mode = mode
    reader.dataset.dir = dir
    dirButtons.forEach(button => button.setAttribute("aria-pressed", String(button.dataset.dir === dir)))
    next.setAttribute("aria-keyshortcuts", dir === "rtl" ? "ArrowLeft" : "ArrowRight")
    prev.setAttribute("aria-keyshortcuts", dir === "rtl" ? "ArrowRight" : "ArrowLeft")
    modeButtons.forEach(button => button.setAttribute("aria-pressed", String(button.dataset.mode === mode)))

    const pages = shown()
    stage.innerHTML = pages.map(pageHtml).join("")
    count.textContent = pages.length > 1 ? `Pages ${pages[0]}-${pages[1]} of ${PAGE_COUNT}` : `Page ${page} of ${PAGE_COUNT}`
    next.disabled = pages[pages.length - 1] >= PAGE_COUNT
    prev.disabled = page <= 1
    ticks.forEach((tick, index) => {
      tick.classList.toggle("read", index + 1 < page)
      tick.classList.toggle("now", pages.includes(index + 1))
    })
  }

  const goTo = target => {
    const aligned = mode === "spread" ? target - ((target - 1) % 2) : target
    const clamped = clamp(aligned, 1, PAGE_COUNT)
    if (clamped === page) return
    page = clamped
    render()
  }

  modeButtons.forEach(button =>
    button.addEventListener("click", () => {
      mode = button.dataset.mode
      if (mode === "spread") page -= (page - 1) % 2
      render()
    }),
  )

  dirButtons.forEach(button =>
    button.addEventListener("click", () => {
      dir = button.dataset.dir
      render()
    }),
  )

  next.addEventListener("click", () => goTo(page + step()))
  prev.addEventListener("click", () => goTo(page - step()))
  stage.addEventListener("click", event => {
    if (event.target.closest(".pg")) goTo(page + step())
  })

  // Arrow keys only while the pointer or the focus is on the card.
  let engaged = false
  card.addEventListener("pointerenter", () => (engaged = true))
  card.addEventListener("pointerleave", () => (engaged = false))

  window.addEventListener("keydown", event => {
    if (!engaged && !card.contains(document.activeElement)) return
    if (event.metaKey || event.ctrlKey || event.altKey || event.shiftKey) return

    const forward = dir === "rtl" ? "ArrowLeft" : "ArrowRight"
    const backward = dir === "rtl" ? "ArrowRight" : "ArrowLeft"
    const direction = {[forward]: 1, [backward]: -1}[event.key]
    if (!direction) return
    event.preventDefault()
    goTo(page + direction * step())
  })

  render()
}

// ---------- Auto-indexing card: a looping sample scan ----------

const SCAN_STEPS = [
  ["Kaze no Tabi/", "series", null],
  ["Kaze no Tabi/Chapter 1.cbz", "new", "new"],
  ["Kaze no Tabi/Chapter 2.cbz", "new", "new"],
  ["Kaze no Tabi/cover.jpg", "series", null],
  ["[sample artist] Umi no Koe (1042)/", "new", "new"],
  ["Tsuki no Niwa.pdf", "updated", "updated"],
  ["archive/Yoru no Eki.zip", "moved", "moved"],
  ["Tetsu no Machi/Chapter 2.cbz", "new", "new"],
  ["[third artist] Kumo no Ue/", "updated", "updated"],
]

const initScan = () => {
  const card = $("[data-scan]")
  if (!card) return

  const log = $("[data-scan-log]", card)
  const stateLabel = $("[data-scan-state]", card)
  const bar = $("[data-scan-bar]", card)
  const counters = Object.fromEntries($$("[data-scan-n]", card).map(element => [element.dataset.scanN, element]))
  let timer
  let index = 0
  let counts

  const reset = () => {
    index = 0
    counts = {found: 0, new: 0, updated: 0, moved: 0}
    log.innerHTML = ""
    Object.entries(counts).forEach(([name, value]) => (counters[name].textContent = value))
    bar.style.transform = "scaleX(0)"
    stateLabel.dataset.state = "run"
    stateLabel.textContent = "Scanning /library"
  }

  const tick = () => {
    if (index >= SCAN_STEPS.length) {
      stateLabel.dataset.state = "done"
      stateLabel.textContent = "Scan complete"
      timer = setTimeout(() => {
        reset()
        tick()
      }, 2600)
      return
    }

    const [path, label, counter] = SCAN_STEPS[index]
    const row = document.createElement("li")
    row.innerHTML = `<span>${escapeHtml(path)}</span><em class="${label}">${label}</em>`
    log.append(row)
    while (log.children.length > 5) log.firstElementChild.remove()

    counts.found += 1
    if (counter) counts[counter] += 1
    Object.entries(counts).forEach(([name, value]) => (counters[name].textContent = value))
    index += 1
    bar.style.transform = `scaleX(${index / SCAN_STEPS.length})`
    timer = setTimeout(tick, 620)
  }

  reset()

  if (reducedMotion) {
    // Show the finished scan instead of looping.
    SCAN_STEPS.slice(-5).forEach(([path, label]) => log.insertAdjacentHTML("beforeend", `<li><span>${escapeHtml(path)}</span><em class="${label}">${label}</em></li>`))
    Object.entries({found: 9, new: 4, updated: 2, moved: 1}).forEach(([name, value]) => (counters[name].textContent = value))
    bar.style.transform = "scaleX(1)"
    stateLabel.dataset.state = "done"
    stateLabel.textContent = "Scan complete"
    return
  }

  onView([card], {threshold: 0.25}, (_element, visible) => {
    clearTimeout(timer)
    if (visible) tick()
  })
}

// ---------- Terminal: highlight, tabs, copy ----------

const highlightYaml = line => {
  if (/^\s*#/.test(line)) return `<span class="tk-c">${escapeHtml(line)}</span>`

  const match = line.match(/^(\s*(?:- )?)([\w.-]+)(:)(\s*)(.*)$/)
  if (!match) return escapeHtml(line).replace(/^(\s*- )(.*)$/, (_all, dash, value) => `${dash}<span class="tk-s">${value}</span>`)

  const [, indent, key, colon, gap, value] = match
  const kind = /^\d+s?$/.test(value) ? "tk-n" : /^(true|false|unless-stopped|service_healthy)$/.test(value) ? "tk-v" : "tk-s"
  return `${indent}<span class="tk-k">${escapeHtml(key)}</span>${colon}${gap}${value ? `<span class="${kind}">${escapeHtml(value)}</span>` : ""}`
}

const highlightShell = line => {
  if (/^\s*#/.test(line)) return `<span class="tk-c">${escapeHtml(line)}</span>`

  return escapeHtml(line)
    .replace(/(^|\s)(--?[a-z][\w-]*)/g, (_all, space, flag) => `${space}<span class="tk-k">${flag}</span>`)
    .replace(/\b([A-Z_]{3,})=(\S+)/g, (_all, name, value) => `<span class="tk-n">${name}</span>=<span class="tk-s">${value}</span>`)
    .replace(/^(docker run)/, '<span class="tk-v">$1</span>')
}

// A blank line takes the smaller indent of its neighbors, so the guides run through it like in VS Code.
const indentOf = (lines, index) => {
  if (lines[index].trim()) return lines[index].search(/\S/)
  const near = [lines.slice(0, index).findLast(line => line.trim()), lines.slice(index).find(line => line.trim())]
  return Math.min(...near.map(line => (line ? line.search(/\S/) : 0)))
}

const editorLine = (line, index, lines) =>
  `<span class="line"><span class="guides">${"<i></i>".repeat(indentOf(lines, index) / 2)}</span>${highlightYaml(line)}\n</span>`

const shellLine = (line, index, lines) =>
  `<span class="cmd${line.startsWith("docker") ? " prompt" : ""}">${highlightShell(line)}${index < lines.length - 1 ? "\n" : ""}</span>`

const initTerminal = () => {
  const term = $("[data-term]")
  if (!term) return

  $$("pre[data-lang]", term).forEach(pre => {
    const code = $("code", pre)
    const paint = pre.dataset.lang === "yaml" ? editorLine : shellLine
    code.dataset.raw = code.textContent
    code.innerHTML = code.textContent.split("\n").map(paint).join("")
  })

  const tabs = $$("[data-tab]", term)

  const select = tab => {
    tabs.forEach(other => {
      const selected = other === tab
      other.setAttribute("aria-selected", String(selected))
      other.tabIndex = selected ? 0 : -1
      document.getElementById(other.dataset.tab).hidden = !selected
    })
    // On a phone the tabs scroll sideways; this keeps the open one in sight.
    tab.parentElement.scrollLeft = tab.offsetLeft - tab.parentElement.offsetLeft
  }

  tabs.forEach((tab, index) => {
    tab.tabIndex = tab.getAttribute("aria-selected") === "true" ? 0 : -1
    tab.addEventListener("click", () => select(tab))
    tab.addEventListener("keydown", event => {
      const direction = {ArrowRight: 1, ArrowLeft: -1}[event.key]
      if (!direction) return
      event.preventDefault()
      const target = tabs[(index + direction + tabs.length) % tabs.length]
      select(target)
      target.focus()
    })
  })

  // The buttons of the editions section open their compose file.
  $$("[data-open-tab]").forEach(link =>
    link.addEventListener("click", () => select(tabs.find(tab => tab.dataset.tab === link.dataset.openTab))),
  )

  const button = $("[data-copy]", term)
  const label = $("[data-copy-label]", term)
  let timer

  const flash = (state, text) => {
    button.dataset.state = state
    label.textContent = text
    clearTimeout(timer)
    timer = setTimeout(() => {
      delete button.dataset.state
      label.textContent = "Copy"
    }, 1800)
  }

  button.addEventListener("click", async () => {
    const code = $("pre:not([hidden]) code", term)

    try {
      await copyText(code.dataset.raw.trim() + "\n")
      flash("done", "Copied")
    } catch (_error) {
      flash("error", "Select and copy by hand")
    }
  })
}

const copyText = async text => {
  if (navigator.clipboard && window.isSecureContext) {
    try {
      return await navigator.clipboard.writeText(text)
    } catch (_error) {
      // Falls through to the selection-based copy below.
    }
  }

  const area = document.createElement("textarea")
  area.value = text
  area.setAttribute("readonly", "")
  area.style.cssText = "position:fixed;top:0;left:0;opacity:0"
  document.body.append(area)
  area.select()
  const copied = document.execCommand("copy")
  area.remove()
  if (!copied) throw new Error("copy failed")
}

// Halfway through "doujinshi" the logo breaks up like a damaged video feed: bands of it jump
// sideways, the colour channels part, and the other logo shows in the bands before it takes over.
// Each frame is [milliseconds, logo, torn bands, channel split].
const TEARS = [
  [60, 0, 4, 0], [70, 0, 9, 1], [60, 1, 9, 1], [50, 1, 5, 0], [140, 1, 0, 0],
  [60, 1, 7, 1], [130, 1, 0, 0], [60, 1, 7, 0], [50, 0, 9, 1], [40, 0, 4, 0],
]

const initMark = mark => {
  const logos = $$("img", mark)
  const screen = mark.appendChild(document.createElement("canvas"))
  const between = (from, to) => Math.round(from + Math.random() * (to - from))

  const layer = (width, height, draw) => {
    const canvas = Object.assign(document.createElement("canvas"), {width, height})
    draw(canvas.getContext("2d"))
    return canvas
  }

  const drawFrame = ([_ms, logo, bands, split]) => {
    const size = Math.round(mark.clientHeight * window.devicePixelRatio)
    const width = Math.round(size * 1.5)
    const pictures = logos.map(img => layer(width, size, ctx => ctx.drawImage(img, size / 4, 0, size, size)))

    const torn = layer(width, size, ctx => {
      ctx.drawImage(pictures[logo], 0, 0)
      if (!bands) return
      for (let band = 0; band < bands; band++) {
        const [y, height] = [between(0, size * 0.95), between(size * 0.02, size * 0.15)]
        const source = pictures[Math.random() < 0.4 ? 1 - logo : logo]
        ctx.clearRect(0, y, width, height)
        ctx.drawImage(source, 0, y, width, height, between(-size * 0.2, size * 0.2), y, width, height)
      }
      // a loose block that lands in the wrong place, and the thin line of a lost scan
      const [blockWidth, blockHeight] = [between(size * 0.15, size * 0.35), between(size * 0.03, size * 0.08)]
      ctx.drawImage(pictures[logo], width / 2, between(size * 0.3, size * 0.8), blockWidth, blockHeight,
        between(0, width - blockWidth), between(size * 0.1, size * 0.9), blockWidth, blockHeight)
      ctx.fillStyle = "rgb(255 255 255 / 0.5)"
      ctx.fillRect(0, between(0, size), width, window.devicePixelRatio)
    })

    Object.assign(screen, {width, height: size})
    const ctx = screen.getContext("2d")
    if (!split) return ctx.drawImage(torn, 0, 0)

    ctx.globalCompositeOperation = "lighter"
    const drift = between(size * 0.03, size * 0.07)
    const channels = ["red", "lime", "blue"]
    channels.forEach((channel, index) => ctx.drawImage(layer(width, size, one => {
      one.drawImage(torn, 0, 0)
      one.globalCompositeOperation = "multiply"
      one.fillStyle = channel
      one.fillRect(0, 0, width, size)
      one.globalCompositeOperation = "destination-in"
      one.drawImage(torn, 0, 0)
    }), (index - 1) * drift, 0))
  }

  const play = ([frame, ...rest]) => {
    if (!frame) return mark.classList.remove("tearing")
    drawFrame(frame)
    setTimeout(play, frame[0], rest)
  }

  return () => {
    mark.classList.add("tearing")
    play(TEARS)
  }
}

// Hero headline: one word of the list at a time. A short glitch hides the
// change: the word swaps halfway through it.
const initSwap = () => {
  const slot = $("[data-swap]")
  if (!slot) return

  const words = slot.dataset.swap.split(" ")
  const word = $(".swap-word", slot)
  let index = 0

  // The slot is as wide as the longest word, so the headline and the logo beside it stay put while words change
  const fitLongest = () => {
    const current = word.textContent
    const size = parseFloat(getComputedStyle(slot).fontSize)
    slot.style.minWidth = ""
    const widest = Math.max(...words.map(text => (word.textContent = text, word.getBoundingClientRect().width)))
    word.textContent = current
    slot.style.minWidth = `${widest / size}em`
  }
  fitLongest()
  document.fonts && document.fonts.ready.then(fitLongest)
  let onScreen = true
  let held = false

  const show = text => {
    word.textContent = text
    slot.dataset.text = text
  }

  const tearMark = initMark($("[data-mark]"))

  const advance = () => {
    if (document.hidden || held || !onScreen) return

    index = (index + 1) % words.length
    const next = words[index]
    if (reducedMotion) return show(next)

    slot.dataset.text = word.textContent
    slot.classList.add("glitching")
    setTimeout(() => {
      const from = slot.getBoundingClientRect().width
      show(next)
      slot.animate([{width: `${from}px`}, {width: `${slot.getBoundingClientRect().width}px`}], {duration: 180, easing: "steps(3, end)"})
      if (next === "doujinshi") setTimeout(tearMark, 1000)
    }, 250)
    setTimeout(() => slot.classList.remove("glitching"), 560)
  }

  onView([slot], {threshold: 0}, (_element, visible) => { onScreen = visible })
  slot.addEventListener("pointerenter", () => { held = true })
  slot.addEventListener("pointerleave", () => { held = false })
  setInterval(advance, 2700)
}

initSwap()
initApp()
initScroll()
initReveal()
initNavSpy()
initReader()
initScan()
initTerminal()

