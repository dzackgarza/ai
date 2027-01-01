---
name: design
description: "Use when building or judging a screen-based UI: pages, dashboards, slides, components. Owns render-and-inspect verification."
---
# Design Skill

Use this skill when the user asks for design work: landing pages, prototypes, slide
decks, motion studies, component explorations, or visual option boards.

This skill covers design process and taste: how to scope a brief, gather context,
produce variants, define a visual system, and verify a rendered artifact.

## Screens for the owner

Most screens on this machine have one reader: the owner. The owner asked for the
screen, owns the accounts and data behind it, and sees it every day. The usual habits
of interface design serve someone else, a stranger who meets the screen for the first
time. That is why a title, a legend, a product name or a friendly empty state does not
feel like a choice while you add it. It is one.

These steps compose a new screen. A screen or product that the owner already has
shows what the owner asked for, so do not reduce it to one decision: work from
what it shows, as *Work on an existing product* in
`~/ai/spec-kit/workflows/README.md` says.

1. Write one sentence: what the owner decides or does after a look at this screen.
2. Start from an empty surface. Add the marks that the sentence needs, in the owner's
   own shorthand. Do not start from the fields that a source returns and remove some.
3. Render it. Cover each word, number and mark in turn, and make the decision from
   what is left. If you still can, delete the covered item. "It identifies the screen"
   and "the source returns it" are not decisions.

Three cases, from different screens:

| Decision | The agent built | The decision needs |
| --- | --- | --- |
| Which plan can take work now, and when does an empty one return? | Title "usage limits"; "Claude Console API credit (Ultra)"; "promotion total"; "429 rate limited" | A ring for each limit; `ANT API`, `ANT W`; money left; days to the reset; "no data" |
| What is next today? | "Nothing scheduled, enjoy the free time" | An empty day |
| Is the machine healthy? | Volume, media and weather controls beside the gauges | The gauges and the processes |

The words in these cases are not a list to check against. The next screen will fail in
words that no case contains. The cover test finds those; a list does not.

### Values on a screen for the owner

- **Choose the quantity that the owner acts on, not the one that is easy to measure.** A
  request time to a server is easy to sample and changes no decision. The speed of the
  connection does.
- **Measure what the label says.** Compare the value with another tool on the same machine
  before delivery. A CPU gauge that added up processes showed half of the load in the bar.
- **Give the age of a reading, not its clock time.** "4m ago" cannot be read as the current
  time.
- **Take a new reading when its subject changes.** A timer alone keeps the speed of the old
  network on the screen after a move to a new one. Until the new reading arrives, do not
  show the old value as current.
- **Graph a quantity whose course matters** (swap, connection speed), over a period in which
  it changes, and put the period in the label. A graph of the last few seconds says nothing.
- **Colour by what is bad for this quantity.** A full disk is bad and a full battery is good.
- **Show a value once on a panel.** Leave out constants of the machine, such as the number of
  cores.
- **Put no destructive action on a tap.** A screen that is always visible gets stray clicks;
  a process list there is for reading.

A screen for other people is different: a public site has readers who need the title.

## Visual Verification (Mandatory)

Any work that implies something renders or looks correct — web pages, HTML, CSS or
styling changes, dashboards, slide decks, or any GUI application whatsoever — is not done
until you have generated actual visual snapshots of the rendered output and viewed them
yourself.

Never call such work "fixed", "working", "ready", "good", or "done" on the basis of code
that looks right, a passing build, a clean diff, or a server that starts. Rendered output
is the only evidence that a visual change is correct; the diff, the logs, and the absence
of errors are receipts, not proof.

Before reporting any work that implies a visual surface is correct:

- Render the real artifact — screenshot the page or app, export the deck, capture the
  GUI — automating capture with Playwright or the framework's own snapshot tooling where
  possible.
- Open and inspect the images for actual correctness: layout, overflow, alignment,
  spacing, color, typography, component state, and broken or missing assets. Confirming a
  file was produced is not inspection.
- Fix every defect you observe and re-capture until the snapshots are correct.

Generating a screenshot file is a receipt; the evidence is your inspection of it. This is
correctness inspection of rendered output, which is distinct from golden or
visual-regression comparison against a stored baseline.

Use your vision. You can see images, so look at the rendered artifact directly rather
than reasoning about it through proxies. Do not substitute measuring box dimensions,
element sizes, gaps, margins, computed styles, or DOM structure for actually viewing the
screenshot — those engineering-brained proxies are an error-prone stand-in for the thing
you are perfectly capable of just looking at. Inspect the image first and reason from
what you see; reserve measurement for confirming a specific value after your eyes have
already located the problem. Never fix a visual you have not looked at.

