# <Tool name> — decision log

Each decision has what we chose, why, and what we rejected. Don't reopen one without new
facts. If it changes, edit the entry and add the date and reason. All decisions below are
from <YYYY-MM-DD> unless marked otherwise.

## D1 — <Topic>: <the choice, in a few words>
- **Chosen:** <what>.
- **Why:**
  - <Reason>.
- **Catch:** <the cost or the open question>.
- **Rejected:**
  - **<Alternative>:** <why not>.

## D2 — Versions
- **Chosen:** until 1.0.0, milestone N ships as `0.N.0`, with `0.N.x` patches between
  milestones. 1.0.0 is the MVP: the daily-use milestone done, no new features in it. From 1.0.0
  on, plain semver. `versionCode` rises with every build, never repeats.
- **Why:** every milestone is a version you can install and point at.
