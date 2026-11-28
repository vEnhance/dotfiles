#import "@preview/gentle-clues:1.2.0": *
#import "@preview/ctheorems:2.0.0": *

#let qedhere = context if target() == "html" { none } else { metadata("thm-qedhere") }

#let fonts = (
  text: ("Libertinus Serif", "Noto Serif CJK TC", "Noto Color Emoji"),
  sans: ("Noto Sans", "Noto Sans CJK TC", "Noto Color Emoji"),
  mono: ("Inconsolata"),
)
#let colors = (
  title: eastern,
  headers: maroon,
  partfill: rgb("#002299"),
  label: red,
  hyperlink: blue,
  strong: rgb("#000055")
)

#let toc = {
  show outline.entry.where(level: 1): it => {
    v(1.2em, weak:true)
    text(weight:"bold", font:fonts.sans, it)
  }
  text(fill:colors.title, size:1.4em, font:fonts.sans, [*Table of contents*])
  v(0.6em)
  outline(
    title: none,
    indent: 2em,
  )
}

// Displayed equations are unnumbered by default; we introduce #eqn[...] to number them.
#let eqn(s) = {
  set math.equation(numbering: "(1)")
  s
}
#let pageref(label) = context {
  let loc = locate(label)
  if target() == "html" { return link(loc)[an earlier page] }
  let nums = counter(page).at(loc)
  link(loc, "page " + numbering(loc.page-numbering(), ..nums))
}

#let _mkclue(kind, title: auto, theme: auto, accent: auto) = {
  let theme = if theme == auto { kind } else { theme }
  let accent = if accent == auto { _get-accent-color-for(theme) } else { accent }
  let icon = _get-icon-for(theme)
  (..args) => context {
    let title = if title == auto { _get-title-for(kind) } else { title }
    if target() == "html" {
      // In HTML export, gentle-clues' grid-based layout is dropped, so emit classed divs instead.
      let title = args.named().at("title", default: title)
      html.elem("div", attrs: (class: "clue clue-" + kind), {
        if title != none { html.elem("div", attrs: (class: "clue-title"), title) }
        html.elem("div", attrs: (class: "clue-body"), args.pos().last())
      })
    } else {
      clue(accent-color: accent, icon: icon, title: title, ..args)
    }
  }
}

#let definition = _mkclue("definition", title: "Definition", theme: "abstract")
#let problem    = _mkclue("problem", title: "Problem", theme: "experiment")
#let exercise   = _mkclue("exercise", title: "Exercise", theme: "experiment")
#let sample     = _mkclue("sample", title: "Sample Question", theme: "experiment", accent: _get-accent-color-for("success"))
#let solution   = _mkclue("solution", title: "Solution", theme: "conclusion")
#let remark     = _mkclue("remark", title: "Remark", theme: "info")
#let recipe     = _mkclue("recipe", title: "Recipe", theme: "task")
#let typesig    = _mkclue("typesig", title: "Type signature", theme: "code")
#let digression = _mkclue("digression", title: "Digression", theme: "quote", accent: rgb("#bbbbbb"))
// Redefine all the builtin clues so they also work in HTML, except edge case #task
#let abstract   = _mkclue("abstract")
#let code       = _mkclue("code")
#let conclusion = _mkclue("conclusion")
#let danger     = _mkclue("danger")
#let error      = _mkclue("error")
#let example    = _mkclue("example")
#let experiment = _mkclue("experiment")
#let goal       = _mkclue("goal")
#let idea       = _mkclue("idea")
#let info       = _mkclue("info")
#let memo       = _mkclue("memo")
#let notify     = _mkclue("notify")
#let question   = _mkclue("question")
#let success    = _mkclue("success")
#let tip        = _mkclue("tip")
#let warning    = _mkclue("warning")

