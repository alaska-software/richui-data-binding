//////////////////////////////////////////////////////////////////////
///
/// <summary>
/// DashboardForm - an XbpHTMLWindow showing live KPI cards and a
/// regional-sales panel, built with Sciter/Reactor, Sciter's own
/// React-like component model: script describes markup as JSX
/// (HTML-like syntax written directly in script) instead of building
/// strings or DOM nodes by hand. The page polls `View.getStats()` on a
/// timer; Sciter exposes this object's EXPORTED methods to the page's
/// script as a global `View`, and converts the DataObject
/// ::getStats() returns into a plain JS object automatically - no
/// JSON, no parsing. Building that snapshot, including every
/// derived value the page displays (trend deltas, the sales leader,
/// each bar's fill percentage, the sales total), is delegated to
/// DashboardDataMgr (see dashboard-data-mgr.prg); this class only owns
/// the page, the bridge to it, and the refresh cadence (::RefreshMs).
/// </summary>
///
/// <copyright>
/// Copyright 2026 Alaska Software. All rights reserved.
/// </copyright>
///
//////////////////////////////////////////////////////////////////////

#pragma library( "xppwui.lib" )

#include "appevent.ch"
#include "xbp.ch"
#include "common.ch"

/// <summary>
/// Builds its page in ::getFormDefinition() (and the three helpers
/// below it) and implements the bridge methods ::getStats(),
/// ::getRefreshMs() and ::setRefreshMs() that the page's script reaches
/// through `View`. ::RefreshMs is the single source of truth for the
/// refresh cadence: the script asks for it on every tick and the
/// header's drop-down changes it back, so native code holding a
/// reference to this window (a menu, a business rule, ...) could
/// change it too. ::Theme selects Aurora, Neo-brutalism or Linear,
/// and the theme drop-down rebuilds the page without replacing
/// ::DataMgr or changing ::RefreshMs.
/// </summary>
///
CLASS DashboardForm FROM XbpHTMLWindow
   PROTECTED:
   VAR RefreshMs
   VAR DataMgr
   VAR Theme
   METHOD getFormDefinition()
   METHOD getStyles()
   METHOD getAuroraStyles()
   METHOD getNeoBrutalismStyles()
   METHOD getLinearStyles()
   METHOD getComponents()
   METHOD getScript()

   EXPORTED:
   METHOD init()
   METHOD getStats()
   METHOD getRefreshMs()
   METHOD setRefreshMs( nMs )
   METHOD getTheme()
   METHOD setTheme( cTheme )
ENDCLASS


/// <summary>
/// Loads the page built by ::getFormDefinition(); its startup script
/// then starts the self-rescheduling poll loop that calls back into
/// ::getStats().
/// </summary>
///
METHOD DashboardForm:init()
  SUPER
  ::layoutAlign := XBPLAYOUT_LEFT+XBPLAYOUT_TOP+XBPLAYOUT_RIGHT+XBPLAYOUT_BOTTOM
  ::RefreshMs := 1000
  ::DataMgr   := DashboardDataMgr():new()
  ::Theme     := "aurora"
  ::setHTML( ::getFormDefinition() )
RETURN SELF


/// <summary>
/// Bridge target for `View.getStats()`, called on every poll tick.
/// Forwards to ::DataMgr:getStats() - the same instance every time, so
/// it can compare against its own previous snapshot for each KPI's
/// trend delta.
/// </summary>
///
METHOD DashboardForm:getStats()
RETURN ::DataMgr:getStats()


/// <summary>
/// Bridge target for `View.getRefreshMs()`, called by the poll loop
/// before every tick. Returns the current cadence in milliseconds.
/// </summary>
///
METHOD DashboardForm:getRefreshMs()
RETURN ::RefreshMs


/// <summary>
/// Bridge target for `View.setRefreshMs(ms)`, fired by the header's
/// interval drop-down.
/// </summary>
///
METHOD DashboardForm:setRefreshMs( nMs )
   ::RefreshMs := nMs
RETURN SELF


/// <summary>
/// Returns the active visual theme to the header's theme drop-down.
/// </summary>
///
METHOD DashboardForm:getTheme()
RETURN ::Theme


