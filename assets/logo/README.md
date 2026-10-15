# Swarm header logo

Compact adaptation of the Swarm horror-poster wordmark, with the approved coral pixel character. All lettering is vector paths, not a font. The canvas is transparent. No dependencies or scripts.

## Files
- `swarm-logo.svg`: adaptive SVG, dark ink by default and cream ink with `prefers-color-scheme: dark`.
- `swarm-logo-on-light.svg`: fixed dark wordmark for light surfaces.
- `swarm-logo-on-dark.svg`: fixed cream wordmark for dark surfaces.
- `swarm-icon.svg`: character-only square icon.
- `swarm-logo-on-light.png` / `swarm-logo-on-dark.png`: transparent 1800 × 448 fallbacks.
- `preview.html`: examples at 168 px wide on both surfaces.

## Recommended: inline SVG for application themes
Paste the contents of `swarm-logo.svg` into your header's home link and use:

```css
.brand { display: inline-flex; width: 168px; flex: none; }
.brand > svg { display: block; width: 100%; height: auto; }
:root { --swarm-ink: #292521; --swarm-coral: #ca7c64; }
[data-theme="dark"] { --swarm-ink: #fff0c7; }
```

Use the theme selector actually present in your app (e.g. `.dark` instead of `[data-theme="dark"]`). The explicit CSS variable overrides the OS preference. The CSS variables cross into INLINE SVG only, not SVG loaded in an img tag.

## Simple img integration
For an OS-themed site:

```html
<img src="swarm-logo.svg" alt="Swarm" width="168" height="42">
```

For a manually themed application, switch the img src between `swarm-logo-on-light.svg` and `swarm-logo-on-dark.svg` with your existing theme state. The standalone adaptive SVG follows the browser's preferred color scheme, not arbitrary app classes.

Suggested size: 160–180 px wide (~40–45 px high). Avoid shrinking the complete wordmark below 140 px; use the icon alone for smaller slots. Keep the SVG aspect ratio. The preview backgrounds are not part of the logo.