// Theorem environments
#let thm-args = (counter: "thm", base-level: 1, inset: 0.9em, above: 0.6em, below: 0.6em)
// In HTML, the colored block is dropped, so emit a classed div that CSS can style.
#let _thm-fmt-auto(thm) = context if target() == "html" {
  let title = thm.supplement
  if thm.number != none { title += [ #thm.number] }
  let title-fmt = thm.args.at("title-fmt", default: strong)
  let kind = if type(thm.supplement) == str { lower(thm.supplement) } else { "env" }
  html.elem("div", attrs: (class: "thm thm-" + kind), {
    title-fmt(title)
    if thm.name != none [ (#thm.name)]
    strong[.]
    [ ]
    thm.body
  })
} else { thm-fmt-block(thm) }
#let thm-sty = thm.with(..thm-args, body-fmt: x => x, fmt: _thm-fmt-auto)

#let thm       = thm-sty.with(supplement: "Theorem", fill: rgb("#eeeeff"))
#let lem       = thm-sty.with(supplement: "Lemma", fill: rgb("#eeeeff"))
#let propn     = thm-sty.with(supplement: "Proposition", fill: rgb("#eeeeff"))
#let cor       = thm-sty.with(supplement: "Corollary", fill: rgb("#eeeeff"))
#let conj      = thm-sty.with(supplement: "Conjecture", fill: rgb("#eeeeff"))
#let ex        = thm-sty.with(supplement: "Example", fill: rgb("#ffeeee"))
#let algo      = thm-sty.with(supplement: "Algorithm", fill: rgb("#ddffdd"))
#let claim     = thm-sty.with(supplement: "Claim", fill: rgb("#ddffdd"))
#let rmk       = thm-sty.with(supplement: "Remark", fill: rgb("#eeeeee"))
#let defn      = thm-sty.with(supplement: "Definition", fill: rgb("#eef5ee"))
#let prob      = thm-sty.with(supplement: "Problem", fill: rgb("#eeeeee"))
#let exer      = thm-sty.with(supplement: "Exercise", fill: rgb("#eeeeee"))
#let exerstar  = exer.with(title-fmt: (x) => { strong(x + " (*)") })
#let ques      = thm-sty.with(supplement: "Question", fill: rgb("#eeeeee"))
#let fact      = thm-sty.with(supplement: "Fact", fill: rgb("#eeeeee"))

#let todo = thm-sty.with(
  supplement: "TODO",
  numbering: none,
  fill: rgb("#ddaa77"),
  inset: 0.4em,
)
#let soln = proof.with(supplement: "Solution")

// Restate an environment stated earlier, e.g. in an answer key.
#let recall-thm(target-label) = {
  context {
    let loc = query(target-label).first().location()
    let thms = query(selector(<meta:thm-env-counter>).after(loc))
    let thmloc = thms.first().location()
    let thm = thm-state.thm-stored.at(thmloc).last()
    (thm.fmt)(thm + (number: link(target-label, thm.number)))
  }
}

#let epigraph(quote_text, attribution: none) = context if target() == "html" {
  html.elem("blockquote", attrs: (class: "epigraph"), {
    html.elem("div", emph(quote_text))
    if attribution != none { html.elem("footer")[--- #attribution] }
  })
} else {
  set text(size: 10pt)
  pad(left: 35%)[
    #emph(quote_text)
    #line(length: 100%)
    #if attribution != none { align(right)[--- #attribution] }
  ]
}

/*
  HACK: thm-rules numbers every block equation (to place #qedhere and #tag).
  We need to hack it with a separate boxed-numbering, so that #qedhere doesn't invade the box;
  this _also_ increments the equation counter, which #evan fixes later.
  Also, we have to recompute the dimensions properly, ignoring the gutter from thm-rules.
  We hack this by simulating a non-block equation for the box measurement
*/
#let boxed-numbering = _ => none
#let boxed(x) = context if target() == "html" {
  html.elem("mrow", attrs: (class: "boxed"), x)
} else { rect(stroke: rgb("#003300") + 1.5pt,
  fill: rgb("#eeffee"),
  inset: 5pt, box(
    width: measure({
      show math.equation.where(block: true): eq => math.equation(block: false, math.display(eq.body))
      x
    }).width,
    text(fill: rgb("#000000"), {
      set math.equation(numbering: boxed-numbering)
      x
    }),
  ))
}

// Some shorthands
#let pm = sym.plus.minus
#let mp = sym.minus.plus
#let detmat(..args) = math.mat(delim: "|", ..args)
#let ee = $bold(upright(e))$
#let dang = sym.angle.arc
#let url(s) = { link(s, text(font:fonts.mono, s)) }
#let pmod(x) = $space (mod #x)$
#let bf(x) = $bold(upright(#x))$
#let rank = math.op("rank")

// Ersatz part command (similar to Koma-Script part in scrartcl)
#let part(s) = { heading(numbering: none, text(size: 1.4em, fill: colors.partfill, s)) }

// Unnumbered heading commands
#let h1(..args) = heading(level: 1, outlined: false, numbering: none, ..args)
#let h2(..args) = heading(level: 2, outlined: false, numbering: none, ..args)
#let h3(..args) = heading(level: 3, outlined: false, numbering: none, ..args)
#let h4(..args) = heading(level: 4, outlined: false, numbering: none, ..args)
#let h5(..args) = heading(level: 5, outlined: false, numbering: none, ..args)
#let h6(..args) = heading(level: 6, outlined: false, numbering: none, ..args)

// Main entry point to use in a global show rule
#let evan(
  title: none,
  author: none,
  subtitle: none,
  date: none,
  maketitle: true,
  report-style: false,
  body
) = {
  // Set document parameters
  if (title != none) {
    set document(title: title)
  }
  if (author != none) {
    set document(author: author)
  }

  // Figures formatting
  show figure.caption: cap => context {
    set text(0.95em)
    block(inset: (x: 5em), [
      #set align(left)
      #text(weight: "bold")[#cap.supplement #cap.counter.display(cap.numbering)]#cap.separator#cap.body
    ])
  }

  // Table formatting
  show figure.where(kind: table): fig => {
    // Auto emphasize the table headers
    show table.cell.where(y: 0): set text(weight: "bold")
    let tableframe(stroke) = (x, y) => (
      left: 0pt,
      right: 0pt,
      top: if y <= 1 { stroke } else { 0pt },
      bottom: stroke,
    )
    set table(
      stroke: tableframe(rgb("#21222c")),
      fill: (_, y) => if (y==0) { rgb("#ffeeff") } else if calc.even(y) { rgb("#eaf2f5") },
    )
    fig
  }

  // Report parameters
  show ref: it => {
    let el = it.element
    if el != none and el.func() == heading and el.level == 1 and it.supplement == auto and report-style {
      ref(it.target, supplement: "Chapter")
    } else {
      it
    }
  }

  // General settings
  set page(
    paper: "a4",
    margin: auto,
    header: context {
      set align(right)
      set text(size:0.8em)
      if (not maketitle or counter(page).get().first() > 1) {
        text(weight:"bold", title)
        if (author != none) {
          h(0.2em)
          sym.dash.em
          h(0.2em)
          text(style:"italic", author)
        }
      }
    },
    numbering: "1",
  )
  set par(
    justify: true
  )
  set text(
    font: fonts.text,
    size: 11pt,
    fallback: false,
  )

  // https://github.com/typst/typst/issues/5512
  // Right now HTML export not only drops layout containers but even the contents.
  // That's really bad. Keep the contents and let CSS handle style.
  let keep-contents(it) = context {
    // (`it` can be a bare symbol here, e.g. the QED $square$ matching `square`.)
    if target() != "html" or type(it) != content { return it }
    if it.func() == stack {
      html.elem("div", attrs: (class: "stack"), it.children.filter(c => type(c) == content).join())
    } else if it.func() == grid {
      let cells(cs) = cs.map(c => {
        if c.func() == grid.cell { c.body }
        else if c.func() in (grid.header, grid.footer) { cells(c.children) }
        else if c.func() in (grid.hline, grid.vline) { none }
        else { c }
      }).join()
      html.elem("div", attrs: (class: "grid"), cells(it.children))
    } else if it.has("body") {
      it.body
    } else {
      it
    }
  }
  show: body => (align, pad, rect, square, ellipse, circle, place, move, scale, rotate, skew, columns, stack, grid)
    .fold(body, (acc, elem) => { show elem: keep-contents; acc })

  // HTML export doesn't show equation numbers; add them so "Equation 7" refs make sense.
  // (Only string patterns are real numbering: ctheorems/boxed use functions as markers.)
  show math.equation.where(block: true): it => context if target() == "html" and type(it.numbering) == str {
    html.elem("div", attrs: (class: "numbered-eqn"), {
      it
      html.elem("span", attrs: (class: "eqn-num"), numbering(it.numbering, ..counter(math.equation).get()))
    })
  } else { it }

  // MathML export drops overline; an overline accent is the closest equivalent.
  show math.overline: it => context if target() == "html" { math.accent(it.body, "‾") } else { it }

  // For bold elements, use sans font
  show strong: set text(font:fonts.sans, size: 0.9em)

  // Theorem environments
  show: thm-rules.with(qed-symbol: $square$)
  /*
    HACK: thm-rules numbers every block equation (to place #qedhere and #tag).
    We thus need to undo the change to math.equation to compensate.
  */
  show math.equation.where(numbering: none, block: true)
    .or(math.equation.where(numbering: boxed-numbering, block: true)): eq => {
    eq
    counter(math.equation).update(v => v - 1)
  }

  // Change quote display
  set quote(block: true)
  show quote: set pad(x:2em, y:0em)
  show quote: it => {
    set text(style:"italic")
    v(-1em)
    it
    v(-0.5em)
  }

  // Indent lists
  set enum(indent: 1em)
  set list(indent: 1em)

  // Section headers
  set heading(numbering: "1.1")
  show heading: it => context if target() == "html" {
    let is-part = it.level == 1 and it.numbering == none and it.outlined
    let is-chap = report-style and it.level == 1
    let prefix = if it.numbering != none {
      (if is-chap { "Chapter " } else { "§" }) + counter(heading).display() + (if is-chap { ". " } else { " " })
    }
    html.elem("h" + str(calc.min(it.level + 1, 6)),
      attrs: if is-part { (class: "part") } else { (:) },
      [#prefix#it.body])
  } else {
    block([
      #if (it.numbering != none) [
        #text(fill:colors.headers,
          (if (report-style and it.level == 1) { "Chapter " } else { "§" })
          + counter(heading).display()
          + (if (report-style and it.level == 1) { "." } else { "" })
        )
        #h(0.2em)
      ]
      #it.body
      #v(0.4em)
    ])
  }
  show heading: set text(font:fonts.sans, size: 11pt)
  show heading.where(level: 1): set text(size: 14pt)
  show heading.where(level: 2): set text(size: 12pt)

  // Hyperlinks should be pretty
  show link: it => {
    set text(fill:
      // Internal links (including ctheorems' nested number links) use label color
      if (type(it.dest) in (label, location)) { colors.label } else { colors.hyperlink }
    )
    it
  }
  // (In HTML, refs are already links; nesting <a> tags is invalid.)
  show ref: it => context if target() == "html" { it } else {
    link(it.target, it)
  }

  // Gentle clues default font should be sans
  show: gentle-clues.with(
    title-font: "Noto Sans"
  )

  // Title page, if maketitle is true
  if maketitle { context if target() == "html" {
    html.elem("header", attrs: (class: "titleblock"), {
      html.elem("h1", title)
      if subtitle != none { html.elem("p", attrs: (class: "subtitle"), subtitle) }
      if author != none { html.elem("p", attrs: (class: "author"), author) }
      if type(date) == datetime { html.elem("p", attrs: (class: "date"), date.display("[day] [month repr:long] [year]")) }
      else if date != none { html.elem("p", attrs: (class: "date"), date) }
    })
  } else {
    v(2.5em)
    set align(center)
    set block(spacing: 2em)
    block(text(fill:colors.title, size:2em, font:fonts.sans, weight:"bold", title))
    if (subtitle != none) {
      block(text(size:1.5em, font:fonts.sans, weight:"bold", subtitle))
    }
    if (author != none) {
      block(smallcaps(text(size:1.7em, author)))
    }
    if (type(date) == datetime) {
      block(text(size:1.2em, date.display("[day] [month repr:long] [year]")))
    }
    else if (date != none) {
      block(text(size:1.2em, date))
    }
    v(1.5em)
  }}
  body
}