/// <summary>
/// Bridge target for `View.setTheme(theme)`. Rebuilds the page with the
/// selected stylesheet while keeping the same data manager and refresh
/// cadence, so the next poll continues without resetting the dashboard.
/// </summary>
///
METHOD DashboardForm:setTheme( cTheme )
   IF cTheme != "aurora" .AND. cTheme != "neo-brutalism" .AND. cTheme != "linear"
      RETURN SELF
   ENDIF
   ::Theme := cTheme
   ::setHTML( ::getFormDefinition() )
RETURN SELF


/// <summary>
/// Assembles the page from three independent pieces - ::getStyles()
/// (CSS), ::getComponents() (the Reactor components the page is built
/// from) and ::getScript() (the bridge wiring) - spliced with
/// StrTran() into this method's own skeleton (page structure and the
/// #header/#app mount points Reactor renders into). Kept apart so each
/// concern can be read and changed on its own. Returns the finished
/// markup for ::setHTML() in :init().
/// </summary>
///
METHOD DashboardForm:getFormDefinition()
   LOCAL cHTML

   TEXT INTO cHTML WRAP
   <html>
   <head>
      <style>
      ::STYLES
      </style>
   </head>
   <body>
      <div #header></div>
      <div #app></div>

      <script>
      ::COMPONENTS
      ::SCRIPT
      </script>
   </body>
   </html>
   ENDTEXT

   cHTML := StrTran( cHTML, "::STYLES", ::getStyles() )
   cHTML := StrTran( cHTML, "::COMPONENTS", ::getComponents() )
   cHTML := StrTran( cHTML, "::SCRIPT", ::getScript() )
RETURN cHTML


/// <summary>
/// Selects the stylesheet for ::Theme. All three themes use the same
/// page components and data flow; only their visual rules differ.
/// </summary>
///
METHOD DashboardForm:getStyles()
   IF ::Theme == "neo-brutalism"
      RETURN ::getNeoBrutalismStyles()
   ELSEIF ::Theme == "linear"
      RETURN ::getLinearStyles()
   ENDIF
RETURN ::getAuroraStyles()


