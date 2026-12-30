// Scroll tour. Runs after site.js and reuses its helpers and sample
// library ($, $$, MANGAS, SERIES, seriesCard, mangaCard, SCAN_STEPS, escapeHtml).
// One anime.js timeline drives everything; the scroll position is its playhead.

// Solid shapes are stacks of flat slices, so they hold up from any camera angle.
const slices = (count, slice) => Array.from({length: count}, (_unused, index) => slice(index)).join("")
const boxHtml = (kind, count, label) => `<span class="${kind} rise">${slices(count, index => `<i style="--z:${index * 4}px">${index === count - 1 ? label : ""}</i>`)}</span>`
const redisHtml = `<div class="redis rise">${slices(12, index => `<i class="${index % 4 === 3 ? "lid" : ""}" style="--z:${index * 2.5 + Math.floor(index / 4) * 5}px">${index === 11 ? "Redis" : ""}</i>`)}</div>`
// Three platters of five slices each; the last slice of a platter is its lid.
const cylinderHtml = `<div class="cylinder rise">${slices(15, index => `<i class="${index % 5 === 4 ? "lid" : ""}" style="--z:${index * 3 + Math.floor(index / 5) * 6}px">${index === 14 ? `<svg><use href="#postgres-elephant"/></svg>` : ""}</i>`)}</div>`
const dbFileHtml = boxHtml("db-file", 9, "mangalixir.db")

