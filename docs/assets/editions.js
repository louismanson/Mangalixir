// Draws the containers of each edition with the shapes of film.js, and moves them with anime.js.
;(() => {
  const views = $$("[data-edition]")
  if (!views.length) return

  const boxOf = (kind, [left, top, width, height], label, content) =>
    `<div class="box box-${kind}" style="left:${left}px;top:${top}px;width:${width}px;height:${height}px">${content}<b>${label}</b></div>`
  const wire = (tone, path) => `<path d="${path}"/><path class="packet" style="--tone:var(--${tone})" d="${path}"/>`
  const wiresHtml = wires => `<svg viewBox="0 0 600 360">${wires.map(([tone, path]) => wire(tone, path)).join("")}</svg>`
  const appHtml = boxHtml("app-block", 10, `<img src="assets/icon-512.png" alt="">`)

  const FLOORS = {
    normal: boxOf("app", [0, 65, 230, 230], "Mangalixir", appHtml) +
      boxOf("postgres", [370, 0, 230, 165], "Postgres 17", cylinderHtml) +
      boxOf("redis", [370, 195, 230, 165], "Redis 7", redisHtml) +
      wiresHtml([["postgres", "M230 140H300V82H370"], ["redis", "M230 220H300V277H370"]]),
    lite: boxOf("app", [25, 60, 550, 240], "Mangalixir", appHtml + dbFileHtml) +
      wiresHtml([["sqlite", "M210 160H345"]]),
  }

  views.forEach(view => { view.innerHTML = `<div class="floor">${FLOORS[view.dataset.edition]}</div>` })
  if (!window.anime || !document.documentElement.classList.contains("motion")) return

  const {createTimeline, animate, onScroll, stagger, svg, utils} = anime

  views.forEach(view => {
    const floor = $(".floor", view)
    const solids = $$(".rise", floor)
    const boxes = $$(".box", floor)

    utils.set(solids, {scaleZ: 0.01})

    // The containers land one by one, their contents rise, and then the traffic starts.
    createTimeline({
      defaults: {ease: "out(3)"},
      autoplay: onScroll({target: view, enter: "bottom-=20% top"}),
      onComplete: () => floor.classList.add("live"),
    })
      .add(boxes, {z: [260, 0], opacity: [0, 1], duration: 700, delay: stagger(180)}, 0)
      .add(solids, {scaleZ: 1, duration: 600, delay: stagger(180)}, 500)

    animate(svg.createDrawable($$(".packet", floor)), {
      draw: ["0 0", "0 0.3", "0.7 1", "1 1"],
      duration: 1500,
      delay: stagger(500),
      loop: true,
      alternate: true,
      ease: "inOut(2)",
      autoplay: onScroll({target: view, sync: "play pause"}),
    })
  })
})()
