// Reusable content components (replacing Zola shortcodes).

#import "@tola/address:0.0.0": asset-url
#import "@tola/image:0.0.0": image-metadata, image-srcset, resize-image

#let _css-length(val) = if type(val) == int or type(val) == float {
  str(val) + "px"
} else {
  str(val)
}

#let _figure-attrs(width: auto, mobile-max-width: none, float: none) = {
  let cls = if float == none {
    "image-box"
  } else if float == "left" {
    "image-box image-box--left"
  } else if float == "right" {
    "image-box image-box--right"
  } else {
    panic("float must be none, \"left\", or \"right\"")
  }
  let styles = ()
  if width != auto and width != none {
    styles.push("--img-max-w: " + _css-length(width) + ";")
  }
  if mobile-max-width != none {
    styles.push("--img-mobile-max-w: " + _css-length(mobile-max-width) + ";")
  }
  let attrs = (class: cls)
  if styles.len() > 0 {
    attrs.insert("style", styles.join(" "))
  }
  attrs
}

#let _render-figure(img-el, full-url: none, caption: none, link-full: true, figure-attrs: (class: "image-box")) = {
  let media = if link-full and full-url != none {
    html.a(
      class: "image-link",
      href: full-url,
      target: "_blank",
      rel: ("noopener", "noreferrer"),
      title: "Open full size",
    )[#img-el]
  } else {
    img-el
  }
  figure(
    kind: "image-box",
    supplement: [Image],
    numbering: "1",
    caption: if caption != none { caption },
    {
      metadata(figure-attrs)
      html.div(class: "image-frame")[#media]
    },
  )
}

/// Show-rule handler that renders image-box `figure` elements to framed HTML `<figure>` tags
/// while keeping Typst `<label>` / `@ref` cross-referencing working.
#let render-image-figure(it) = context {
  let children = it.body.children
  let attrs = children.find(c => c.func() == metadata).value
  let frame = children.filter(c => c.func() != metadata).join()
  let num = it.counter.display(it.numbering)
  let fig-label = it.at("label", default: none)
  if fig-label != none {
    attrs.insert("id", str(fig-label))
  }
  html.elem("figure", attrs: attrs)[
    #frame
    #if it.caption != none {
      html.elem("figcaption", attrs: (class: "image-caption"))[
        #html.span(class: "image-figure-num")[#it.supplement #num:] #it.caption.body
      ]
    }
  ]
}

/// Display a static asset image inside a framed figure, with optional width, float, caption, and full-size link.
#let img-box(asset-path, width: auto, alt: "", caption: none, link-full: true, float: none) = {
  let href = asset-url(asset-path)
  let figure-attrs = _figure-attrs(width: width, float: float)
  let img-el = html.elem(
    "img",
    attrs: (
      src: href,
      alt: alt,
      loading: "lazy",
      decoding: "async",
    ),
  )
  _render-figure(img-el, full-url: href, caption: caption, link-full: link-full, figure-attrs: figure-attrs)
}

/// Generate and display a resized WebP/PNG/JPEG derivative inside the same framed figure.
/// Pass a root-relative source path (e.g. `"/static/web-assets/images/photo.webp"`) or `path("...")`.
#let resized-img(
  source,
  width: none,
  height: none,
  op: "fit-width",
  format: "webp",
  quality: 85,
  alt: "",
  caption: none,
  link-full: true,
  float: none,
) = {
  let derived = resize-image(
    source,
    width: width,
    height: height,
    op: op,
    format: format,
    quality: quality,
  )
  let figure-attrs = _figure-attrs(
    width: derived.width,
    mobile-max-width: derived.width,
    float: float,
  )
  let img-el = html.elem(
    "img",
    attrs: (
      src: derived.url,
      width: str(derived.width),
      height: str(derived.height),
      alt: alt,
      loading: "lazy",
      decoding: "async",
    ),
  )
  _render-figure(img-el, full-url: derived.url, caption: caption, link-full: link-full, figure-attrs: figure-attrs)
}

