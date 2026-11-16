const FADE_MS = 200

const dismiss = flash => {
  flash.classList.add("opacity-0")
  setTimeout(() => flash.remove(), FADE_MS)
}

/**
 * The countdown waits while the pointer or focus is on the alert, so it can still be read.
 */
export const initFlashAutoDismiss = () => {
  document.querySelectorAll("[data-auto-dismiss]").forEach(flash => {
    let timer

    const start = () => {
      timer = setTimeout(() => dismiss(flash), Number(flash.dataset.autoDismiss))
    }
    const stop = () => clearTimeout(timer)

    flash.addEventListener("pointerenter", stop)
    flash.addEventListener("pointerleave", start)
    flash.addEventListener("focusin", stop)
    flash.addEventListener("focusout", start)
    start()
  })
}
