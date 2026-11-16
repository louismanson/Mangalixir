/**
 * A fieldset with `data-enabled-by` holds settings that only work while the
 * checkbox with that id is on, so it follows the checkbox as it changes.
 */
export const initDependentSettings = () => {
  document.querySelectorAll("fieldset[data-enabled-by]").forEach(fieldset => {
    const toggle = document.getElementById(fieldset.dataset.enabledBy)
    if (!toggle) return

    const sync = () => { fieldset.disabled = !toggle.checked }
    toggle.addEventListener("change", sync)
    sync()
  })
}
