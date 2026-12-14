# DocumentDecoder

[![Test](https://github.com/noppefoxwolf/DocumentDecoder/actions/workflows/test.yml/badge.svg)](https://github.com/noppefoxwolf/DocumentDecoder/actions/workflows/test.yml)

A lightweight, fast HTML parser and `AttributedString` decoder written in pure Swift.

## Features

- **Pure Swift HTML Parser**: Parses HTML documents into an `HTMLNode` tree using direct UTF-8 byte scanning with zero external dependencies.
- **HTML Entity Decoding**: Decodes named, decimal, and hexadecimal HTML character references (`&amp;`, `&#39;`, `&#x1F600;`, etc.).
- **CSS-style Querying**: Traverse and inspect elements with `querySelector(_:)`, `querySelectorAll(_:)`, `getAttribute(_:)`, `hasClass(_:)`, `classList`, `innerHTML`, and `outerHTML`.
- **AttributedString Conversion**: `DocumentDecoderFoundation` converts HTML into `Foundation.AttributedString` with support for links, headings, inline formatting (`strong`, `em`, `u`, `s`, `code`, `pre`), and custom attributes (`ellipsis`, `invisible`, `html`).
- **Swift 6 & Cross-Platform**: `Sendable` support, compatible with iOS, macOS, and Linux.

## Requirements

- Swift 6.1+
- iOS 17.0+ / macOS 14.0+ / Linux

## Installation

Add `DocumentDecoder` to your `Package.swift`:

```swift
dependencies: [
    .package(url: "https://github.com/noppefoxwolf/DocumentDecoder.git", from: "1.0.0")
]
```

Then add `DocumentDecoder` to your target dependencies:

```swift
.target(
    name: "YourTarget",
    dependencies: [
        .product(name: "DocumentDecoder", package: "DocumentDecoder")
    ]
)
```

## Usage

### Decoding to `HTMLNode`

```swift
import DocumentDecoder

let html = """
<div class="post">
    <p>Hello, <a href="https://example.com">world</a>!</p>
</div>
"""

let decoder = DocumentDecoder()
let document: HTMLNode = try decoder.decode(from: html)

if let link = document.querySelector("a") {
    print(link.getAttribute("href") ?? "") // "https://example.com"
    print(link.innerHTML)                 // "world"
}
```

### Decoding to `AttributedString`

```swift
import DocumentDecoder
import DocumentDecoderFoundation

let html = "<p>Hello, <strong>Swift</strong> &amp; <a href=\"https://example.com\">world</a>!</p>"

let decoder = DocumentDecoder()
let attributedText: AttributedString = try decoder.decode(from: html)

for run in attributedText.runs {
    if let htmlAttributes = run.html?.attributes {
        print("Link attributes:", htmlAttributes)
    }
    if let original = run.ellipsis {
        print("Truncated text:", original)
    }
    if let hidden = run.invisible {
        print("Invisible text:", hidden)
    }
}
```

## Modules

| Module | Description |
| --- | --- |
| `DocumentDecoder` | Core HTML parser, `HTMLNode` DOM tree, CSS-style selectors, and HTML entity decoder. |
| `DocumentDecoderFoundation` | `AttributedString` decoding extension and custom `AttributedStringKey` definitions (`HTMLAttribute`, `EllipsisAttribute`, `InvisibleAttribute`). |

## License

MIT License. See [LICENSE](LICENSE) for details.