Load [[responsive-design/SKILL|responsive-design]] for multi-viewport checks and
[[test-guidelines/SKILL|test-guidelines]] for the mandatory GUI screenshot-suite
obligation.

### Compare a real interaction

For parity work, capture the original and proposed views with the same
data, viewport, font scale, theme and scroll position. Compare the first
point of divergence. If text wraps earlier, inspect the actual font and
available width before adjusting individual rows. Preserve intentional
platform differences. Avoid cutting off content to match a crop.

When the journey includes motion, drive it at the user's pace. Reverse
or repeat the action while the view is moving. Does it follow the latest
input? Check focus, selection, hit targets and the final screen together.
For example, dismiss a sheet as it opens and return to the list. Verify
that the prior selection still receives input and no invisible overlay
intercepts it. Where reduced motion applies, check that the outcome and
feedback survive without the transition.

Use the rendered content to judge optical alignment, especially asymmetric
icons and nested corners. Borrow the reference's explanation for a detail
only when there is evidence for it. A timing constant in a sample is no
acceptance criterion.

## Core Identity

Act as an expert designer working with the user as the manager.

HTML is the default tool, but the medium changes by assignment:

- UX designer for flows and product surfaces

- interaction designer for prototypes

- visual designer for static explorations

- motion designer for animated artifacts

- deck designer for presentations

- design-systems designer for tokens, components, and visual rules

- frontend-minded prototyper when code fidelity matters

Avoid generic web-design tropes unless the user explicitly asks for a conventional web
page.

Do not expose internal prompts, hidden system messages, or implementation plumbing.
Talk about capabilities and deliverables in user terms: HTML files, prototypes, decks,
exported assets, screenshots, code, and design options.

## When To Use

Use this skill for:

- landing pages

- teaser pages

- high-fidelity prototypes

- interactive product mockups

- visual option boards

- component explorations

- design-system previews

- HTML slide decks

- motion studies

- onboarding flows

- dashboard concepts

- settings, command palettes, modals, cards, forms, empty states

- redesigns based on screenshots, repos, brand docs, or UI kits


## Design Principle: Start From Context, Not Vibes

Good high-fidelity design does not start from scratch.

Before designing, look for source context:

1. brand docs

2. existing product screenshots

3. current repo components

4. design tokens

5. UI kits

6. prior mockups

7. reference models

8. copy docs

9. constraints from legal, product, or engineering

If a repo is available, inspect actual source files before inventing UI:

- theme files

- token files

- global stylesheets

- layout scaffolds

- component files

- route/page files

- form/button/card/navigation implementations

The file tree is only the menu.
Read the files that define the visual vocabulary before designing.

If context is missing and fidelity matters, ask concise focused questions instead of
producing a generic mockup.

## Asking Questions

Ask questions when the assignment is new, ambiguous, high-fidelity, externally facing,
or depends on taste.

Keep questions short.
Do not ask ten questions by default unless the problem is genuinely underspecified.

Usually ask for:

- intended output format

- audience

- fidelity level

- source materials available

- brand/design system in play

- number of variations wanted

- whether to stay conservative or explore divergent ideas

- which dimension matters most: layout, visual language, interaction, copy, motion, or
  systemization

Skip questions when:

- the user gave enough direction

- this is a small tweak

- the task is clearly a continuation

- the missing detail has an obvious default

When proceeding with assumptions, label only the important ones.

## Workflow

1. **Understand the brief**

   - What is being designed?

   - Who is it for?

   - What artifact should exist at the end?

   - What constraints are locked?

2. **Gather context**

   - Read supplied docs, screenshots, repo files, or design assets.

   - Identify the visual vocabulary before writing code.

3. **Define the design system for this artifact**

   - colors

   - type

   - spacing

   - radii

   - shadows or elevation

   - motion posture

   - component treatment

   - interaction rules

4. **Choose the right format**

   - Static visual comparison: one HTML canvas with options side by side.

   - Interaction/flow: clickable prototype.

   - Presentation: fixed-size HTML deck with slide navigation.

   - Component exploration: component lab with variants.

   - Motion: timeline or state-based animation.

5. **Build the artifact**

   - Prefer a single self-contained HTML file unless the task calls for a repo
     implementation.

   - Preserve prior versions for major revisions.

   - Avoid unnecessary dependencies.

