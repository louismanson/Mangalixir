/**
 * The server renders the alert open, so it shows without JavaScript. Reopening
 * it as a modal makes the page behind inert and keeps the focus inside, and
 * Escape must not dismiss it without an answer.
 */
export const initAdultAlert = () => {
  const dialog = document.querySelector("[data-adult-alert]")
  if (!dialog) return

  dialog.close()
  dialog.showModal()
  dialog.addEventListener("cancel", event => event.preventDefault())
}
