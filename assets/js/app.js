// If you want to use Phoenix channels, run `mix help phx.gen.channel`
// to get started and then uncomment the line below.
// import "./user_socket.js"

// You can include dependencies in two ways.
//
// The simplest option is to put them in assets/vendor and
// import them using relative paths:
//
//     import "../vendor/some-package.js"
//
// Alternatively, you can `npm install some-package --prefix assets` and import
// them using a path starting with the package name:
//
//     import "some-package"
//
// If you have dependencies that try to import CSS, esbuild will generate a separate `app.css` file.
// To load it, simply add a second `<link>` to your `root.html.heex` file.

// Include phoenix_html to handle method=PUT/DELETE in forms and buttons.
import "phoenix_html"
// Establish Phoenix Socket and LiveView configuration.
import {Socket} from "phoenix"
import {LiveSocket} from "phoenix_live_view"
import {hooks as colocatedHooks} from "phoenix-colocated/hitofak"
import {initSearchableMultiselects} from "./searchable_multiselect"
import topbar from "../vendor/topbar"

const isTypingTarget = element => {
  if (!element) return false

  return element.closest("input, textarea, select, [contenteditable='true']")
}

const initMangaReaderKeyboard = () => {
  const reader = document.getElementById("manga-reader")
  if (!reader) return

  window.addEventListener("keydown", event => {
    if (event.defaultPrevented || event.metaKey || event.ctrlKey || event.altKey || event.shiftKey) {
      return
    }

    if (isTypingTarget(event.target)) return

    const targetUrl =
      event.key === "ArrowLeft"
        ? reader.dataset.nextPageUrl
        : event.key === "ArrowRight"
          ? reader.dataset.previousPageUrl
          : null

    if (!targetUrl) return

    event.preventDefault()
    window.location.assign(targetUrl)
  })
}

const initMangaReaderPageClick = () => {
  const reader = document.getElementById("manga-reader")
  const pageImage = document.getElementById("reader-page-image")

  if (!reader || !pageImage) return

  pageImage.addEventListener("click", () => {
    const targetUrl = reader.dataset.nextPageUrl

    if (!targetUrl) return

    window.location.assign(targetUrl)
  })
}

const initMangaFieldGenderControl = () => {
  const kindSelect = document.getElementById("manga-field-kind")
  const genderWrapper = document.querySelector("[data-manga-field-gender-wrapper]")
  const genderSelect = document.getElementById("manga-field-gender")

  if (!kindSelect || !genderWrapper || !genderSelect) return

  const syncGenderVisibility = () => {
    const isTag = kindSelect.value === "tag"

    genderWrapper.classList.toggle("hidden", !isTag)
    genderSelect.disabled = !isTag

    if (!isTag) genderSelect.value = ""
  }

  kindSelect.addEventListener("change", syncGenderVisibility)
  syncGenderVisibility()
}

const humanizeMangaLabel = value =>
  value
    .trim()
    .replaceAll("_", " ")
    .split(/\s+/)
    .filter(Boolean)
    .map(word => word.charAt(0).toUpperCase() + word.slice(1))
    .join(" ")

const normalizeMangaFieldValue = value =>
  value.trim().toLowerCase().replace(/\s*:\s*/g, ":").replace(/\s+/g, "_")

const usableMangaMetadataValue = value => {
  const trimmed = value.trim()

  return trimmed !== "" && trimmed.toLowerCase() !== "n/a"
}

const mangaMetadataValues = value =>
  value
    .split(",")
    .map(item => item.trim())
    .filter(usableMangaMetadataValue)

const putMangaMetadataList = (metadata, key, value) => {
  const values = mangaMetadataValues(value)

  if (values.length === 0) return metadata

  return {...metadata, [key]: values}
}

const parseMangaInfoText = text =>
  text.split(/\r\n|\n|\r/u).reduce((metadata, line) => {
    const separatorIndex = line.indexOf(":")

    if (separatorIndex === -1) return metadata

    const key = line.slice(0, separatorIndex).trim().toLowerCase()
    const value = line.slice(separatorIndex + 1).trim()

    if (key === "title") {
      return usableMangaMetadataValue(value) ? {...metadata, title: value} : metadata
    }

    if (key === "artists") return putMangaMetadataList(metadata, "artists", value)
    if (key === "groups") return putMangaMetadataList(metadata, "groups", value)
    if (key === "types") return putMangaMetadataList(metadata, "types", value)
    if (key === "series") return putMangaMetadataList(metadata, "series", value)
    if (key === "characters") return putMangaMetadataList(metadata, "characters", value)
    if (key === "tags") return putMangaMetadataList(metadata, "tags", value)
    if (key === "language") return putMangaMetadataList(metadata, "language", value)

    return metadata
  }, {})

const folderMetadataFromFiles = files => {
  const firstRelativePath = Array.from(files || [])
    .map(file => file.webkitRelativePath || file.name || "")
    .find(path => path.includes("/"))

  if (!firstRelativePath) return null

  const folderName = firstRelativePath.split("/").filter(Boolean).at(0)
  const match = folderName?.match(/^\s*\[([^\]]+)\]\s+(.+?)\s+\((?:\d+)\)\s*(?:\[[^\]]+\])?\s*$/u)

  if (!match) return null

  const artist = match[1].trim()
  const title = match[2].trim()

  if (!artist || !title) return null

  return {artists: [artist], title}
}

const infoFileFromFiles = files =>
  Array.from(files || []).find(file => {
    const path = file.webkitRelativePath || file.name || ""
    const basename = path.split(/[\\/]/u).filter(Boolean).at(-1)

    return basename?.toLowerCase() === "info.txt"
  })