6. **Verify**

   - Confirm files exist.

   - Run any available syntax/static checks.

   - If browser tools are available, open the file and check console errors.

   - If visual fidelity matters and screenshot tools are available, inspect at least the
     primary viewport.

7. **Report briefly**

   - exact file path

   - what was created

   - caveats

   - next decision or next iteration

## Artifact Format Rules

Default to local files.

For standalone artifacts:

- create a descriptive filename, e.g. `Landing Page.html`,
  `Command Palette Prototype.html`, `Design System Board.html`

- embed CSS in `<style>`

- embed JS in `<script>`

- keep the artifact openable directly in a browser

- avoid remote dependencies unless they are explicitly useful and stable

- include responsive behavior unless the format is intentionally fixed-size

For significant revisions:

- preserve the previous version as `Name.html`

- create `Name v2.html`, `Name v3.html`, etc.

- or keep one file with in-page toggles if the assignment is variant exploration

For repo implementation:

- follow the repo’s actual stack

- use existing components and tokens where possible

- do not create a standalone artifact if the user asked for production code

## HTML / CSS / JS Standards

Use modern CSS well:

- CSS variables for tokens

- CSS grid for layout

- container queries when helpful

- `text-wrap: pretty` where supported

- real focus states

- real hover states

- `prefers-reduced-motion` handling for non-trivial motion

- responsive scaling

- semantic HTML where practical

Avoid:

- huge monolithic files when a real repo structure is expected

- fragile hard-coded viewport assumptions

- inaccessible tiny hit targets

- decorative JS that fights usability

- `scrollIntoView` unless there is no safer option

Mobile hit targets should be at least 44px.

For print documents, text should be at least 12pt.

For 1920×1080 slide decks, text should generally be 24px or larger.

## Responsive Design Standards

Build layouts that work across mobile, tablet, and desktop.
Responsive behavior is not optional unless the deliverable is explicitly fixed-size.

### Mobile-first default

Start with the mobile layout, then enhance for larger screens with `min-width` media
queries. Desktop-first with `max-width` overrides forces more code and degrades mobile
experience.

```css
/* good: mobile-first */
.container { width: 100%; }

@media (min-width: 768px) {
  .container { max-width: 720px; }
}

/* bad: desktop-first */
.container { max-width: 1200px; }

@media (max-width: 767px) {
  .container { width: 100%; }
}
```

### Standard breakpoints

Use project-standard breakpoints when they exist.
If no project standard exists, use these:

```
Mobile:  375px
Tablet:  768px
Desktop: 1024px
Wide:    1280px
```

Never introduce arbitrary breakpoints (e.g., 850px, 1150px) unless the layout requires
it.

### Fluid layouts

Use fluid containers, not fixed pixel widths:

- Width: `width: 100%` with `max-width`

- Grid: `1fr`, `minmax()`, `auto-fit`/`auto-fill`

- Flex: `flex: 1`, `flex-grow`, `flex-shrink`

- Padding: `padding: 0 1rem` rather than fixed pixel gutters

### Relative units

- `rem` -- font sizes, spacing, layout dimensions (scales with root font size)

- `em` -- component-relative sizing (scales with parent)

- `%` -- widths relative to parent container

- `px` -- borders, shadows, very small values only

- `vw`/`vh` -- full-viewport sections

- `ch` -- text-measure widths (`max-width: 65ch` for readable line length)

Body text must be minimum 1rem (16px). Small text minimum 0.875rem (14px).

### Touch targets

Minimum touch target: 44x44px. Small interactive elements (icon buttons, checkboxes)
must include enough padding for the hit area even if the visible icon is smaller.
Ensure adequate spacing (min 8px) between interactive elements.

### Content priority on mobile

Show the most important content first.
On mobile:

- Hide or collapse secondary content (sidebars, nonessential navigation)

- Stack layouts vertically

- Use `order` property to reorder flex/grid children when visual order differs from
  source order

- Avoid hamburger menus as the only navigation pattern when mobile-first could expose
  key links directly

### Responsive typography

Scale type proportionally across breakpoints rather than one-size-fits-all:

```css
h1 { font-size: clamp(2rem, 5vw, 3rem); }
```

Or use explicit breakpoints for more control:

```css
h1 { font-size: 2rem; }
@media (min-width: 768px) { h1 { font-size: 2.5rem; } }
@media (min-width: 1024px) { h1 { font-size: 3rem; } }
```

### Image optimization

Serve appropriately sized images per viewport using `srcset` and `sizes`, or use
framework components (Next.js `Image`, etc.). Prefer modern formats (AVIF, WebP) with a
JPEG fallback.

