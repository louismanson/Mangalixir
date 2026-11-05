// The inline script in root.html.heex applies the theme before the first paint.
const THEME_KEY = "mangalixir:theme"

const systemTheme = window.matchMedia("(prefers-color-scheme: dark)")

const storedTheme = () => {
  try {
    return window.localStorage.getItem(THEME_KEY)
  } catch (_error) {
    return null
  }
}

const storeTheme = theme => {
  try {
    window.localStorage.setItem(THEME_KEY, theme)
  } catch (_error) {
    // Private mode or storage full: the choice lasts until the next page load.
  }
}

const applyTheme = theme => {
  const meta = document.querySelector("meta[name='theme-color']")

  document.documentElement.classList.toggle("dark", theme === "dark")
  meta.content = meta.dataset[theme]
}

const systemChoice = () => (systemTheme.matches ? "dark" : "light")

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

  // Keeps other open tabs in step with the choice.
  window.addEventListener("storage", event => {
    if (event.key === THEME_KEY) applyTheme(event.newValue || systemChoice())
  })
}