/// <summary>
/// The Reactor components the page is built from - what a snapshot
/// looks like, never when it is fetched or redrawn (see ::getScript()
/// for that). Ordered for reading, not by dependency: Card, Bar and
/// Header first - the easiest to connect to what the page shows -
/// then Trend and Main, then the trickier helpers icon() and
/// IntervalPicker. A JS `function` declaration is hoisted, so a
/// component calling one defined further down (Card -> Trend/icon,
/// Header -> IntervalPicker) works regardless of this order.
/// Parameter objects are destructured with full names (kpi, region,
/// data), not single letters, so each component reads on its own
/// without tracing back to its caller. Returned as the bare function
/// declarations (no surrounding &lt;script&gt; tags) for
/// ::getFormDefinition() to splice in, right before ::getScript().
/// </summary>
///
METHOD DashboardForm:getComponents()
   LOCAL cComponents

   TEXT INTO cComponents WRAP
       // Card: one KPI tile.
       function Card({ kpi, index }) {
         return <div class={"card c" + (index % 4)}>
           <div class="icon">{icon(kpi.icon)}</div>
           <div class="value">{icon(kpi.prefixcp) + (kpi.prefixcp ? " " : "") + kpi.value}</div>
           <div class="label">{kpi.label}</div>
           <Trend delta={kpi.delta} />
         </div>;
       }

       // Bar: one region's row in the sales panel.
       function Bar({ region }) {
         return <div class="bar">
           <span class="name">{region.name}{region.leader ? " \u{1F3C6}" : ""}</span>
           <div class="track">
             <div class="fill" style={`width:${region.percent}%; --bar-color:${region.color};
                  background: linear-gradient(to right, ${region.color}88, ${region.color})`} />
           </div>
           <span class="num">{region.value}</span>
         </div>;
       }

       // Header: title bar, theme selection and the refresh interval.
       function Header() {
         return <header>
           <h1>{"\u{1F4CA} Dashboard"}</h1>
           <div class="controls">
             <ThemePicker />
             <IntervalPicker />
           </div>
         </header>;
       }

       // Trend: a KPI's change arrow/wording. delta already comes decided
       // from Xbase++ (DashboardDataMgr:getStats()) - falsy covers both "no
       // previous value yet" (first refresh) and "unchanged" (0), so there
       // is nothing left here to calculate, only to display.
       function Trend({ delta }) {
         if (!delta) return <div class="trend">{"\u25CF no change"}</div>;
         return <div class="trend">{delta > 0 ? `\u25B2 +${delta}` : `\u25BC ${delta}`}</div>;
       }

       // Main: the whole #app tree for one snapshot - a Card per KPI, a
       // Bar per region.
       function Main({ data }) {
         return <main>
           <div class="cards">
             {data.kpis.map((kpi, index) => <Card kpi={kpi} index={index} />)}
           </div>
           <div class="panel">
             <h3><span>Sales by region</span><span class="total">Total {data.salestotal}</span></h3>
             {data.sales.map(region => <Bar region={region} />)}
           </div>
         </main>;
       }

       // kpi.icon / kpi.prefixcp arrive as plain hex strings (e.g. "1F465"),
       // not as glyphs: DashboardDataMgr:getStats() cannot send a character
       // outside the native code page as literal text through the bridge,
       // so it sends the Unicode code point instead and this turns it back
       // into the actual glyph, entirely on the Sciter side.
       function icon(cp) {
         return cp ? String.fromCodePoint(parseInt(cp, 16)) : "";
       }

       const INTERVAL_CHOICES = [0.01, 0.05, 0.1, 0.5, 1, 2, 5, 10];

       // ThemePicker: rebuilds the page with the selected visual style.
       // View.getTheme() restores its value after the new page is loaded.
       function ThemePicker() {
         return <select class="theme"
                         onChange={e => View.setTheme(e.target.value)}>
           <option value="aurora">Aurora</option>
           <option value="neo-brutalism">Neo-brutalism</option>
           <option value="linear">Linear</option>
         </select>;
       }

       // IntervalPicker: the header's refresh-interval drop-down.
       function IntervalPicker() {
         // Neither <select value={...}> nor <option selected={...}> as a
         // JSX prop reliably preselects the right entry here: both are
         // reconciled while the <option> elements are still being built,
         // before the <select> has anything to match them against, so it
         // silently keeps showing its first option. The caller sets the
         // real, already-mounted DOM element's .value property instead
         // (see ::getScript()), a plain, well-defined operation with no
         // such ordering involved.
         return <select class="interval"
                         onChange={e => View.setRefreshMs(Math.round(parseFloat(e.target.value) * 1000))}>
           {INTERVAL_CHOICES.map(s => <option value={String(s)}>{s}s</option>)}
         </select>;
       }

   ENDTEXT
RETURN cComponents


/// <summary>
/// The bridge wiring: when and how the components in ::getComponents()
/// are fetched and redrawn, never what they look like. `View` is
/// Sciter's bridge back to this object - each `View.xxx(...)` below
/// calls the matching ::xxx() above. Renders the header once, then
/// starts the self-rescheduling poll loop defined below (see loop()
/// for why it reschedules itself instead of a fixed interval).
/// Returned as the bare script body for ::getFormDefinition() to
/// splice in, right after ::getComponents().
/// </summary>
///
METHOD DashboardForm:getScript()
   LOCAL cScript

   TEXT INTO cScript WRAP
       const header = document.$("#header");
       const app    = document.$("#app");

       // patch() (not content()) diffs the new tree against #app's
       // current DOM and updates only what actually changed, instead of
       // tearing down and rebuilding every card and bar on every tick.
       function render() {
         // Note: DTO member names appear as lowercase properties by
         // default. Because of this, the data in `data` can be 
         // successfully patched into the DOM, regardless of the casing 
         // used in method `:getStats()`.
         const data = View.getStats();
         app.patch(<div id="app"><Main data={data} /></div>);
       }

       // Self-rescheduling loop instead of a fixed setInterval: the delay
       // is re-read from View.getRefreshMs() before every tick, so a
       // change made on the Xbase++ side (here, via the header's
       // drop-down -> View.setRefreshMs()) takes effect on the very next
       // tick, not just at page load.
       function loop() {
         render();
         setTimeout(loop, View.getRefreshMs());
       }

       // The header - and its interval drop-down - is rendered exactly
       // once. Re-rendering a <select> while its popup is open closes the
       // popup (a new element replaces the one the popup was anchored
       // to), so it must never be part of the periodic render() above.
       header.content(<Header />);
       document.$("select.theme").value = View.getTheme();
       document.$("select.interval").value = String(View.getRefreshMs() / 1000);
       loop();
   ENDTEXT