;(() => {
  const root = document.documentElement
  const film = $("[data-film]")
  if (!film || !root.classList.contains("motion")) return
  if (!window.anime) return root.classList.remove("motion")

  const {createTimeline, createAnimatable, animate, onScroll, splitText, stagger, utils} = anime

  // Scene starts, in timeline units. END is where the last scene lets go.
  const SCENES = [
    [0, "Library"],
    [1000, "Exploded view"],
    [2400, "Lite edition"],
    [3900, "Folder scan"],
    [5400, "Search"],
    [6700, "Reader"],
    [8400, "Supervisor"],
    [9900, "Every screen"],
  ]
  const END = 11200
  const QUERY = "fantasy"
  const PROCS = ["Repo", "PubSub", "Exq", "Scheduler", "Endpoint"]
  const LEAVES = 3
  const LAYERS = ["Library search", "Type and page count", "Covers from your files", "LiveView interface", "Elixir and Phoenix Framework", "Exq workers on Redis", "PostgreSQL 17", "Mangas on your disk"]
  const LITE_LABEL = "Oban workers on one SQLite file"

  // ---------- Markup ----------

  const pageHtml = number => `<div class="pg" data-layout="${number % 3}"><span></span><span></span><span></span><span></span><span></span></div>`

  const scanHtml = `<div class="scan"><ul class="scan-log"></ul><div class="scan-side"><span class="scan-state"></span>
    <div class="scan-bar"><i></i></div><dl class="scan-counts">${["found", "new", "updated", "moved"].map(name => `<div><dt>${capitalize(name)}</dt><dd data-n="${name}">0</dd></div>`).join("")}</dl></div></div>`

  const barHtml = tabs => `<div class="app-bar"><span class="app-logo"><img src="assets/logo-on-dark.svg" alt=""></span>
    <div class="app-tabs">${["Library", "Series", "Parodies", "Artists", "Circles", "Tags"].slice(0, tabs).map((tab, index) => `<button type="button" aria-pressed="${!index}">${tab}</button>`).join("")}</div>
    <div class="app-right"><span class="app-search"><svg viewBox="0 0 16 16" fill="none" stroke="currentColor" stroke-width="1.6"><circle cx="7" cy="7" r="4.5"/><path d="m10.5 10.5 3 3"/></svg><b>Search titles, artists, tags...</b></span>
    <span class="app-avatar">M</span></div><i class="anchor"></i></div>`

  const matches = MANGAS.filter(manga => manga.tags.includes(QUERY))

  const bodyHtml = (cols, mangas) => `<div class="app-body" style="--cols:${cols}">
    <div class="app-head"><div class="home"><p class="app-h1">Library</p><p class="app-sub">${MANGAS.length} mangas · ${SERIES.length} series</p></div>
      <div class="hits"><p class="app-h1">Results for “${QUERY}”</p><p class="app-sub">${matches.length} results</p></div></div>
    <div class="app-row"><p class="app-h2">Series</p></div><div class="app-grid" data-series>${SERIES.slice(0, cols).map(seriesCard).join("")}</div>
    <div class="app-row"><p class="app-h2">All mangas</p></div><div class="app-grid" data-mangas>${mangas.map(mangaCard).join("")}</div></div>`

  const phoenixHtml = `<div class="bird rise">${slices(6, index => `<svg style="--z:${index * 2}px"><use href="#phoenix-bird"/></svg>`)}</div>
    <div class="phx"><b>Phoenix<br>Framework</b><span><i>Endpoint</i><i>Router</i><i>LiveView</i></span></div>
    <div class="elixir"><div class="drop rise">${slices(6, index => `<svg viewBox="0 0 24 32" style="--z:${index * 2}px"><path fill="currentColor" d="M14 0C10 6 2 12 2 21a10 10.5 0 0 0 20 0C22 13 15 9 14 0Z"/></svg>`)}</div><p>Coded in<b>Elixir</b></p></div>`

  // The real Exq queues: name, workers, and the jobs waiting on the belt. The last job is next in line.
  const QUEUES = [
    ["library", 2, ["import", "import", "scan"]],
    ["metadata", 1, ["manga", "series", "manga"]],
    ["thumbnails", 1, ["covers"]],
  ]
  // Lite runs the same queues on Oban, with one worker each.
  const LITE_QUEUES = QUEUES.map(([name, _workers, jobs]) => [name, 1, jobs])
  // The disk holds what the scanner reads: a folder and the four file types.
  const diskHtml = boxHtml("hdd", 7, "") + boxHtml("folder", 5, "") + ["CBZ", "ZIP", "PDF", "EPUB"].map(type => boxHtml("file", 4, type)).join("")
  const queuesHtml = queues => queues.map(([name, workers, jobs]) => `<div class="queue"><b>${name}</b>
    <div class="belt">${jobs.map(job => boxHtml("job", 5, job)).join("")}</div>
    <div class="crew">${boxHtml("worker", 8, "worker").repeat(workers)}</div></div>`).join("")

  // Real tables and columns of the app.
  const TABLES = [
    ["mangas", "title", "tags[]", "original_series_id"],
    ["original_series", "id", "author", "status"],
    ["library_scans", "status", "found", "moved"],
  ]
  const tablesHtml = cols => `<div class="tables">${TABLES.slice(0, cols > 4 ? 3 : 2).map(([name, ...columns]) => `<div><b>${name}</b>${columns.map(column => `<span>${column}</span>`).join("")}</div>`).join("")}</div>`

  // The lite slab comes first, so its anchor is the last one in reversed order.
  const rigHtml = cols => `
    <div class="layer slab slab-lite">${dbFileHtml}<div class="queues">${queuesHtml(LITE_QUEUES)}</div><i class="anchor"></i></div>
    <div class="layer slab slab-disk">${diskHtml}<i class="anchor"></i></div>
    <div class="layer slab slab-db">${cylinderHtml}${tablesHtml(cols)}<i class="anchor"></i></div>
    <div class="layer slab slab-jobs">${redisHtml}<div class="queues">${queuesHtml(QUEUES)}</div><i class="anchor"></i></div>
    <div class="layer slab slab-web">${phoenixHtml}<i class="anchor"></i></div>
    <div class="layer plate"><i class="anchor"></i></div>
    ${barHtml(cols > 4 ? 6 : 2)}${bodyHtml(cols, MANGAS)}`

  const arc = index => {
    const point = degrees => [300 + 285 * Math.cos((degrees * Math.PI) / 180), 300 + 285 * Math.sin((degrees * Math.PI) / 180)].map(value => value.toFixed(1)).join(" ")
    const middle = index * 72 - 90
    return `<path class="arc" pathLength="1" stroke-dasharray="1 1" d="M${point(middle - 33)} A285 285 0 0 1 ${point(middle + 33)}"/>`
  }

  const dialHtml = `<svg viewBox="0 0 600 600"><circle class="ticks" cx="300" cy="300" r="254"/>${PROCS.map((_name, index) => arc(index)).join("")}</svg>
    <div class="core"><img src="assets/icon-512.png" alt=""><b></b></div>
    ${PROCS.map((name, index) => {
      const angle = ((index * 72 - 90) * Math.PI) / 180
      return `<span class="proc" style="--x:${(50 + 47.5 * Math.cos(angle)).toFixed(1)}%;--y:${(50 + 47.5 * Math.sin(angle)).toFixed(1)}%">${name}</span>`
    }).join("")}`

  // RTL book: the first page sits right of the spine and each leaf turns from left to right.
  const bookHtml = `<div class="still">${pageHtml(1)}</div><div class="still">${pageHtml(LEAVES * 2 + 2)}</div>
    ${Array.from({length: LEAVES}, (_unused, index) => `<div class="leaf">${pageHtml(index * 2 + 2)}${pageHtml(index * 2 + 3)}</div>`).join("")}
    <div class="bar"><span>${"<i></i>".repeat(12)}</span><b class="rd-count"></b></div>`

  // ---------- Static parts ----------

  const stage = $("[data-stage]", film)
  const rig = $("[data-rig]", film)
  const tablet = $("[data-tablet]", film)
  const phone = $("[data-phone]", film)
  const dial = $("[data-dial]", film)
  const book = $("[data-book]", film)
  const caps = $$("[data-cap]", film)
  const ruler = $("[data-ruler]", film)
  const hudName = $("[data-hud-name]", film)
  const callouts = $("[data-callouts]", film)
  const labels = $("[data-labels]", film)

  dial.innerHTML = dialHtml
  book.innerHTML = bookHtml
  callouts.innerHTML = [...LAYERS, LITE_LABEL].map(() => `<path pathLength="1" stroke-dasharray="1 1"/>`).join("")
  labels.innerHTML = [...LAYERS, LITE_LABEL].map(text => `<p>${text}</p>`).join("")
  const titles = caps.slice(1).map(cap => splitText($("h2", cap), {words: {wrap: "clip"}}))

  // The covers fall into the window once, on load. This only touches .cv and .lean,
  // so it never competes with the scroll timeline.
  const lean = $(".lean", film)
  let dragging = false
  const intro = () => {
    animate(lean, {rotateZ: [-24, 0], z: [-900, 0], duration: 1600, ease: "out(4)"})
    animate($$(".cv", rig), {z: [520, 0], opacity: [0, 1], duration: 900, delay: stagger(45, {start: 250}), ease: "out(3)"})
  }

  // ---------- Timeline ----------

  const mount = () => {
    const narrow = window.innerWidth <= 864
    const cols = narrow ? 4 : 7
    const [width, height] = narrow ? [696, 820] : [1200, 820]
    const vw = window.innerWidth
    const vh = stage.clientHeight
    const fit = narrow ? Math.min((vw * 0.9) / width, (vh * 0.5) / height) : Math.min((vw * 0.62) / width, (vh * 0.74) / height)

    film.classList.toggle("narrow", narrow)
    // On a phone the exploded view takes the space left between the site bar and its caption.
    const navHeight = $(".nav").offsetHeight
    const room = caps[1].offsetTop - navHeight
    film.style.setProperty("--fit", fit.toFixed(4))
    rig.style.cssText = `--w:${width}px;--h:${height}px`
    tablet.style.cssText = "--w:620px;--h:820px"
    phone.style.cssText = "--w:330px;--h:660px"
    rig.innerHTML = rigHtml(cols) + scanHtml
    tablet.innerHTML = barHtml(2) + bodyHtml(4, MANGAS.slice(0, 4))
    phone.innerHTML = barHtml(0) + bodyHtml(2, MANGAS.slice(0, 2))

    const slabs = $$(".slab:not(.slab-lite)", rig).reverse()
    const [, jobsSlab, dbSlab, diskSlab] = slabs
    const liteSlab = $(".slab-lite", rig)
    const solids = $$(".rise", rig)
    const bar = $(".app-bar", rig)
    const search = $(".app-search", rig)
    const searchText = $("b", search)
    const scan = $(".scan", rig)
    const seriesGrid = $("[data-series]", rig)
    const mangaGrid = $("[data-mangas]", rig)
    const cards = $$(".app-card", rig)
    const mangaCards = $$(".app-card", mangaGrid)
    mangaCards.slice(cols).forEach(card => card.classList.add("extra"))
    const shown = cards.filter(card => !card.classList.contains("extra"))
    // Covers clip their art, which would flatten 3D children, so badges move up to the card.
    cards.forEach(card => card.append(...$$(".bdg, .bdg-num", card)))
    const badges = $$(".bdg, .bdg-num", rig)
    const leaves = $$(".leaf", book)
    const procs = $$(".proc", dial)
    const arcs = $$(".arc", dial)
    const lines = $$("path", callouts)
    const notes = $$("p", labels)
    const stackLines = lines.slice(0, LAYERS.length)
    const stackNotes = notes.slice(0, LAYERS.length)
    const liteLine = lines[LAYERS.length]
    const liteNote = notes[LAYERS.length]
    // The job and database callouts, which the lite one replaces.
    const replaced = [5, 6]
    const lastCover = shown[shown.length - 1]
    // Reversed DOM order gives bar, plate, web, jobs, db, disk, lite.
    const [barAnchor, ...slabAnchors] = $$(".anchor", rig).reverse()
    const anchors = [barAnchor, $(".bdg-count", lastCover), $(".cv", lastCover), ...slabAnchors]

    console.assert(anchors.length === LAYERS.length + 1, "every exploded layer needs one label")

    // Where each search hit lands: a grid that starts where the series row was. Offsets are relative to the manga grid.
    const rise = seriesGrid.offsetTop - mangaGrid.offsetTop - 28
    const cell = index => ({left: mangaCards[index % cols].offsetLeft, top: rise + Math.floor(index / cols) * (mangaCards[0].offsetHeight + 16)})
    // The sheet keeps an empty slot where each cover was.
    $(".plate", rig).insertAdjacentHTML("afterbegin", shown.map(card => {
      const cover = $(".cv", card)
      const top = 56 + card.parentElement.offsetTop + card.offsetTop
      return `<u style="left:${card.offsetLeft + card.parentElement.offsetLeft}px;top:${top}px;width:${cover.offsetWidth}px;height:${cover.offsetHeight}px"></u>`
    }).join(""))

    const hits = mangaCards.filter((_card, index) => MANGAS[index].tags.includes(QUERY))
    const misses = shown.filter(card => !hits.includes(card))
    const hitX = (card, index) => cell(index).left - card.offsetLeft
    const hitY = (card, index) => cell(index).top - card.offsetTop

    // Scattered start of the scan, seeded by index so it is the same on every visit.
    const spread = (index, step, range) => (((index * step) % 11) / 10 - 0.5) * 2 * range

    // ---------- Things the playhead prints instead of tweens ----------

    let last = {}
    const once = (key, value, write) => {
      if (last[key] === value) return
      last[key] = value
      write(value)
    }
    const ratio = (time, from, to) => clamp((time - from) / (to - from), 0, 1)

    const paintScan = count => {
      const done = SCAN_STEPS.slice(0, count)
      $(".scan-log", scan).innerHTML = done.slice(-3).map(([path, label]) => `<li><span>${escapeHtml(path)}</span><em class="${label}">${label}</em></li>`).join("")
      $(".scan-bar i", scan).style.transform = `scaleX(${count / SCAN_STEPS.length})`
      const state = $(".scan-state", scan)
      state.dataset.state = count === SCAN_STEPS.length ? "done" : "run"
      state.textContent = count === SCAN_STEPS.length ? "Scan complete" : "Scanning /library"
      $$("[data-n]", scan).forEach(cellEl => {
        cellEl.textContent = cellEl.dataset.n === "found" ? count : done.filter(step => step[2] === cellEl.dataset.n).length
      })
    }

    const paintLines = () => {
      const box = stage.getBoundingClientRect()
      const points = anchors.map(anchor => {
        const rect = anchor.getBoundingClientRect()
        return [rect.right - box.left, rect.top + rect.height / 2 - box.top]
      })
      const top = narrow ? navHeight + 24 : vh * 0.17
      const gap = (narrow ? room - 60 : vh * 0.6) / (LAYERS.length - 1)
      notes.forEach((note, index) => {
        const y = top + (index < LAYERS.length ? index : 5.5) * gap
        const x = note.offsetLeft - 10
        note.style.top = `${y - note.offsetHeight / 2}px`
        const [fromX, fromY] = points[index]
        lines[index].setAttribute("d", `M${fromX.toFixed(1)} ${fromY.toFixed(1)} L${Math.min(x, Math.max(fromX, x - (narrow ? 10 : 48))).toFixed(1)} ${y.toFixed(1)} H${x.toFixed(1)}`)
      })
    }

    const paint = self => {
      const time = self.currentTime
      const scene = SCENES.findLastIndex(([start]) => time >= start)
      once("scene", scene, () => {
        hudName.textContent = SCENES[scene][1]
        caps[0].inert = scene > 0
      })
      once("open", time > 700 && time < 4050, on => film.classList.toggle("open", on))
      once("plan", time > 1330 && time < 3840, on => film.classList.toggle("plan", on))
      if (time > 1300 && time < 3900) paintLines()
      once("scan", Math.round(ratio(time, 4200, 5050) * SCAN_STEPS.length), paintScan)
      once("typed", time > 6900 ? 0 : Math.round(ratio(time, 5600, 5950) * QUERY.length), count => {
        search.classList.toggle("typing", count > 0)
        searchText.textContent = count ? QUERY.slice(0, count) : "Search titles, artists, tags..."
      })
      const turned = Math.round(ratio(time, 7200, 8100) * LEAVES)
      once("page", turned * 2 + 1, page => {
        $(".rd-count", book).textContent = `Pages ${page}-${page + 1} of 12`
        $$(".bar i", book).forEach((tick, index) => {
          tick.className = index + 1 < page ? "read" : index + 1 < page + 2 ? "now" : ""
        })
      })
      once("procs", time > 9100 && time < 9450, down => {
        $(".core b", dial).textContent = down ? "Exq crashed, restarting" : "Supervisor: 5 running"
      })
      if (!dragging) ruler.value = String((time / END) * 1000)
    }

    // ---------- Starting pose ----------

    // Each sheet hides most of the next one, so the drawn ones get a taller gap above them.
    // Depth is in screen pixels, so a short phone also needs the layers closer together.
    const squeeze = narrow ? Math.min(1, room / 481) : 1
    const depths = [205, 400, 580, 750]

    // Tall windows leave room below, so the model drops clear of the buttons.
    const pose = narrow
      ? {x: 0, y: -90, z: 0, rotateX: 48, rotateY: 0, rotateZ: -28, scale: 0.86}
      : {x: 310, y: Math.max(0, vh / fit - 1210) * 0.5, z: 0, rotateX: 50, rotateY: 0, rotateZ: -30, scale: 0.98}
    // Captions alternate sides, so the object crosses to the free half. Phones stack them instead.
    const aside = narrow ? 0 : -vw * 0.26
    const spots = $$(".pos-rig", film)
    const dialSpot = $(".pos-dial", film)
    utils.set(spots, {x: 0})
    utils.set(dialSpot, {x: aside})
    utils.set(rig, pose)
    utils.set([...cards, ...badges], {x: 0, y: 0, z: 0, rotateX: 0, rotateZ: 0, scale: 1})
    utils.set(shown, {z: 16})
    utils.set(badges, {z: 14})
    utils.set(bar, {z: 1})
    utils.set(slabs, {z: (_slab, index) => -16 * (index + 1)})
    // Slabs come and go below the left edge of the screen.
    const away = -3600
    utils.set(liteSlab, {x: away, z: -400 * squeeze, opacity: 0})
    utils.set([jobsSlab, dbSlab], {x: 0, opacity: 1})
    utils.set(solids, {scaleZ: 0.01})
    utils.set(scan, {z: 90, y: 40, opacity: 0})
    utils.set([tablet, phone], {x: 0, y: 0, z: 0, rotateY: 0, scale: 0})
    utils.set(book, {y: 60, z: -500, rotateX: 40, scale: 0.4, opacity: 0})
    utils.set(leaves, {rotateY: 0, z: (_leaf, index) => LEAVES - index})
    utils.set(dial, {x: 0, y: 0, scale: 0, rotateX: 60, opacity: 0})
    utils.set(procs, {y: 0, rotate: 0, scale: 0, opacity: 1})
    utils.set(arcs, {strokeDashoffset: 1})
    utils.set(lines, {strokeDashoffset: 1})
    utils.set(notes, {opacity: 0, x: 0})

    const tl = createTimeline({
      defaults: {ease: "inOut(2)", duration: 500},
      autoplay: onScroll({target: film, enter: "top top", leave: "bottom bottom", sync: 0.35}),
      onUpdate: paint,
    })

    // ---------- Captions ----------

    tl.add(caps[0], {opacity: 0, x: -80, duration: 450}, 450)
    caps.slice(1).forEach((cap, index) => {
      const start = SCENES[index + 1][0]
      const end = SCENES[index + 2]?.[0]
      utils.set(titles[index].words, {y: "130%"})
      tl.add(cap, {opacity: 1, duration: 200, ease: "linear"}, start + 150)
      tl.add(titles[index].words, {y: "0%", duration: 300, delay: stagger(60), ease: "out(3)"}, start + 170)
      if (end) tl.add(cap, {opacity: 0, y: -40, duration: 220}, end - 170)
    })

    tl.add(spots, {x: aside, duration: 900}, 700)
      .add(spots, {x: 0, duration: 700}, 3620)
      .add(spots, {x: aside, duration: 600}, 5350)
      .add(spots, {x: 0, duration: 450}, 6600)
      .add(dialSpot, {x: 0, duration: 600}, 9850)

    // ---------- 1. Exploded view, inked on paper ----------

    const toWorker = job => job.closest(".queue").querySelector(".crew").offsetLeft - job.parentElement.offsetLeft - job.parentElement.lastElementChild.offsetLeft

    tl.add(".film-paper", {clipPath: ["inset(100% 0% 0% 0%)", "inset(0% 0% 0% 0%)"], duration: 450, ease: "inOut(3)"}, 1050)
      // hidden behind the paper, so it is gone when the paper lifts
      .add(".film-grid", {opacity: [1, 0], duration: 10}, 1500)
      .add(rig, {x: narrow ? -120 : Math.min(-60, (vw - 1400) / 2), y: -245, rotateX: 60, rotateZ: -38, scale: narrow ? Math.min(0.41, (room - 20) / (2390 * fit)) : Math.min(0.49, (vh * 0.000405) / fit, vw * 0.0004), duration: 900}, 700)
      .add(badges, {z: 45 * squeeze, duration: 700}, 1000)
      .add(shown, {z: 75 * squeeze, duration: 700, delay: stagger(12)}, 1000)
      .add(bar, {z: 160 * squeeze, duration: 700}, 1000)
      .add(slabs, {z: (_slab, index) => -depths[index] * squeeze, duration: 700, delay: stagger(40)}, 1000)
      .add(solids, {scaleZ: 1, duration: 350, ease: "out(3)"}, 1450)
      .add(stackLines, {strokeDashoffset: 0, duration: 300, delay: stagger(35)}, 1650)
      .add(stackNotes, {opacity: 1, x: [16, 0], duration: 200, delay: stagger(35)}, 1800)
      .add(rig, {rotateZ: -27, duration: 750, ease: "linear"}, 1620)
      // Every belt advances until its first job is inside the worker.
      .add($$(".job", jobsSlab), {x: toWorker, duration: 700, ease: "inOut(2)"}, 1700)

      // ---------- 2. Lite: Postgres and Redis leave, one SQLite file takes their place ----------

      .add(replaced.map(index => notes[index]), {opacity: 0, duration: 150}, 2400)
      .add(replaced.map(index => lines[index]), {strokeDashoffset: 1, duration: 200}, 2400)
      .add(rig, {rotateZ: -33, duration: 1150, ease: "linear"}, 2420)
      .add([jobsSlab, dbSlab], {x: away, duration: 500, delay: stagger(90), ease: "in(2)"}, 2450)
      .add([jobsSlab, dbSlab], {opacity: 0, duration: 10}, 3050)
      .add(liteSlab, {opacity: 1, duration: 10}, 2700)
      .add(liteSlab, {x: 0, duration: 500, ease: "out(3)"}, 2720)
      .add(diskSlab, {z: -depths[2] * squeeze, duration: 450}, 2750)
      .add($$(".job", liteSlab), {x: toWorker, duration: 450}, 3080)
      .add(liteLine, {strokeDashoffset: 0, duration: 250}, 3050)
      .add(liteNote, {opacity: 1, x: [16, 0], duration: 200}, 3150)
      .add(notes, {opacity: 0, duration: 150}, 3580)
      .add(lines, {strokeDashoffset: 1, duration: 200}, 3600)

      // ---------- 3. Scan: covers arrive from outside and find their slot ----------

      .add(".film-paper", {clipPath: "inset(0% 0% 100% 0%)", duration: 400, ease: "inOut(3)"}, 3650)
      .add(badges, {z: 14, duration: 400}, 3650)
      .add(bar, {z: 1, duration: 400}, 3650)
      .add(solids, {scaleZ: 0.01, duration: 200}, 3620)
      .add(slabs, {z: (_slab, index) => -16 * (index + 1), duration: 400}, 3650)
      .add(liteSlab, {z: -32, duration: 400}, 3650)
      .add(rig, {x: 0, y: 0, rotateX: 24, rotateY: -16, rotateZ: 4, scale: 0.92, duration: 700}, 3620)
      .add(shown, {
        x: (_card, index) => spread(index, 7, width * 0.7),
        y: (_card, index) => spread(index, 5, 300) - 120,
        z: (_card, index) => 900 + spread(index, 3, 300),
        rotateX: (_card, index) => spread(index, 4, 70),
        rotateZ: (_card, index) => spread(index, 9, 60),
        opacity: 0,
        duration: 400,
      }, 3620)
      .add(scan, {opacity: 1, y: 0, duration: 250}, 4080)
      .add(shown, {x: 0, y: 0, z: 16, rotateX: 0, rotateZ: 0, opacity: {to: 1, duration: 120}, duration: 420, delay: stagger(42), ease: "out(3)"}, 4200)
      .add(rig, {rotateX: 14, rotateY: -8, rotateZ: 2, duration: 900, ease: "linear"}, 4320)
      .add(scan, {opacity: 0, y: 30, duration: 200}, 5280)

      // ---------- 4. Search: misses drop out, hits close ranks ----------

      .add(rig, {x: 0, y: narrow ? 0 : 50, scale: narrow ? 0.96 : 0.98, rotateX: 10, rotateY: 14, rotateZ: -2, duration: 600}, 5350)
      .add(search, {z: 80, scale: narrow ? 1.1 : 1.25, duration: 300}, 5450)
      .add([".rig .home", ...$$(".app-row", rig)], {opacity: 0, duration: 200}, 5900)
      .add(".rig .hits", {opacity: 1, duration: 200}, 6050)
      .add(misses, {opacity: 0, z: -80, scale: 0.8, duration: 300, delay: stagger(18)}, 5900)
      .add(hits, {x: hitX, y: hitY, z: 60, opacity: 1, duration: 380, delay: stagger(25)}, 5950)
      .add(rig, {rotateX: 6, rotateY: 6, rotateZ: 0, duration: 450, ease: "linear"}, 6150)

      // ---------- 5. Reader: the first hit comes forward and opens ----------

      .add(hits[0], {x: (card, index) => hitX(card, index) + width / 2 - 90, z: 700, duration: 350, ease: "in(2)"}, 6600)
      .add(hits[0], {opacity: 0, duration: 120}, 6830)
      .add(search, {z: 0, scale: 1, duration: 200}, 6650)
      .add(rig, {z: -1500, rotateX: 30, rotateY: -20, duration: 500}, 6700)
      .add(".film-veil", {opacity: 0.72, duration: 400}, 6700)
      .add(book, {opacity: {to: 1, duration: 60}, y: 0, z: 0, rotateX: 14, scale: 1, duration: 450, ease: "out(3)"}, 6800)
      .add(leaves, {rotateY: 180, duration: 340, delay: stagger(300)}, 7180)
      .add(leaves, {z: (_leaf, index) => index + 1, duration: 100, delay: stagger(300)}, 7300)
      .add(book, {rotateX: 4, duration: 800, ease: "linear"}, 7260)

      // ---------- 6. Supervisor: one process falls, a new one takes its place ----------

      .add(book, {y: -vh, rotateX: -40, opacity: {to: 0, delay: 200, duration: 150}, duration: 400, ease: "in(2)"}, 8200)
      .add(rig, {scale: 0, duration: 400, ease: "in(2)"}, 8150)
      .add(".film-veil", {opacity: 0, duration: 250}, 8350)
      .add(dial, {scale: 1, rotateX: 0, opacity: {to: 1, duration: 200}, duration: 500, ease: "out(3)"}, 8400)
      .add(arcs, {strokeDashoffset: 0, duration: 300, delay: stagger(60)}, 8600)
      .add(procs, {scale: 1, duration: 250, delay: stagger(60), ease: "out(3)"}, 8650)
      .add(".dial .ticks", {rotate: 200, duration: 2700, ease: "linear"}, 8400)
      .add(procs[2], {y: vh * 0.5, rotate: 50, opacity: 0, duration: 260, ease: "in(3)"}, 9100)
      .add(arcs[2], {strokeDashoffset: 1, duration: 150}, 9100)
      .add(procs[2], {y: 0, rotate: 0, scale: 0, duration: 10, ease: "linear"}, 9370)
      .add(procs[2], {scale: 1, opacity: 1, duration: 200, ease: "out(3)"}, 9390)
      .add(arcs[2], {strokeDashoffset: 0, duration: 200}, 9390)

      // The window is hidden here, so the full library goes back in place unseen.
      .add(cards, {x: 0, y: 0, z: 16, scale: 1, duration: 50}, 8700)
      .add(shown, {opacity: 1, duration: 50}, 8800)
      .add(mangaCards.slice(cols), {opacity: 0, duration: 50}, 8800)
      .add([".rig .home", ...$$(".app-row", rig)], {opacity: 1, duration: 50}, 8800)
      .add(".rig .hits", {opacity: 0, duration: 50}, 8800)
      .add(rig, {x: narrow ? 0 : 40, y: -60, z: -300, rotateX: 0, rotateY: 0, duration: 50}, 8700)

      // ---------- 7. Every screen: the devices leave the dial ----------

      .add(procs, {scale: 0, duration: 200, delay: stagger(20)}, 9850)
      .add(".dial .core", {opacity: 0, scale: 0.6, duration: 250}, 9900)
      .add(dial, {scale: 1.12, duration: 700}, 9900)
      .add(rig, {scale: narrow ? 0.8 : 0.84, rotateY: -10, rotateX: 4, duration: 550, ease: "out(3)"}, 10000)
      .add(tablet, {x: narrow ? -190 : -410, y: 110, z: 120, rotateY: 16, scale: narrow ? 0.5 : 0.62, duration: 550, ease: "out(3)"}, 10150)
      .add(phone, {x: narrow ? 210 : 440, y: narrow ? 130 : 70, z: 240, rotateY: -16, scale: narrow ? 0.6 : 0.72, duration: 550, ease: "out(3)"}, 10280)
      .add([tablet, phone], {rotateY: 0, duration: 350, ease: "linear"}, 10840)
      .add(".glow-pink", {x: vw * 0.5, y: vh * 0.4, duration: END, ease: "linear"}, 0)
      .add(".glow-violet", {x: -vw * 0.3, y: vh * 0.3, duration: END, ease: "linear"}, 0)

    // At rest on frame 0 the timeline sends no update, so a rebuild would keep the old labels.
    paint(tl)
    return () => tl.revert()
  }

  // ---------- Scrubber ----------

  ruler.addEventListener("input", () => {
    dragging = true
    const range = film.offsetHeight - stage.clientHeight
    window.scrollTo({top: film.offsetTop + (ruler.value / 1000) * range, behavior: "instant"})
  })
  ruler.addEventListener("change", () => { dragging = false })

  // ---------- Pointer lean ----------

  if (window.matchMedia("(hover: hover)").matches) {
    const follow = createAnimatable(lean, {rotateX: 700, rotateY: 700, ease: "out(3)"})
    stage.addEventListener("pointermove", event => {
      follow.rotateY((event.clientX / window.innerWidth - 0.5) * 8)
      follow.rotateX((0.5 - event.clientY / window.innerHeight) * 6)
    })
  }

  // Phones change the height when the address bar hides, so only a new width rebuilds.
  let unmount = mount()
  let builtWidth = window.innerWidth
  let timer
  window.addEventListener("resize", () => {
    clearTimeout(timer)
    timer = setTimeout(() => {
      if (window.innerWidth === builtWidth) return
      builtWidth = window.innerWidth
      unmount()
      unmount = mount()
    }, 200)
  })

  intro()
})()