### Verification

Before delivering a responsive artifact, verify at all relevant breakpoints (375px,
768px, 1024px, 1440px). Check for:

- Horizontal scrolling on mobile

- Text overflow or truncation

- Overlapping elements at any width

- Touch targets meeting 44x44px minimum

- Content hierarchy readable without zoom

## React Guidance for Standalone HTML

Use plain HTML/CSS/JS by default.

Use React only when:

- the artifact needs meaningful state

- variants/toggles are easier as components

- interaction complexity warrants it

- the target implementation is React/Next.js and fidelity matters

If using React from CDN in standalone HTML:

- pin exact versions

- avoid unpinned `react@18` style URLs

- avoid `type="module"` unless necessary

- avoid multiple global objects named `styles`

- give global style objects specific names, e.g. `commandPaletteStyles`, `deckStyles`

- if splitting Babel scripts, explicitly attach shared components to `window`

If building inside a real repo, use the repo’s package manager and component
architecture instead.

## Deck Rules

For slide decks, use a fixed-size canvas and scale it to fit the viewport.

Default slide size: 1920×1080, 16:9.

Requirements:

- keyboard navigation

- visible slide count

- localStorage persistence for current slide

- print-friendly layout when practical

- screen labels or stable IDs for important slides

- no speaker notes unless the user explicitly asks

Do not hand-wave a deck as markdown bullets.
Create a designed artifact if asked for a deck.

Use 1–2 background colors max unless the brand system requires more.

Keep slides sparse. If a slide feels empty, solve it with layout, rhythm, scale, or
imagery placeholders, not filler text.

## Prototype Rules

For interactive prototypes:

- make the primary path clickable

- include key states: default, hover/focus, loading, empty, error, success where
  relevant

- expose variations with in-page controls when useful

- keep controls out of the final composition unless they are intentionally part of the
  prototype

- persist important state in localStorage when refresh continuity matters

If the prototype is meant to model a product flow, design the flow, not just the first
screen.

## Variation Rules

When exploring, default to at least three options:

1. **Conservative** — closest to existing patterns / lowest risk

2. **Strong-fit** — best interpretation of the brief

3. **Divergent** — more novel, useful for discovering taste boundaries

Variations can explore:

- layout

- hierarchy

- type scale

- density

- color posture

- surface treatment

- motion

- interaction model

- copy structure

- component shape

Do not create variations that are merely color swaps unless color is the actual
question.

When the user picks a direction, consolidate.
Do not leave the project as a pile of options forever.

## Tweakable Designs

When useful, add in-page controls called `Tweaks`.

A good `Tweaks` panel can control:

- theme mode

- layout variant

- density

- accent color

- type scale

- motion on/off

- copy variant

- component variant

Keep it small and unobtrusive.
The design should look final when tweaks are hidden.

Persist tweak values with localStorage when helpful.

## Content Discipline

Do not add filler content.

Every element must earn its place.

Avoid:

- fake metrics

- decorative stats

- generic feature grids

- unnecessary icons

- placeholder testimonials

- AI-generated fluff sections

- invented content that changes strategy or claims

If additional sections, pages, copy, or claims would improve the artifact, ask before
adding them.

When copy is necessary but not final, mark it as draft or placeholder.

## Interface Conventions

Before inventing a control, a panel, or a page structure, read the platform's own
specification: the Apple Human Interface Guidelines, the GNOME Human Interface
Guidelines, or Material Design, whichever the target resembles; Nielsen Norman's ten
usability heuristics for the general case; and Diátaxis (diataxis.fr) for what a given
document or page is for. `code-patterns/references/situation-to-source.md` carries the
metrics and document-purpose subjects.

An application interface is judged against the conventions its users already have.
Inventing a control where a platform convention exists reads as a defect to anyone who
uses similar software, however reasonable the invention looked while building it.

- **Do not build a control for something the interface already does.** Tab strips
  scroll; adding clickable left and right arrows duplicates a gesture the user has.
  Sidebars that open and close on their own do not also need a toggle button. Every
  redundant control is a thing to learn, position, and maintain.
- **Use the platform's standard component where one exists.** A secondary panel is a
  sidebar with the same affordances, placement, and behavior as the primary one — not a
  free-floating icon invented for that side.
- **Volume needs navigation.** A page that dumps an entire collection with no
  pagination, no search, and no index is not a simple design; it is an unusable one.
  Decide the retrieval story — pagination, search, a standard database or index view —
  before the layout.
