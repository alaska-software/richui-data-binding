# Xbase++ RichUI for Desktop Data Binding Concepts

This project contains three self-contained samples showing how to bind **Xbase++ 
business logic to a Sciter-rendered UI** (Xbase++ RichUI). The interface is styled 
with HTML/CSS and runs natively without a browser or server. The UI in all three 
samples is not drawn with classic Xbase Parts but as an HTML/CSS/SVG page, hosted 
in an `XbpHTMLWindow` and rendered by Sciter. Each sample is a separate `.exe` 
target built from `project.xpj`:

| Sample | Folder | Target |
| --- | --- | --- |
| Sales Dashboard | `one-way-binding/` | `sales-dashboard.exe` |
| Customer Form | `two-way-form-binding/` | `customer-form.exe` |
| Machine Control | `two-way-multiple-binding/` | `machine-control.exe` |

Built executables are placed in `run/`. 

## The common pattern

In every sample, a `...Form` class derived from `XbpHTMLWindow` owns the page, which
is built as a plain HTML string and loaded with `:setHTML()` and a small set of 
`EXPORTED` bridge methods. Xbase++ exposes those methods to the page's script as 
a global `View` object, so `View.getXxx()` / `View.setXxx()` calls from JavaScript 
land directly on the Xbase++ object. A `DataObject` passed across that bridge in 
either direction is converted automatically to/from a plain JS object. No JSON
and no manual parsing is required. Member names are lowercased on the way across
by default, so script reads `state.maxspeed` even if Xbase++ assigned `oState:maxSpeed`.
This is controlled by `HTMLWindowSettings:dtoMemberCasing` (`"lower"`, `"upper"`
or `"notouch"`; default `"lower"`).

Each sample delegates the actual data (reading, writing, or simulating a live 
process) to a separate `...DataMgr` class, keeping "what the page shows" cleanly 
apart from "where the data comes from".

What differs between the three samples is the **direction and shape of the data 
binding**, which is exactly what each one is meant to teach.

---

## 1. Sales Dashboard — one-way binding

![Sales Dashboard](sales-dashboard.png)

A live sales dashboard with Key Performance Indicator (KPI) cards and a regional 
sales panel that refreshes itself automatically, at an interval the user can 
change from a header drop-down.

- **One-way binding (Xbase++ → UI):** the page polls `View.getStats()` on a self-rescheduling
  timer. Nothing it displays is ever sent back, the only value flowing the other way is the
  chosen refresh interval set via `View.setRefreshMs()`.
- Built with **Sciter/Reactor (JSX)**: the page is composed from small components
  (`Card`, `Bar`, `Trend`, `Header`, ...) and redrawn with `patch()`, which diffs against the
  current DOM instead of rebuilding it on every tick.

**What you learn**: how to hand a freshly computed `DataObject` snapshot across the bridge on
every refresh, let derived values (trend deltas, leader, bar percentages, totals) be
calculated once in Xbase++ so the page can simply render them, and how to work around the
single-byte bridge by sending Unicode code points as hex text instead of glyphs.

---

## 2. Customer Form — two-way binding

![Customer Form](customer-form.png)

A classic data-entry form that loads one customer record into a HTML form and writes the
edited record back to Xbase++ when the user saves.

- **Two-way binding, whole-record:** `View.getCustomer()` fills `form.value` once at
  startup; `View.saveCustomer(form.value)` sends the entire edited object back in a single
  round trip, with when clicking the Save button-click, or when pressing Ctrl-S.
- Plain **HTML form fields** (`<input>`, `<input|number>`, `<input|email>`, `<select>`,
  `<button|checkbox>`) bound purely by matching `name` attributes to `DataObject` members.
  No JavaScript framework is involved.

**What you learn**: the minimal load/save round trip for a single record, how to write
a bridge method per each user action (`getCustomer` / `saveCustomer` / `cancel`), and 
wiring keyboard shortcuts (Ctrl-S, Esc) through the same `View` bridge.

---

## 3. Machine Control — two-way, continuous binding

![Machine Control](machine-control.png)

A simulated spindle control panel: live speed, temperature and load readouts update
continuously. The operator sets a speed setpoint and can start, stop or reset the drive, 
and an overtemperature trip is shown as a fault state.

- **Two-way, continuous binding:** state flows Xbase++ → page on every poll tick
  (`View.getState()`, every 200 ms), independently of commands flowing page → Xbase++
  immediately as they happen (`setSpeed` / `start` / `stop` / `reset`). These two bindings 
  run at their own pace, not as one request/response pair.
- Combines **Reactor signals** (`speed`, `temp`, `load`, `fault`, ...) driving plain JSX
  tiles with **Canvas-painted `Element` components** (`Spindle`, `TempTrend`) for animated,
  continuously repainted graphics.

**What you learn**: the confirm-and-adopt pattern (the page shows the clamped setpoint value
Xbase++ actually accepted, not what it locally requested), and keeping all threshold/warn/alarm 
decisions in Xbase++ so the page only ever renders an already-decided state.

---

## Building and running

Each sample is an independent target of `project.xpj`:

```
two-way-form-binding\customer-form.exe
one-way-binding\sales-dashboard.exe
two-way-multiple-binding\machine-control.exe
```

Build a target from the Project Explorer in the Xbase++ Workbench (or use `pbuild` on the 
commandline) and run the resulting executable from the `run` folder. Each example opens its own 
top-level `XbpDialog` with the sample's RichUI page filling the entire client area.
