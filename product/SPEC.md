# <Tool name> — product spec

What the tool does, screen by screen. Written for design: what each screen shows and
why, not how it is built (see `ARCHITECTURE.md`). Decisions and their reasons live in
`DECISIONS.md`.

## Principles
- **One job:** <the job>. <What it deliberately doesn't do: no feeds, no …>.
- **Black & white only.** The LP3 display is greyscale, so weight, size, line style and icons
  carry all meaning. <What grey is used for, if anything.>
- **<The headline>.** <The one thing that is largest on screen, and where.>
- **No pull-back mechanics.** <Anything the tool does unasked, and why it serves the user.
  Usually: nothing.>

## Visual language (used on every screen)
<!-- Every recurring element and how it looks, so screens stay consistent. -->
| Element | Look | Notes |
|---|---|---|
| <Element> | <Shape, weight, icon> | <When it appears> |

## Flow
```
<Initial screen> ──► <Screen> ──► <Screen>
       │
       └── <Settings, side screens>
```

## 1. <Initial screen> (the screen the tool opens on)
<!-- What's on it, top to bottom. What each tap does. Empty, loading and error states, with
their exact copy. What it remembers between opens. -->
- <Item>

## 2. <Screen>
- <Item>

## Out of v1 (see `ROADMAP.md`)
<Things people will ask for that v1 won't do.>