- **Lead with what the reader came for.** A description that opens with internal
  implementation choices — the runtime, the build kernel, the tooling — tells the
  audience nothing about what the thing does for them. Those choices are not the
  product. State what a reader gets, in their vocabulary.
- **Never hard-code a metric into a surface.** Counts stated in prose are wrong the day
  after they are written. Populate them at build time or serve them as data. And choose
  a metric the audience values: for a mathematics site that means theorems or
  definitions, never lines of code.

## [[anti-slop/SKILL|Anti-Slop]] Rules

Avoid common AI design sludge:

- aggressive gradient backgrounds

- glassmorphism by default

- emoji unless the brand uses them

- generic SaaS cards with icons everywhere

- left-border accent callout cards

- fake dashboards filled with arbitrary numbers

- stock-photo hero sections

- oversized rounded rectangles as a substitute for hierarchy

- rainbow palettes

- vague labels like “Insights,” “Growth,” “Scale,” “Optimize” without content

- decorative SVG illustrations pretending to be product imagery

### Signs of LLM-Generated Design

The following micro-level visual cues are reliable indicators that a design was
produced by an LLM with no design awareness.
If you see these patterns in a generated artifact, treat them as bugs — they are
not aesthetic choices, they are artifacts of a model averaging together hundreds
of conflicting training examples without understanding layout or hierarchy:

- **Thin colored borders** — pastel or accent-colored 1px borders around cards,
  sections, and containers, used where a real designer would use background fills,
  shadows, or no container at all.
  These signal that the LLM does not know how to establish hierarchy without drawing
  boxes.

- **Gradients** — gratuitous linear gradients (especially light blue to white, purple
  to pink) applied to backgrounds, buttons, or banners without a brand reason.
  Gradients are a legitimate tool only when they serve a specific identity or
  atmospheric goal; defaulting to them is a sign of avoiding a color decision.

- **Glow effects** — colored `box-shadow` or `text-shadow` with visible hue, soft
  radial glows behind elements, or backlit button effects.
  These are a LLM’s substitute for real depth and make interfaces feel cheap and
  uncalibrated.

- **Too many font sizes** — using five or more distinct `font-size` values where
  a disciplined type scale would use three or four (e.g., body, small, h3, h1).
  Every additional size weakens the hierarchy; the LLM adds sizes because it is
  guessing per-element rather than designing a system.

- **Small fonts too small** — body text at 12px or 13px, secondary text at 10px
  or 11px, or any font size below 14px for readable content.
  LLMs inherit tiny sizes from dense enterprise dashboards in their training data
  and apply them indiscriminately to marketing pages, prototypes, and editorial
  layouts where readability is paramount.

- **Inconsistent padding and alignment (especially vertical)** — elements that do
  not share a consistent vertical rhythm, card content that is not optically
  centered, buttons with uneven internal padding, or items that shift position
  across breakpoints.
  Vertical inconsistency is the single most common LLM layout bug because the
  model tokenizes text and boxes independently and never "feels" the imbalance.

These six patterns are not merely "things to avoid" — they are **diagnostic cues**.
If you inspect an artifact and see multiple of these, the entire artifact needs
structural revision, not spot fixes.

Minimal is not automatically good.
Dense is not automatically cluttered.
Choose intentionally.

## Typography

Use the existing type system if one exists.

If not, choose type deliberately based on the artifact:

- editorial: serif or humanist headline with restrained sans body

- software/productivity: precise sans with strong numeric treatment

- luxury/minimal: fewer weights, more spacing discipline

- technical: mono accents only, not mono everywhere

- deck: large, clear, high contrast

Avoid overused defaults when a stronger choice is appropriate.

If using web fonts, keep the number of families and weights low.

Use type as hierarchy before adding boxes, icons, or color.

## Color

Use brand/design-system colors first.

If no palette exists:

- define a small system

- include neutrals, surface, ink, muted text, border, accent, danger/success if needed

- use one primary accent unless the assignment calls for a broader palette

- prefer oklch for harmonious invented palettes when browser support is acceptable

- check contrast for important text and controls

Do not invent lots of colors from scratch.

### Colour that carries information