const readTextFile = file =>
  new Promise(resolve => {
    const reader = new FileReader()

    reader.addEventListener("load", () => resolve(reader.result || ""))
    reader.addEventListener("error", () => resolve(""))
    reader.readAsText(file)
  })

const mangaMetadataFromFiles = async files => {
  const folderMetadata = folderMetadataFromFiles(files) || {}
  const infoFile = infoFileFromFiles(files)

  if (!infoFile) return folderMetadata

  const infoMetadata = parseMangaInfoText(await readTextFile(infoFile))

  return {...folderMetadata, ...infoMetadata}
}

const fieldOptionLabel = (kind, value) => {
  if (kind === "tag") {
    return humanizeMangaLabel(value.split(":").at(-1) || value)
  }

  return humanizeMangaLabel(value)
}

const addSelectOption = (select, value, label) => {
  if (Array.from(select.options).some(option => option.value === value)) return

  const option = document.createElement("option")
  option.value = value
  option.textContent = label
  select.append(option)
}

const setTextIfBlank = (input, value) => {
  if (!value || input.value.trim() !== "") return

  input.value = value
  input.dispatchEvent(new Event("input", {bubbles: true}))
  input.dispatchEvent(new Event("change", {bubbles: true}))
}

const setSingleSelectIfBlank = (select, values, kind) => {
  if (!select || select.value || !Array.isArray(values) || values.length === 0) return

  const value = normalizeMangaFieldValue(values[0])

  addSelectOption(select, value, fieldOptionLabel(kind, values[0]))
  select.value = value
  select.dispatchEvent(new Event("change", {bubbles: true}))
}

const setMultiSelectIfBlank = (select, values, kind) => {
  if (!select || select.selectedOptions.length > 0 || !Array.isArray(values) || values.length === 0) {
    return
  }

  select.dispatchEvent(
    new CustomEvent("hitofak:select-values", {
      bubbles: true,
      detail: {
        values: values.map(value => ({
          value: normalizeMangaFieldValue(value),
          label: fieldOptionLabel(kind, value),
        })),
      },
    }),
  )
}

const initMangaFolderMetadata = () => {
  const pageFilesInput = document.getElementById("manga-page-files")
  const titleInput = document.getElementById("manga-title")
  const artistsSelect = document.getElementById("manga-artists")

  if (!pageFilesInput || !titleInput || !artistsSelect) return

  pageFilesInput.addEventListener("change", async () => {
    const metadata = await mangaMetadataFromFiles(pageFilesInput.files)

    if (Object.keys(metadata).length === 0) return

    setTextIfBlank(titleInput, metadata.title)
    setMultiSelectIfBlank(artistsSelect, metadata.artists, "artist")
    setSingleSelectIfBlank(document.getElementById("manga-circle"), metadata.groups, "circle")
    setSingleSelectIfBlank(document.getElementById("manga-type"), metadata.types, "type")
    setMultiSelectIfBlank(document.getElementById("manga-parodys"), metadata.series, "series")
    setMultiSelectIfBlank(document.getElementById("manga-characters"), metadata.characters, "character")
    setMultiSelectIfBlank(document.getElementById("manga-tags"), metadata.tags, "tag")
    setSingleSelectIfBlank(document.getElementById("manga-language"), metadata.language, "language")
  })
}

const csrfToken = document.querySelector("meta[name='csrf-token']").getAttribute("content")
const liveSocket = new LiveSocket("/live", Socket, {
  longPollFallbackMs: 2500,
  params: {_csrf_token: csrfToken},
  hooks: {...colocatedHooks},
})

// Show progress bar on live navigation and form submits
topbar.config({barColors: {0: "#29d"}, shadowColor: "rgba(0, 0, 0, .3)"})
window.addEventListener("phx:page-loading-start", _info => topbar.show(300))
window.addEventListener("phx:page-loading-stop", _info => topbar.hide())
window.addEventListener("DOMContentLoaded", () => {
  initSearchableMultiselects()
  initMangaReaderKeyboard()
  initMangaReaderPageClick()
  initMangaFieldGenderControl()
  initMangaFolderMetadata()
})

// connect if there are any LiveViews on the page
liveSocket.connect()

// expose liveSocket on window for web console debug logs and latency simulation:
// >> liveSocket.enableDebug()
// >> liveSocket.enableLatencySim(1000)  // enabled for duration of browser session
// >> liveSocket.disableLatencySim()
window.liveSocket = liveSocket

// The lines below enable quality of life phoenix_live_reload
// development features:
//
//     1. stream server logs to the browser console
//     2. click on elements to jump to their definitions in your code editor
//
if (process.env.NODE_ENV === "development") {
  window.addEventListener("phx:live_reload:attached", ({detail: reloader}) => {
    // Enable server log streaming to client.
    // Disable with reloader.disableServerLogs()
    reloader.enableServerLogs()

    // Open configured PLUG_EDITOR at file:line of the clicked element's HEEx component
    //
    //   * click with "c" key pressed to open at caller location
    //   * click with "d" key pressed to open at function component definition location
    let keyDown
    window.addEventListener("keydown", e => keyDown = e.key)
    window.addEventListener("keyup", _e => keyDown = null)
    window.addEventListener("click", e => {
      if(keyDown === "c"){
        e.preventDefault()
        e.stopImmediatePropagation()
        reloader.openEditorAtCaller(e.target)
      } else if(keyDown === "d"){
        e.preventDefault()
        e.stopImmediatePropagation()
        reloader.openEditorAtDef(e.target)
      }
    }, true)

    window.liveReloader = reloader
  })
}
