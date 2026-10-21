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
import {hooks as colocatedHooks} from "phoenix-colocated/mangalixir"
import {initMangaFolderMetadata} from "./manga_folder_metadata"
import {initMangaSearchAutocomplete} from "./manga_search_autocomplete"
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

const submitButtonContents = new WeakMap()

const applySubmittingFormState = form => {
  const inputs = Array.from(form.querySelectorAll("[data-submitting-form-input]"))
  const submitButton = form.querySelector("[data-submitting-form-submit]")
  const status = form.querySelector("[data-submitting-form-status]")
  const error = form.querySelector("[data-submitting-form-error]")
  const cancelLink = form.querySelector("[data-submitting-form-cancel]")

  if (!submitButton) return

  submitButton.disabled = true
  submitButton.dataset.originalLabel = submitButton.textContent.trim()
  submitButton.classList.add("cursor-not-allowed", "opacity-75")
  submitButtonContents.set(submitButton, Array.from(submitButton.childNodes))
  submitButton.replaceChildren()

  const spinner = document.createElement("span")
  spinner.className = "size-4 animate-spin rounded-full border-2 border-white/40 border-t-white"

  const label = document.createElement("span")
  label.textContent = submitButton.dataset.loadingLabel || "Saving..."

  submitButton.append(spinner, label)

  inputs.forEach(input => {
    if (input.type === "file") {
      input.setAttribute("aria-disabled", "true")
      input.classList.add("pointer-events-none", "opacity-70")
    } else {
      input.disabled = true
    }
  })

  if (status) status.classList.replace("hidden", "flex")
  if (error) error.classList.add("hidden")

  if (cancelLink) {
    cancelLink.setAttribute("aria-disabled", "true")
    cancelLink.classList.add("pointer-events-none", "opacity-50")
  }
}

const resetSubmittingFormState = form => {
  const inputs = Array.from(form.querySelectorAll("[data-submitting-form-input]"))
  const submitButton = form.querySelector("[data-submitting-form-submit]")
  const status = form.querySelector("[data-submitting-form-status]")
  const error = form.querySelector("[data-submitting-form-error]")
  const cancelLink = form.querySelector("[data-submitting-form-cancel]")

  if (!submitButton) return

  submitButton.disabled = false
  submitButton.classList.remove("cursor-not-allowed", "opacity-75")
  submitButton.replaceChildren(...(submitButtonContents.get(submitButton) || []))

  inputs.forEach(input => {
    input.removeAttribute("aria-disabled")
    input.classList.remove("pointer-events-none", "opacity-70")
    input.disabled = false
  })

  if (status) status.classList.replace("flex", "hidden")
  if (error) error.classList.remove("hidden")

  if (cancelLink) {
    cancelLink.removeAttribute("aria-disabled")
    cancelLink.classList.remove("pointer-events-none", "opacity-50")
  }
}

const selectedFileInputs = form =>
  Array.from(form.querySelectorAll("input[type='file']")).filter(input => input.files?.length > 0)

// Keep each file's folder path as its filename: the server reads manga folders and metadata from it.
const folderUploadFormData = (form, fileInputs) => {
  const formData = new FormData(form)

  fileInputs.forEach(input => {
    formData.delete(input.name)

    Array.from(input.files).forEach(file => {
      formData.append(input.name, file, file.webkitRelativePath || file.name)
    })
  })

  return formData
}

const replaceDocument = (html, url) => {
  if (url) window.history.replaceState(null, "", url)

  window.liveSocket?.disconnect()
  document.open()
  document.write(html)
  document.close()
}

// Safari kills the page when a form with a webkitdirectory input is submitted natively,
// so folder uploads are sent with XHR and the server response replaces the page.
const submitFolderUpload = (form, fileInputs) => {
  const formData = folderUploadFormData(form, fileInputs)
  const progress = form.querySelector("[data-submitting-form-progress]")
  const xhr = new XMLHttpRequest()

  applySubmittingFormState(form)

  xhr.upload.addEventListener("progress", event => {
    if (!progress || !event.lengthComputable) return

    progress.textContent = `${Math.round((event.loaded / event.total) * 100)}%`
  })

  xhr.addEventListener("load", () => {
    const redirectedUrl = xhr.responseURL && xhr.responseURL !== form.action ? xhr.responseURL : null

    replaceDocument(xhr.responseText, redirectedUrl)
  })

  xhr.addEventListener("error", () => resetSubmittingFormState(form))
  xhr.addEventListener("abort", () => resetSubmittingFormState(form))

  xhr.open(form.method, form.action)
  xhr.send(formData)
}

const initSubmittingForms = () => {
  document.querySelectorAll("[data-submitting-form]").forEach(form => {
    form.addEventListener("submit", event => {
      const fileInputs = selectedFileInputs(form)

      if (fileInputs.length === 0) return applySubmittingFormState(form)

      event.preventDefault()
      submitFolderUpload(form, fileInputs)
    })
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
  initMangaSearchAutocomplete()
  initSubmittingForms()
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
