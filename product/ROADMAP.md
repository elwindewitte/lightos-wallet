# <Tool name> — roadmap

Each milestone ships as its own version: M1 as 0.1.0, M2 as 0.2.0, and so on. When the
daily-use milestone is done, that is 1.0.0, the MVP. Each milestone should end runnable on the
LightOS emulator (`docs/system_app/`), with `./gradlew :tool:check` green.

## Milestones
| # | Milestone | Done when |
|---|---|---|
| M0 | **Plan** (this) | `product/` docs and the CLAUDE.md scope agreed. |
| M1 | **<Smallest useful slice>** — to release as 0.1.0 | The package is renamed from `com.thelightphone.sample`, and `lighttool.toml` has the id, label, permissions and capabilities. <What works.> Includes the early risk spikes. |
| M2 | **<Next slice>** — to release as 0.2.0 | <What works.> |
| M<n> | **Daily use** — fixes as 0.<n-1>.x, then 1.0.0 | Use it for real for a few weeks. Log every miss and fix or document it. When done, release 1.0.0 with no new features. |

<!-- Under each milestone as it's built: "M<N> notes (agreed <date>)" for plans made along the
way, and "M<N> leftovers" for what was left out or only tried on the emulator. -->

## After 1.0 (ideas, not agreed)
- <Idea>
