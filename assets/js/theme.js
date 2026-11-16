/**
 * The light and dark theme toggle. The inline script in root.html.heex applies
 * the stored theme before the first paint.
 */
const THEME_KEY = "mangalixir:theme"

const systemTheme = window.matchMedia("(prefers-color-scheme: dark)")

const storedTheme = () => {
  try {
    return window.localStorage.getItem(THEME_KEY)
  } catch (_error) {
    return null
  }
}

/**
 * Remembers the choice; without storage, as in private mode, it lasts until
 * the next page load.
 */
const storeTheme = theme => {
  try {
    window.localStorage.setItem(THEME_KEY, theme)
  } catch (_error) {
  }
}

const applyTheme = theme => {
  const meta = document.querySelector("meta[name='theme-color']")

  document.documentElement.classList.toggle("dark", theme === "dark")
  meta.content = meta.dataset[theme]
}

const systemChoice = () => (systemTheme.matches ? "dark" : "light")

/**
 * Switches the theme on click, follows the system while there is no choice,
 * and keeps the other open tabs in step.
 */
export function initTheme() {
  document.addEventListener("click", event => {
    if (!event.target.closest("[data-theme-toggle]")) return

    const theme = document.documentElement.classList.contains("dark") ? "light" : "dark"

    storeTheme(theme)
    applyTheme(theme)
  })

  systemTheme.addEventListener("change", () => {
    if (!storedTheme()) applyTheme(systemChoice())
  })

  window.addEventListener("storage", event => {
    if (event.key === THEME_KEY) applyTheme(event.newValue || systemChoice())
  })
}
