/**
 * The reader of light novels: the text size and the place in each section,
 * both kept on the device.
 */
const TEXT_KEY = "mangalixir:novel-text"
const PLACES_KEY = "mangalixir:novel-places"
const PLACES_LIMIT = 50

const MIN_TEXT = 70
const MAX_TEXT = 200
const TEXT_STEP = 10

const BLOCKS = "p, h2, h3, h4, h5, h6, li, blockquote, img, td"

const readStored = (key, fallback) => {
  try {
    return JSON.parse(window.localStorage.getItem(key)) ?? fallback
  } catch (_error) {
    return fallback
  }
}

/**
 * Without storage, as in private mode, reading still works and nothing is
 * remembered.
 */
const store = (key, value) => {
  try {
    window.localStorage.setItem(key, JSON.stringify(value))
  } catch (_error) {
  }
}

const clampText = size => Math.min(MAX_TEXT, Math.max(MIN_TEXT, Number(size) || 100))

const initTextSize = (reader, prose, keepPlace) => {
  const output = reader.querySelector("[data-novel-text-size]")
  const buttons = Array.from(reader.querySelectorAll("[data-novel-text-step]"))
  let size = clampText(readStored(TEXT_KEY, 100))

  const apply = () => {
    prose.style.setProperty("--novel-scale", size / 100)
    if (output) output.textContent = `${size}%`

    buttons.forEach(button => {
      const limit = Number(button.dataset.novelTextStep) < 0 ? MIN_TEXT : MAX_TEXT
      button.disabled = size === limit
    })
  }

  buttons.forEach(button => {
    button.addEventListener("click", () => {
      size = clampText(size + Number(button.dataset.novelTextStep) * TEXT_STEP)
      keepPlace(apply)
      store(TEXT_KEY, size)
    })
  })

  apply()
}

const readPlaces = () => {
  const places = readStored(PLACES_KEY, [])
  return Array.isArray(places) ? places : []
}

const savePlace = place =>
  store(
    PLACES_KEY,
    [place, ...readPlaces().filter(item => item.id !== place.id)].slice(0, PLACES_LIMIT),
  )

/**
 * A place is the first block of text in view, so it survives another text size
 * or screen.
 */
const initPlace = (reader, prose) => {
  const {readingId: id, readingPage: page} = reader.dataset
  const header = reader.querySelector(".navbar")
  const blocks = Array.from(prose.querySelectorAll(BLOCKS))

  const currentBlock = () => {
    const top = header?.getBoundingClientRect().bottom || 0
    return blocks.findIndex(block => block.getBoundingClientRect().bottom > top)
  }

  const scrollTo = block => blocks[block]?.scrollIntoView({block: "start", behavior: "instant"})

  const saved = readPlaces().find(place => place.id === id && place.page === page)
  if (saved?.block > 0 && !window.location.hash) scrollTo(saved.block)

  let timer = null
  const save = () => {
    timer = null
    savePlace({id, page, block: window.scrollY > 0 ? Math.max(0, currentBlock()) : 0})
  }

  window.addEventListener("scroll", () => (timer ??= window.setTimeout(save, 400)), {passive: true})
  window.addEventListener("pagehide", save)

  return change => {
    const block = currentBlock()
    const scrolled = window.scrollY > 0

    change()
    if (scrolled) scrollTo(block)
  }
}

export const initNovelReader = () => {
  const reader = document.querySelector("[data-novel-reader]")
  const prose = reader?.querySelector("[data-novel-prose]")
  if (!prose) return

  prose.style.setProperty("--novel-scale", clampText(readStored(TEXT_KEY, 100)) / 100)
  initTextSize(reader, prose, initPlace(reader, prose))
}