RETURN cScript


/// <summary>
/// Aurora: glass-like surfaces over blurred color fields, with the
/// original multicolored gradients retained on the KPI data and bars.
/// </summary>
///
METHOD DashboardForm:getAuroraStyles()
   LOCAL cCSS

   TEXT INTO cCSS WRAP
       html   { background: #0b1020; }
       body   { font: 10pt system-ui; margin: 0; color: #e8ebf2;
                background:
                  radial-gradient(ellipse 330dip 240dip at 10% 0%, #6a4cff99, transparent),
                  radial-gradient(ellipse 300dip 260dip at 95% 20%, #e9408a66, transparent),
                  radial-gradient(ellipse 360dip 240dip at 55% 100%, #008fb966, transparent); }

       header { flow: horizontal; vertical-align: middle; padding: 14dip 18dip;
                background: linear-gradient(to right, #6a5cffbb, #ff5c8abb);
                border-bottom: 1dip solid rgba(255,255,255,0.15); color: white; }
       header h1 { margin: 0; font-size: 16pt; width: *; }
       .controls { flow: horizontal; vertical-align: middle; border-spacing: 8dip; }
       .controls > * { vertical-align: middle; }
       .theme, .interval { padding: 3dip 8dip; border-radius: 6dip;
                   border: 1dip solid rgba(255,255,255,0.25); background: rgba(20,18,45,0.55);
                   color: white; font-size: 8pt; }

       main   { padding: 18dip; flow: vertical; border-spacing: 18dip; }

       .cards { flow: horizontal-wrap; border-spacing: 12dip; }
       .card  { width: 150dip; padding: 12dip; border-radius: 12dip; color: white;
                border: 1dip solid rgba(255,255,255,0.25);
                box-shadow: 0 8dip 24dip rgba(0,0,0,0.35); }
       .c0    { background: linear-gradient(to bottom right, #00c6ff, #0072ff); }
       .c1    { background: linear-gradient(to bottom right, #f7971e, #ffd200); }
       .c2    { background: linear-gradient(to bottom right, #11998e, #38ef7d); }
       .c3    { background: linear-gradient(to bottom right, #ee0979, #ff6a00); }
       .icon  { font-size: 18pt; }
       .value { font-size: 22pt; font-weight: bold; }
       .label { opacity: 0.85; }
       .trend { font-size: 9pt; font-weight: bold; margin-top: 4dip; }

       .panel { background: rgba(28,31,43,0.88); border-radius: 12dip; padding: 14dip;
                border: 1dip solid rgba(255,255,255,0.12);
                box-shadow: 0 8dip 24dip rgba(0,0,0,0.35); }
       .panel h3 { margin: 0 0 10dip 0; flow: horizontal; }
       .panel h3 span:first-child { width: *; }
       .total { color: #8f96ad; font-weight: normal; }

       .bar   { flow: horizontal; vertical-align: middle; border-spacing: 10dip; margin: 6dip 0; }
       .name  { width: 70dip; }
       .track { width: *; height: 14dip; background: #2a2e3d; border-radius: 7dip; }
       .fill  { height: 100%; border-radius: 7dip; }
       .num   { width: 50dip; text-align: right; font-weight: bold; }
   ENDTEXT
RETURN cCSS


/// <summary>
/// Neo-brutalism: thick black borders, offset hard shadows and loud,
/// unblended color blocks. Data bars retain solid region colors.
/// </summary>
///
METHOD DashboardForm:getNeoBrutalismStyles()
   LOCAL cCSS

   TEXT INTO cCSS WRAP
       html   { background: #f4efdf; }
       body   { font: 10pt system-ui; margin: 0; color: #151515; }

       header { flow: horizontal; vertical-align: middle; padding: 14dip 18dip;
                background: #ffdf3e; color: #151515; border-bottom: 4dip solid #151515; }
       header h1 { margin: 0; font-size: 16pt; font-weight: 900; width: *; }
       .controls { flow: horizontal; vertical-align: middle; border-spacing: 8dip; }
       .controls > * { vertical-align: middle; }
       .theme, .interval { padding: 1dip 8dip; border-radius: 0;
                   border: 2dip solid #151515; background: #ffffff; color: #151515;
                   font-size: 8pt; font-weight: 800; box-shadow: 4dip 4dip 0 #151515; }

       main   { padding: 18dip; flow: vertical; border-spacing: 18dip; }

       .cards { flow: horizontal-wrap; border-spacing: 12dip; }
       .card  { width: 142dip; padding: 9dip 12dip; border: 4dip solid #151515;
                border-radius: 0; color: #151515; box-shadow: 7dip 7dip 0 #151515; }
       .c0    { background: #4dc9f6; }
       .c1    { background: #ffdf3e; }
       .c2    { background: #65e572; }
       .c3    { background: #ff75a0; }
       .icon  { font-size: 18pt; }
       .value { font-size: 22pt; font-weight: 900; }
       .label { font-weight: 800; }
       .trend { font-size: 9pt; font-weight: 900; margin-top: 4dip; }

       .panel { background: #ffffff; border: 3dip solid #151515; border-radius: 0;
                padding: 11dip; box-shadow: 8dip 8dip 0 #151515; }
       .panel h3 { margin: 0 0 10dip 0; flow: horizontal; font-weight: 900; }
       .panel h3 span:first-child { width: *; }
       .total { color: #151515; font-weight: 800; }

       .bar   { flow: horizontal; vertical-align: middle; border-spacing: 10dip; margin: 6dip 0; height: 14dip; }
       .name  { width: 70dip; font-weight: 800; }
       .track { width: *; height: 14dip; background: #ffffff;
                border: 2dip solid #151515; border-radius: 0; }
       .fill  { height: 12dip; border-radius: 0; background: var(--bar-color) !important; }
       .num   { width: 50dip; text-align: right; font-weight: 900; }
   ENDTEXT
RETURN cCSS


/// <summary>
/// Linear: near-black surfaces, restrained one-pixel borders and one
/// blue accent. No gradients, rounded cards or decorative shadows.
/// </summary>
///
METHOD DashboardForm:getLinearStyles()
   LOCAL cCSS

   TEXT INTO cCSS WRAP
       html   { background: #09090b; }
       body   { font: 10pt system-ui; margin: 0; color: #d4d4d8; }

       header { flow: horizontal; vertical-align: middle; padding: 14dip 18dip;
                background: #101012; color: #fafafa; border-bottom: 1px solid #27272a; }
       header h1 { margin: 0; font-size: 15pt; font-weight: 600; width: *; }
       .controls { flow: horizontal; vertical-align: middle; border-spacing: 8dip; }
       .controls > * { vertical-align: middle; }
       .theme, .interval { padding: 4dip 8dip; border-radius: 3dip;
                   border: 1px solid #3f3f46; background: #18181b; color: #d4d4d8; font-size: 8pt; }
       .theme:hover, .interval:hover { border-color: #3b82f6; }
       .theme:focus, .interval:focus { border-color: #3b82f6; outline: none; }

       main   { padding: 18dip; flow: vertical; border-spacing: 18dip; }

       .cards { flow: horizontal-wrap; border-spacing: 12dip; }
       .card  { width: 150dip; padding: 12dip; border: 1px solid #27272a;
                border-radius: 4dip; background: #111113; color: #fafafa; box-shadow: none; }
       .c0, .c1, .c2, .c3 { background: #111113; }
       .card:hover { border-color: #3b82f6; }
       .icon  { font-size: 18pt; color: #3b82f6; }
       .value { font-size: 22pt; font-weight: 600; }
       .label { color: #a1a1aa; }
       .trend { font-size: 9pt; font-weight: 500; color: #3b82f6; margin-top: 4dip; }

       .panel { background: #111113; border: 1px solid #27272a; border-radius: 4dip;
                padding: 14dip; box-shadow: none; }
       .panel h3 { margin: 0 0 10dip 0; flow: horizontal; color: #fafafa; font-weight: 600; }
       .panel h3 span:first-child { width: *; }
       .total { color: #a1a1aa; font-weight: normal; }

       .bar   { flow: horizontal; vertical-align: middle; border-spacing: 10dip; margin: 6dip 0; }
       .name  { width: 70dip; color: #d4d4d8; }
       .track { width: *; height: 8dip; background: #27272a; border-radius: 2dip; }
       .fill  { height: 100%; border-radius: 2dip; background: #3b82f6 !important; }
       .num   { width: 50dip; text-align: right; font-weight: 500; color: #fafafa; }
   ENDTEXT
RETURN cCSS