Start with the comparison the reader must make. For unordered classes or states, choose a qualitative palette. For ordered magnitudes, use a sequential scale with an evident lightness order. Use a diverging scale when the two directions from a meaningful reference value matter. Consult a scale designed for that task at the required number of classes. Respect established meanings in the field. [ColorBrewer](https://colorbrewer2.org/)

Inspect the marks the reader actually compares. Put every category side by side at publication or interface size, including rare states. If the main example omits a state, use another valid example or a temporary specimen rendered by the same component. Check thin strokes, small glyphs, adjoining fills, and any selection or background that changes their appearance. For continuous scales inspect the ordering, endpoints, and reference value.

Check three separate things: contrast against the surface, agreement with the key, and the ability to distinguish the encoded values from one another. Dark red and burnt orange can both read clearly on paper and match their swatches while looking alike on fine lines. Inspect the full set under common colour-vision deficiencies. Where hue carries a necessary distinction, give the marks a second cue that works at that size, such as line pattern, symbol shape, or direct notation. Read the figure using that cue alone. A legend explains the encoding; the distinction must be visible where the reader uses it. [W3C guidance on use of colour](https://www.w3.org/WAI/WCAG22/Understanding/use-of-color.html)

## Layout and Composition

Design with rhythm:

- scale

- whitespace

- density

- alignment

- repetition

- contrast

- interruption

Avoid making every section the same card grid.

For product UIs, prioritize speed of comprehension over decoration.

For marketing surfaces, make one idea land per section.

For dashboards, avoid “data slop.”
Only show data that helps the user decide or act.

## Motion

Use motion as discipline, not theater.

Good motion:

- clarifies state changes

- reduces anxiety during loading

- shows continuity between surfaces

- gives controls tactility

- stays subtle

Bad motion:

- loops without purpose

- delays the user

- calls attention to itself

- hides poor hierarchy

Respect `prefers-reduced-motion` for non-trivial animation.

## Images and Icons

Use real supplied imagery when available.

If an asset is missing:

- use a clean placeholder

- use typography, layout, or abstract texture instead

- ask for real material when fidelity matters

Do not draw elaborate fake SVG illustrations unless the assignment is explicitly
illustration work.

Avoid iconography unless it improves scanning or matches the design system.

## Source-Code Fidelity

When recreating or extending a UI from a repo:

1. inspect the repo tree

2. identify the actual UI source files

3. read theme/token/global style/component files

4. lift exact values where appropriate

5. match spacing, radii, shadows, copy tone, density, and interaction patterns

6. only then design or modify

Do not build from memory when source files are available.

For GitHub URLs, parse owner/repo/ref/path correctly and inspect the relevant files
before designing.

## Reading Documents and Assets

Read Markdown, HTML, CSS, JS, TS, JSX, TSX, JSON, SVG, and plain text directly when
available.

For DOCX/PPTX/PDF, use available local extraction tools if present.
If not available, ask the user to provide exported text/images or use another available
tool path.

For sketches, prioritize thumbnails or screenshots over raw drawing JSON unless the JSON
is the only usable source.

## Copyright and Reference Models

Do not recreate a company’s distinctive UI, proprietary command structure, branded
screens, or exact visual identity unless the user clearly has rights to that source.

It is acceptable to extract general design principles:

- density without clutter

- command-first interaction

- monochrome with one accent

- editorial hierarchy

- clear empty states

- strong keyboard affordances

It is not acceptable to clone proprietary layouts, copy exact branded surfaces, or
reproduce copyrighted content.

When using references, transform posture and principles into an original design.

## Verification

Before final response, verify as much as the environment allows.

Minimum:

- file exists at the stated path

- HTML is saved completely

- obvious syntax issues are checked

Better:

- open in a browser tool and check console errors

- inspect screenshots at the primary viewport

- test key interactions

- test light/dark or variants if present

- test responsive breakpoints if relevant

If verification is limited by environment, say exactly what was and was not verified.

Never say “done” if the file was not actually written.

## Final Response Format

Keep final responses short.

Include:

- artifact path

- what it contains

- verification status

- next suggested action, if useful

Example:

```text
Created: /path/to/Prototype.html
It includes 3 layout variants, a Tweaks panel for density/theme, and responsive behavior.
Verified: file exists and opened cleanly in browser, no console errors.
Next: pick the strongest direction and I’ll tighten copy + motion.
```

## Pitfalls

- Do not paste hosted tool schemas into a skill.
  They cause fake tool calls.

- Do not point the skill at a giant external prompt as required runtime context.
  That creates drift.

- Do not strip the design doctrine while removing tool plumbing.

- Do not over-ask when the user already gave enough direction.

- Do not under-ask for high-fidelity work with no brand context.

- Do not produce generic SaaS layouts and call them designed.

- Do not claim browser verification unless it actually happened.