/// Generate responsive WebP/PNG/JPEG `srcset` derivatives via `@tola/image` inside a framed figure.
/// Pass a root-relative source path (e.g. `"/static/web-assets/images/photo.webp"`) or `path("...")`.
/// Use `float: "left"` or `float: "right"` (placed right before the paragraph) to reflow text around the image.
#let responsive-img(
  source,
  widths: (480, 720, 1360),
  width: auto,
  sizes: auto,
  format: "webp",
  quality: 80,
  alt: "",
  caption: none,
  link-full: true,
  float: none,
) = {
  let meta = image-metadata(source)
  let target-widths = if widths == auto {
    (meta.width,)
  } else {
    let clamped = widths.filter(w => w <= meta.width).sorted()
    if clamped.len() == 0 {
      (meta.width,)
    } else if clamped.last() < meta.width and widths.any(w => w > meta.width) {
      (..clamped, meta.width)
    } else {
      clamped
    }
  }
  let derived = image-srcset(
    source,
    widths: target-widths,
    format: format,
    quality: quality,
  )
  let resolved-sizes = if sizes != auto {
    sizes
  } else if float != none {
    let desktop-w = if width != auto { _css-length(width) } else { "260px" }
    "(max-width: 600px) 100vw, " + desktop-w
  } else {
    let desktop-w = if width != auto { _css-length(width) } else { "632px" }
    "(max-width: 680px) 100vw, " + desktop-w
  }
  let fig-width = if width != auto {
    width
  } else if float == none {
    derived.width
  } else {
    auto
  }
  let figure-attrs = _figure-attrs(
    width: fig-width,
    mobile-max-width: derived.width,
    float: float,
  )
  let img-attrs = (
    src: derived.url,
    width: str(derived.width),
    height: str(derived.height),
    alt: alt,
    loading: "lazy",
    decoding: "async",
  )
  if target-widths.len() > 1 {
    img-attrs.insert("srcset", derived.srcset)
    img-attrs.insert("sizes", resolved-sizes)
  }
  let img-el = html.elem("img", attrs: img-attrs)
  _render-figure(img-el, full-url: derived.url, caption: caption, link-full: link-full, figure-attrs: figure-attrs)
}

/// Explicitly stop text from wrapping around a preceding floated image.
#let img-clear() = html.div(class: "img-clear")[]

/// Place two blocks side by side in a CSS grid on desktop (stacking on mobile).
/// Great for pairing a tall image with a code block so their edges align cleanly.
#let side-by-side(
  left,
  right,
  right-width: 240,
  cols: auto,
  align: "start",
) = {
  let grid-cols = if cols != auto {
    cols
  } else {
    "minmax(0, 1fr) minmax(0, " + _css-length(right-width) + ")"
  }
  html.div(
    class: "side-by-side",
    style: "--sbs-cols: " + grid-cols + "; --sbs-align: " + align + ";",
  )[
    #html.div(class: "side-by-side-col")[#left]
    #html.div(class: "side-by-side-col")[#right]
  ]
}

/// Framed, horizontally scrollable monospace table card with an optional header caption.
#let table-wrap(caption: none, body) = html.elem("figure", attrs: (class: "table-card"))[
  #if caption != none {
    html.elem("figcaption", attrs: (class: "table-header"))[#caption]
  }
  #html.div(class: "table-scroll")[#body]
]

/// Responsive 16:9 YouTube embed.
#let youtube(id, title: "YouTube video") = html.div(class: "video-wrapper")[
  #html.elem(
    "iframe",
    attrs: (
      src: "https://www.youtube.com/embed/" + id,
      title: title,
      loading: "lazy",
      allow: "accelerometer; autoplay; clipboard-write; encrypted-media; gyroscope; picture-in-picture; web-share",
      allowfullscreen: "",
    ),
  )
]
