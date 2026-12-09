// Reusable content components (replacing Zola shortcodes).

#import "@tola/address:0.0.0": asset-url
#import "@tola/image:0.0.0": image-metadata, image-srcset

#let _source-prefix = "/static/web-assets/"
#let _asset-prefix = "/assets/"
#let _images-dir = "images/"

/// Normalize an image reference into a path relative to `static/web-assets/`.
/// Accepts a bare filename (`"photo.webp"`), a published asset URL
/// (`"/assets/images/photo.webp"`), or a source path (`"/static/web-assets/images/photo.webp"`).
#let _normalize-web-asset-rel(src) = {
  if src.starts-with(_source-prefix) {
    src.slice(_source-prefix.len())
  } else if src.starts-with("static/web-assets/") {
    src.slice("static/web-assets/".len())
  } else if src.starts-with(_asset-prefix) {
    src.slice(_asset-prefix.len())
  } else if src.starts-with("assets/") {
    src.slice("assets/".len())
  } else if src.starts-with("/images/") {
    src.slice(1)
  } else if src.starts-with("images/") {
    src
  } else if not src.starts-with("/") {
    _images-dir + src
  } else {
    none
  }
}

#let _to-asset-url(src) = {
  if type(src) != str {
    return asset-url(src)
  }
  let rel = _normalize-web-asset-rel(src)
  asset-url(if rel != none { _asset-prefix + rel } else { src })
}

#let _to-source-path(src) = {
  if type(src) != str {
    return src
  }
  let rel = _normalize-web-asset-rel(src)
  if rel != none { _source-prefix + rel } else { src }
}

#let _css-length(val) = if type(val) == int or type(val) == float {
  str(val) + "px"
} else {
  str(val)
}

#let _figure-attrs(
  width: auto,
  mobile-max-width: none,
  float: none,
  base-class: "image-box",
  var-prefix: "img",
) = {
  let cls = if float == none {
    base-class
  } else if float == "left" {
    base-class + " " + base-class + "--left"
  } else if float == "right" {
    base-class + " " + base-class + "--right"
  } else {
    panic("float must be none, \"left\", or \"right\"")
  }
  let styles = ()
  if width != auto and width != none {
    styles.push("--" + var-prefix + "-max-w: " + _css-length(width) + ";")
  }
  if mobile-max-width != none {
    styles.push("--" + var-prefix + "-mobile-max-w: " + _css-length(mobile-max-width) + ";")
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
      title: "View in gallery",
      aria-haspopup: "dialog",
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

#let _is-passthrough-image(src) = {
  if type(src) != str {
    return false
  }
  let lower = lower(src)
  lower.ends-with(".svg") or lower.ends-with(".gif")
}

#let _resolve-format(src, format) = {
  if format != auto {
    return format
  }
  if type(src) == str and lower(src).ends-with(".png") {
    "png"
  } else {
    "webp"
  }
}

/// Display an image inside a framed figure with responsive `srcset` previews by default
/// and a gallery link pointing to the full-size original asset.
/// Accepts a filename (`"photo.webp"`), asset URL (`"/assets/images/photo.webp"`),
/// source path (`"/static/web-assets/images/photo.webp"`), or `path("...")`.
/// Pass `responsive: false` to serve the original static asset untouched (automatic for `.svg`/`.gif`).
/// Use `float: "left"` or `float: "right"` (placed right before the paragraph) to reflow text around the image.
#let img-box(
  source,
  width: auto,
  widths: (480, 720, 1360),
  sizes: auto,
  format: auto,
  quality: 80,
  responsive: true,
  alt: "",
  caption: none,
  link-full: true,
  float: none,
) = {
  if not responsive or _is-passthrough-image(source) {
    let href = _to-asset-url(source)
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
    return _render-figure(img-el, full-url: href, caption: caption, link-full: link-full, figure-attrs: figure-attrs)
  }

  let resolved-source = _to-source-path(source)
  let resolved-format = _resolve-format(resolved-source, format)
  let meta = image-metadata(resolved-source)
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
    resolved-source,
    widths: target-widths,
    format: resolved-format,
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
  let full-url = if type(source) == str { _to-asset-url(source) } else { derived.url }
  _render-figure(img-el, full-url: full-url, caption: caption, link-full: link-full, figure-attrs: figure-attrs)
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

#let _media-origin = "https://media.plamper.org/"

#let _to-media-url(src) = {
  if type(src) != str {
    return src
  }
  if src.starts-with("https://") or src.starts-with("http://") or src.starts-with("/") {
    src
  } else {
    _media-origin + src
  }
}

#let _video-mime-type(src) = {
  let clean = lower(src).split("?").first().split("#").first()
  if clean.ends-with(".webm") {
    "video/webm"
  } else if clean.ends-with(".mp4") or clean.ends-with(".m4v") {
    "video/mp4"
  } else if clean.ends-with(".mov") {
    "video/quicktime"
  } else if clean.ends-with(".ogv") or clean.ends-with(".ogg") {
    "video/ogg"
  } else {
    none
  }
}

/// Display a self-hosted HTML5 `<video>` inside a framed figure matching `img-box`.
/// `source` accepts a URL or bare filename (resolved against `https://media.plamper.org/`),
/// or an array of URLs / `(src: ..., type: ...)` dictionaries for multi-format fallbacks.
#let video-box(
  source,
  poster: none,
  media-type: auto,
  preload: "metadata",
  controls: true,
  playsinline: true,
  autoplay: false,
  loop: false,
  muted: false,
  width: auto,
  float: none,
  caption: none,
  gallery: true,
) = {
  let entries = if type(source) == array { source } else { (source,) }
  let source-els = entries.map(entry => {
    let raw-src = if type(entry) == dictionary { entry.src } else { entry }
    let resolved-src = _to-media-url(raw-src)
    let mime = if type(entry) == dictionary and "type" in entry {
      entry.type
    } else if media-type != auto {
      media-type
    } else {
      _video-mime-type(resolved-src)
    }
    let attrs = (src: resolved-src)
    if mime != none {
      attrs.insert("type", mime)
    }
    html.elem("source", attrs: attrs)
  })

  let video-attrs = (width: "100%")
  if controls { video-attrs.insert("controls", "") }
  if playsinline { video-attrs.insert("playsinline", "") }
  if autoplay { video-attrs.insert("autoplay", "") }
  if loop { video-attrs.insert("loop", "") }
  if muted { video-attrs.insert("muted", "") }
  if preload != none { video-attrs.insert("preload", preload) }
  if poster != none { video-attrs.insert("poster", _to-media-url(poster)) }

  let figure-attrs = _figure-attrs(
    width: width,
    float: float,
    base-class: "video-box",
    var-prefix: "video",
  )
  if not gallery {
    figure-attrs.insert("data-gallery", "false")
  }

  figure(
    kind: "video-box",
    supplement: [Video],
    numbering: "1",
    caption: if caption != none { caption },
    {
      metadata(figure-attrs)
      html.div(class: "video-frame")[
        #html.elem("video", attrs: video-attrs)[
          #for el in source-els { el }
        ]
      ]
    },
  )
}
