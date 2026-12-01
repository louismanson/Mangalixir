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

const parseFolderName = folderName => {
  if (!folderName) return null

  const trimmed = folderName.trim()
  if (!trimmed) return null

  const fullMatch = trimmed.match(/^\s*\[([^\]]+)\]\s+(.+?)\s+\((?:\d+)\)\s*(?:\[[^\]]+\])?\s*$/u)
  if (fullMatch) {
    const artist = fullMatch[1].trim()
    const title = fullMatch[2].trim()
    if (artist && title) return {artists: [artist], title}
  }

  const artistMatch = trimmed.match(/^\s*\[([^\]]+)\]\s+(.+?)\s*$/u)
  if (artistMatch) {
    const artist = artistMatch[1].trim()
    const title = artistMatch[2].trim()
    if (artist && title) return {artists: [artist], title}
  }

  const chapterMatch =
    trimmed.match(/^\s*(?:cap(?:[íi]tulo)?|ch(?:apter)?\.?)\s*(\d+(?:\.\d+)?)\s*$/iu) ||
    trimmed.match(/^\s*(\d+(?:\.\d+)?)\s*$/u)
  if (chapterMatch) return {chapter_number: chapterMatch[1], folder_title: trimmed}

  return {title: trimmed}
}

const folderMetadataFromFiles = files => {
  const firstRelativePath = Array.from(files || [])
    .map(file => file.webkitRelativePath || file.name || "")
    .find(path => path.includes("/"))

  if (!firstRelativePath) return null

  const folderName = firstRelativePath.split("/").filter(Boolean).at(0)
  return parseFolderName(folderName)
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
    new CustomEvent("mangalixir:select-values", {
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

/**
 * "12.0" reads "12", like the default title the server builds
 */
const chapterNumberText = value => {
  const number = Number.parseFloat(value)

  return Number.isFinite(number) ? String(number) : ""
}

const defaultChapterTitle = (originalSeriesSelect, chapterNumber) => {
  const option = originalSeriesSelect?.selectedOptions[0]
  const numberText = chapterNumberText(chapterNumber || "")

  if (!option?.value || !numberText) return ""

  return `${option.textContent.trim()} ${numberText}`
}

/**
 * Shows the title the server gives an upload whose title is left blank: the
 * series name and chapter number for an official chapter, else the folder name.
 */
const initDefaultTitlePlaceholder = (titleInput, chapterInput, originalSeriesSelect) => {
  const updatePlaceholder = () => {
    titleInput.placeholder =
      defaultChapterTitle(originalSeriesSelect, chapterInput?.value) ||
      titleInput.dataset.folderTitle ||
      ""
  }

  originalSeriesSelect?.addEventListener("change", updatePlaceholder)
  chapterInput?.addEventListener("input", updatePlaceholder)
  chapterInput?.addEventListener("change", updatePlaceholder)
  updatePlaceholder()

  return updatePlaceholder
}

export const initMangaFolderMetadata = () => {
  const pageFilesInput = document.getElementById("manga-page-files")
  const titleInput = document.getElementById("manga-title")
  const artistsSelect = document.getElementById("manga-artists")
  const chapterInput = document.getElementById("manga-chapter-number")
  const originalSeriesSelect = document.getElementById("manga-original-series")

  if (!titleInput) return

  const updateTitlePlaceholder =
    initDefaultTitlePlaceholder(titleInput, chapterInput, originalSeriesSelect)

  document.getElementById("manga-ebook-file")?.addEventListener("change", event => {
    const ebook = event.target.files[0]

    titleInput.dataset.folderTitle = ebook ? ebook.name.replace(/\.epub$/iu, "") : ""
    updateTitlePlaceholder()
  })

  if (!pageFilesInput) return

  pageFilesInput.addEventListener("change", async () => {
    const metadata = await mangaMetadataFromFiles(pageFilesInput.files)

    titleInput.dataset.folderTitle = metadata.folder_title || ""
    updateTitlePlaceholder()

    if (Object.keys(metadata).length === 0) return

    if (metadata.title) {
      setTextIfBlank(titleInput, metadata.title)
    }

    if (chapterInput && originalSeriesSelect?.value && metadata.chapter_number && !chapterInput.value) {
      chapterInput.value = metadata.chapter_number
      chapterInput.dispatchEvent(new Event("input", {bubbles: true}))
      chapterInput.dispatchEvent(new Event("change", {bubbles: true}))
    }

    if (artistsSelect && metadata.artists) {
      setMultiSelectIfBlank(artistsSelect, metadata.artists, "artist")
    }

    setSingleSelectIfBlank(document.getElementById("manga-circle"), metadata.groups, "circle")
    setSingleSelectIfBlank(document.getElementById("manga-type"), metadata.types, "type")
    setMultiSelectIfBlank(document.getElementById("manga-series"), metadata.series, "series")
    setMultiSelectIfBlank(document.getElementById("manga-characters"), metadata.characters, "character")
    setMultiSelectIfBlank(document.getElementById("manga-tags"), metadata.tags, "tag")
    setSingleSelectIfBlank(document.getElementById("manga-language"), metadata.language, "language")
  })
}
