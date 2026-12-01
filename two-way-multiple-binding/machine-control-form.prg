//////////////////////////////////////////////////////////////////////
///
/// <summary>
/// MachineControlForm - a Sciter/Reactor (JSX) based HTML dashboard
/// (XbpHTMLWindow subclass) that shows a single spindle's live speed,
/// temperature and load, lets the operator set a speed setpoint and
/// start/stop/reset the drive, and reflects an overtemperature trip
/// as a fault state. The page polls `View.getState()` at a fixed
/// interval, which Sciter routes directly to the EXPORTED method
/// below; the setpoint and the Start/Stop/Reset commands cross the
/// bridge the other way, as `View.setSpeed()`/`View.start()`/
/// `View.stop()`/`View.reset()`. Advancing the simulated drive by one
/// step on every poll - the ramp, the temperature curve, the trip, and
/// the warn/alarm classification of temperature and load - is
/// delegated to MachineDataMgr (see machine-data-mgr.prg); this class
/// only owns the page and the bridge to it.
/// </summary>
///
/// <copyright>
/// Copyright 2026 Alaska Software. All rights reserved.
/// </copyright>
///
//////////////////////////////////////////////////////////////////////
#include "xbp.ch"

#pragma library( "xppwui.lib" )

#include "appevent.ch"
#include "xbp.ch"
#include "common.ch"


/// <summary>
/// HTML/Sciter dashboard for one machine/spindle. Hosts the markup
/// from :getFormDefinition() and exposes :getLimits()/:getState()/
/// :setSpeed()/:start()/:stop()/:reset() to the page's script as
/// `View.getLimits()` etc.
/// </summary>
///
CLASS MachineControlForm FROM XbpHTMLWindow
   PROTECTED:
   VAR DataMgr
   METHOD getFormDefinition()
   METHOD getStyles()
   METHOD getComponents()
   METHOD getSpindle()
   METHOD getTempTrend()
   METHOD getScript()

   EXPORTED:
   METHOD init()
   METHOD getLimits()
   METHOD getState()
   METHOD setSpeed( nRpm )
   METHOD start()
   METHOD stop()
   METHOD reset()
ENDCLASS


/// <summary>
/// Standard XbpHTMLWindow construction, followed by loading the page
/// markup built by :getFormDefinition(). The page's own startup script
/// (see :getScript()) then starts its self-rescheduling `poll()` loop,
/// which calls back into :getState() right away and again every
/// POLL_MS thereafter.
/// </summary>
///
METHOD MachineControlForm:init()
  SUPER
  ::layoutAlign := XBPLAYOUT_LEFT+XBPLAYOUT_TOP+XBPLAYOUT_RIGHT+XBPLAYOUT_BOTTOM
  ::DataMgr := MachineDataMgr():new()
  ::setHTML( ::getFormDefinition() )
RETURN SELF


/// <summary>
/// Bridge target for `View.getLimits()`, called once at startup before
/// any component needing a limit is built. Forwards to
/// ::DataMgr:getLimits() (see there for why this is the single source
/// of truth for ::MaxSpeed/::TempWarn/::TempTrip).
/// </summary>
///
METHOD MachineControlForm:getLimits()
RETURN ::DataMgr:getLimits()


/// <summary>
/// Bridge target for `View.getState()`, called by the poll loop in
/// ::getScript(). Forwards to ::DataMgr:getState() - the same instance
/// every call, so the ramp/temperature/fault state persists across
/// polls - and returns its DataObject {:speed, :temp, tempLevel, :load,
/// :loadLevel, :running, :fault, :setpoint} for Sciter to convert into a
/// plain JS object and hand to the page's signals.
/// </summary>
///
METHOD MachineControlForm:getState()
   // Note: DTO member names automatically arrive as lowercase in
   // JavaScript by default (see HTMLWindowSettings:dtoMemberCasing).
RETURN ::DataMgr:getState()


/// <summary>
/// Bridge target for `View.setSpeed(rpm)`, fired whenever the +/-100
/// or a preset button changes the desired speed. Returns the value
/// ::DataMgr actually accepted (clamped to the machine's own limits),
/// so the page can adopt it as the confirmed setpoint immediately
/// instead of trusting its own unclamped request.
/// </summary>
///
METHOD MachineControlForm:setSpeed( nRpm )
RETURN ::DataMgr:setSpeed( nRpm )


/// <summary>
/// Bridge target for the page's `View.start()` call (Start button).
/// </summary>
///
METHOD MachineControlForm:start()
   ::DataMgr:start()
RETURN SELF


/// <summary>
/// Bridge target for the page's `View.stop()` call (Stop button).
/// </summary>
///
METHOD MachineControlForm:stop()
   ::DataMgr:stop()
RETURN SELF


/// <summary>
/// Bridge target for the page's `View.reset()` call (Reset button,
/// shown only while a fault is active).
/// </summary>
///
METHOD MachineControlForm:reset()
   ::DataMgr:reset()
RETURN SELF


/// <summary>
/// Assembles the page from five independent pieces - ::getStyles()
/// (CSS), ::getComponents() (the plain JSX components), ::getSpindle()
/// and ::getTempTrend() (the two Canvas-painted visuals) and
/// ::getScript() (the state signals and bridge wiring, spliced in last
/// since it is the one piece that actually calls anything) - spliced
/// with StrTran() into this method's own skeleton. Kept apart so each
/// concern can be read and changed on its own. Returns the finished
/// markup for ::setHTML() in :init().
/// </summary>
///
METHOD MachineControlForm:getFormDefinition()
   LOCAL cHTML

   TEXT INTO cHTML WRAP
   <html>
   <head>
     <style>
     ::STYLES
     </style>
   </head>
   <body>
     <script type="module">
     ::COMPONENTS
     ::SPINDLE
     ::TEMPTREND
     ::SCRIPT
     </script>
   </body>
   </html>
   ENDTEXT

   cHTML := StrTran( cHTML, "::STYLES", ::getStyles() )
   cHTML := StrTran( cHTML, "::COMPONENTS", ::getComponents() )
   cHTML := StrTran( cHTML, "::SPINDLE", ::getSpindle() )
   cHTML := StrTran( cHTML, "::TEMPTREND", ::getTempTrend() )
   cHTML := StrTran( cHTML, "::SCRIPT", ::getScript() )
RETURN cHTML


/// <summary>
/// The page's CSS: layout, the header/state pill, the three readout
/// tiles and their gauge/warn/alarm coloring, the setpoint/command
/// controls, and the spindle/trend graphics panels. Returned as a bare
/// block of rules (no surrounding &lt;style&gt; tags) for
/// ::getFormDefinition() to splice into the page skeleton.
/// </summary>
///
METHOD MachineControlForm:getStyles()
   LOCAL cCSS

   TEXT INTO cCSS WRAP
       html { background: #e8ebef; }
       body { font: 10pt system-ui; margin: 0; color: #1f2733; }

       /* layout */
       header   { flow: horizontal; vertical-align: middle; padding: 12dip 18dip;
                  background: white; border-bottom: 1dip solid #d3d8df; }
       header h1 { margin: 0; font-size: 14pt; font-weight: 600; width: *; }
       main     { padding: 18dip; flow: vertical; border-spacing: 14dip; }
       .tiles   { flow: horizontal; border-spacing: 14dip; }
       .panel   { background: white; border: 1dip solid #d3d8df; padding: 14dip; }
       .tile    { width: *; border: 2dip solid #dfe3e8; }   /* fixed width: states only recolor */

       /* state pill */
       .pill    { padding: 4dip 12dip; font-weight: bold; font-size: 9pt; letter-spacing: 1dip; }
       .pill.running { background: #1f9d5c; color: white; }
       .pill.stopped { background: #dde1e7; color: #4a5361; }
       .pill.fault   { background: #d63b40; color: white; }

       /* readouts */
       .title   { color: #6b7483; font-size: 9pt; text-transform: uppercase; }
       .big     { font-size: 28pt; font-weight: 600; margin: 4dip 0; }
       .unit    { font-size: 11pt; color: #6b7483; font-weight: normal; }
       .sub     { font-size: 9pt; color: #6b7483; margin-top: 6dip; }
       .sub.set { color: #1f6fd1; }
       .tile .sub { line-height: 1.25em; height: 2.5em; overflow: hidden; }

       /* gauge */
       .track   { position: relative; height: 8dip; background: #e3e7ec; }
       .fill    { height: 100%; }
       .fill.ok    { background: #3d8bf0; }
       .fill.warn  { background: #e8961c; }
       .fill.alarm { background: #d63b40; }
       .marker  { position: absolute; top: -4dip; width: 2dip; height: 16dip; background: #1f2733; }

       /* controls */
       .controls { padding: 10dip 14dip; }
       .row     { flow: horizontal; vertical-align: middle; border-spacing: 8dip; margin-top: 6dip; }
       .setval  { width: 72dip; text-align: right; font-size: 11pt; font-weight: 600; color: #1f6fd1; }
       button   { padding: 5dip 12dip; border: 1dip solid #ccd2da; font-weight: 600;
                  background: #f3f5f8; color: #1f2733; }
       button:hover    { background: #e9edf2; }
       button.preset   { min-width: 46dip; }
       button.preset.active { border-color: #1f6fd1; color: #1f6fd1; }
       button.cmd      { width: 110dip; height: 28dip; font-size: 10pt; border: none; }
       button.start    { background: #1f9d5c; color: white; }
       button.stop     { background: #d63b40; color: white; }
       button.reset    { background: #e8961c; color: white; }
       button:disabled { opacity: 0.35; }

       /* graphics panels */
       .visuals { flow: horizontal; border-spacing: 14dip; }
       .spindle-panel { width: 200dip; }
       .trend-panel   { width: *; }
       .spindle { width: 150dip; height: 150dip; margin: 8dip * 0 *; }
       .trend   { width: *; height: 150dip; margin-top: 8dip; }
       .head    { flow: horizontal; }
       .head .title { width: *; }

       /* tile states: the whole card goes solid orange/red, not just a
          tinted gauge - an operator should catch this without reading
          the number */
       .tile.warn      { background: #e8961c; border-color: #e8961c; }
       .tile.alarm     { background: #d63b40; border-color: #d63b40; }
       .title.warn, .title.alarm,
       .unit.warn,  .unit.alarm  { color: rgba(255,255,255,0.85); }
       .big.warn,   .big.alarm   { color: white; }
       .sub.warn,   .sub.alarm   { color: white; font-weight: 600; }
       .tile.warn .track, .tile.alarm .track { background: rgba(255,255,255,0.3); }
       .tile.warn .fill,  .tile.alarm .fill  { background: white; }

       /* trend legend */
       .legend         { font-size: 8pt; margin-left: 12dip; }
       .legend.warn    { color: #b86e00; }
       .legend.alarm   { color: #d63b40; }
   ENDTEXT
RETURN cCSS


/// <summary>
/// The Reactor components the page is built from - what a snapshot
/// looks like, never how it gets there (see ::getScript() for that).
/// Plain JSX-returning functions only; the two Canvas-painted class
/// components live in ::getSpindle()/::getTempTrend() instead, since
/// painting themselves is a materially different technique. Header,
/// the three Tiles and Controls read already-decided values from the
/// signals ::getScript() declares; App assembles all of them into the
/// page. Returned as the bare function declarations for
/// ::getFormDefinition() to splice in first.
/// </summary>
///
METHOD MachineControlForm:getComponents()
   LOCAL cComponents

   TEXT INTO cComponents WRAP
       const pct = (value, max) => Math.max(0, Math.min(100, 100 * value / max));

       function gauge(percent, level, markerPercent) {
         return <div class="track">
           <div class={"fill " + level} style={`width:${percent}%`} />
           {markerPercent !== undefined
             ? <div class="marker" style={`left:${markerPercent}%`} />
             : []}
         </div>;
       }

       // Header: state pill (stopped/running/fault) plus the title.
       function Header() {
         const state = fault.value ? "fault" : running.value ? "running" : "stopped";
         return <header>
           <h1>Machine 01</h1>
           <span class={"pill " + state}>{state.toUpperCase()}</span>
         </header>;
       }

       // Tile: shared readout card for Speed/Temperature/Load - title,
       // big value+unit, gauge (optional marker), sub line. `level`
       // ("ok"/"warn"/"alarm") always colors the gauge fill; `emphasize`
       // additionally turns the whole card solid orange/red (used for
       // temperature and load - an operational concern worth an
       // unmistakable signal, unlike Speed, which has no alert concept).
       function Tile({ title, value, unit, percent, level = "ok", marker, sub, subClass, emphasize }) {
         const alert = emphasize && level !== "ok" ? " " + level : "";
         return <div class={"panel tile" + alert}>
           <div class={"title" + alert}>{title}</div>
           <div class={"big" + alert}>{value} <span class={"unit" + alert}>{unit}</span></div>
           {gauge(percent, level, marker)}
           <div class={"sub" + alert + (subClass ? " " + subClass : "")}>{sub}</div>
         </div>;
       }

       function SpeedTile() {
         // the gauge marker and the "Setpoint" readout use the confirmed
         // value Xbase++ echoes back, not the locally-held button state
         return <Tile title="Speed" value={speedAct.value} unit="rpm"
                      percent={pct(speedAct.value, MAX_SPEED)}
                      marker={pct(setpoint.value, MAX_SPEED)}
                      sub={"Setpoint " + setpoint.value + " rpm"} subClass="set" />;
       }

       function TempTile() {
         const level = tempLevel.value;
         // the level already encodes "stays alarm until reset, even
         // while cooling down" (MachineDataMgr:getState() forces it for
         // as long as a fault is active) - no need to check `fault` here too
         const message =
           level === "alarm" ? `Trip - cool below ${TEMP_WARN} ${DEG_C}, then Reset` :
           level === "warn"  ? "High temperature - reduce speed" :
                               `Warn ${TEMP_WARN} ${DEG_C} / Trip ${TEMP_TRIP} ${DEG_C}`;
         return <Tile title="Temperature" value={temp.value.toFixed(1)} unit={DEG_C}
                      percent={pct(temp.value, 100)} level={level} sub={message} emphasize={true} />;
       }

       function LoadTile() {
         return <Tile title="Load" value={load.value} unit="%"
                      percent={load.value} level={loadLevel.value} sub="Spindle motor" emphasize={true} />;
       }

       // Controls: speed setpoint (steppers + presets) and Start/Stop/Reset.
       function Controls() {
         return <div class="panel controls">
           <div class="title">Speed setpoint</div>
           <div class="row">
             <button onClick={() => step(-100)}>-100</button>
             {PRESETS.map(p =>
               <button class={"preset" + (speedSet.value === p ? " active" : "")}
                       onClick={() => setSpeed(p)}>{p}</button>)}
             <button onClick={() => step(100)}>+100</button>
             <span class="setval">{speedSet.value + " rpm"}</span>
           </div>
           <div class="row">
             {fault.value
               ? <button class="cmd reset" onClick={() => View.reset()}>Reset</button>
               : <button class="cmd start" disabled={running.value} onClick={() => View.start()}>Start</button>}
             <button class="cmd stop" disabled={!running.value} onClick={() => View.stop()}>Stop</button>
           </div>
         </div>;
       }

       // App: the whole page - header, the three tiles, the spindle and
       // trend panels, and the controls panel.
       function App() {
         return <div>
           <Header />
           <main>
             <div class="tiles">
               <SpeedTile />
               <TempTile />
               <LoadTile />
             </div>
             <div class="visuals">
               <div class="panel spindle-panel">
                 <div class="title">Spindle</div>
                 <Spindle />
               </div>
               <div class="panel trend-panel">
                 <div class="head">
                   <span class="title">Temperature trend</span>
                   <span class="legend warn">{`- - Warn ${TEMP_WARN} ${DEG_C}`}</span>
                   <span class="legend alarm">{`- - Trip ${TEMP_TRIP} ${DEG_C}`}</span>
                   <span class="legend">Last 60 s</span>
                 </div>
                 <TempTrend />
               </div>
             </div>
             <Controls />
           </main>
         </div>;
       }
   ENDTEXT
RETURN cComponents


/// <summary>
/// The spindle visual: a Canvas-painted Reactor `Element` (not a plain
/// JSX function like ::getComponents()'s) because it animates
/// continuously - it must keep turning even while the speedAct/fault
/// signals aren't changing between polls, when nothing else would ask
/// for a repaint. Repaints on an unconditional clock instead (`hasRaf`
/// picks requestAnimationFrame when this Sciter build exposes one,
/// falling back to a 16 ms timer). Returned as the bare class
/// declaration for ::getFormDefinition() to splice in.
/// </summary>
///
METHOD MachineControlForm:getSpindle()
   LOCAL cSpindle

   TEXT INTO cSpindle WRAP
       const hasRaf = typeof requestAnimationFrame === "function";

       class Spindle extends Element {
         angle   = 0;
         last    = 0;
         running = false;

         componentDidMount() {
           this.paintContent = this.paint;
           this.running = true;
           // repaint loop (see ::getSpindle() for why it's unconditional)
           if (hasRaf) {
             const frame = () => {
               if (!this.running) return;
               this.requestPaint();
               this.rafId = requestAnimationFrame(frame);
             };
             this.rafId = requestAnimationFrame(frame);
           } else {
             this.timerId = setInterval(() => this.requestPaint(), 16);
           }
         }
         componentWillUnmount() {
           this.running = false;
           if (this.rafId !== undefined && typeof cancelAnimationFrame === "function") cancelAnimationFrame(this.rafId);
           if (this.timerId !== undefined) clearInterval(this.timerId);
         }

         render() { return <div class="spindle" />; }

         paint(gfx) {
           const [w, h] = this.state.box("dimension", "inner");
           const cx = w / 2, cy = h / 2, r = Math.min(w, h) / 2 - 3;
           const rpm = speedAct.value;

           // advance the angle by elapsed time (visual speed, not real rpm);
           // ::last is refreshed on every tick, running or not, so there is
           // never a stale timestamp to produce a jump once rpm goes from
           // zero back to positive
           const now = Date.now();
           const dt  = this.last ? (now - this.last) / 1000 : 0;
           this.last = now;
           this.angle = (this.angle + rpm / MAX_SPEED * VISUAL_RPS * 2 * Math.PI * dt) % (2 * Math.PI);

           const color = fault.value ? "#d63b40" : rpm > 0 ? "#3d8bf0" : "#9aa2b0";

           // housing
           gfx.fillStyle = "#f3f5f8";
           gfx.beginPath(); gfx.arc(cx, cy, r, 0, 2 * Math.PI); gfx.fill();
           gfx.strokeStyle = color; gfx.lineWidth = 3;
           gfx.beginPath(); gfx.arc(cx, cy, r, 0, 2 * Math.PI); gfx.stroke();

           // rotating spokes
           gfx.save();
           gfx.translate(cx, cy);
           gfx.rotate(this.angle);
           gfx.lineWidth = 8; gfx.lineCap = "butt";
           for (let k = 0; k < 3; k++) {
             gfx.beginPath(); gfx.moveTo(0, 0); gfx.lineTo(r - 14, 0); gfx.stroke();
             gfx.rotate(2 * Math.PI / 3);
           }
           gfx.restore();

           // hub
           gfx.fillStyle = color;
           gfx.beginPath(); gfx.arc(cx, cy, 9, 0, 2 * Math.PI); gfx.fill();
         }
       }
   ENDTEXT
RETURN cSpindle


/// <summary>
/// The temperature-trend visual: a Canvas-painted Reactor `Element`,
/// same reason as ::getSpindle() - but unlike the spindle, it only has
/// something new to draw when `tempHistory` grows, so an `effect()`
/// that repaints on that one signal is enough; no animation clock
/// needed. Returned as the bare class declaration for
/// ::getFormDefinition() to splice in.
/// </summary>
///
METHOD MachineControlForm:getTempTrend()
   LOCAL cTempTrend

   TEXT INTO cTempTrend WRAP
       class TempTrend extends Element {
         componentDidMount() {
           this.paintContent = this.paint;
           this.fx = effect(() => { tempHistory.value; this.requestPaint(); });
         }
         componentWillUnmount() { this.fx = null; }

         render() { return <div class="trend" />; }

         paint(gfx) {
           try { this.draw(gfx); }
           catch (e) { console.log("TempTrend paint failed:", e); }
         }

         draw(gfx) {
           const [w, h] = this.state.box("dimension", "inner");
           const T_MIN = 20, T_MAX = 100;
           const y  = value => h - (Math.max(T_MIN, Math.min(T_MAX, value)) - T_MIN) / (T_MAX - T_MIN) * h;
           const dx = w / (HISTORY - 1);

           // limit lines, dashed by hand (labels are in the HTML legend)
           const limit = (value, color) => {
             gfx.strokeStyle = color; gfx.lineWidth = 1;
             gfx.beginPath();
             for (let x = 0; x < w; x += 8) {
               gfx.moveTo(x, y(value));
               gfx.lineTo(Math.min(x + 4, w), y(value));
             }
             gfx.stroke();
           };
           limit(TEMP_WARN, "#e8961c");
           limit(TEMP_TRIP, "#d63b40");

           // the curve, newest sample at the right edge
           const data = tempHistory.value;
           if (data.length < 2) return;
           const x0 = w - (data.length - 1) * dx;
           gfx.strokeStyle = "#3d8bf0"; gfx.lineWidth = 2;
           gfx.beginPath();
           gfx.moveTo(x0, y(data[0]));
           for (let i = 1; i < data.length; i++) gfx.lineTo(x0 + i * dx, y(data[i]));
           gfx.stroke();

           // current value marker, colored by level
           const last = data[data.length - 1];
           gfx.fillStyle = last >= TEMP_TRIP ? "#d63b40" : last >= TEMP_WARN ? "#e8961c" : "#3d8bf0";
           gfx.beginPath(); gfx.arc(w - 3, y(last), 4, 0, 2 * Math.PI); gfx.fill();
         }
       }
   ENDTEXT
RETURN cTempTrend


/// <summary>
/// The reactive state the components read from (the signal
/// declarations) and how it is kept current: one fetch of the
/// machine's limits at startup, `setSpeed()`/`step()` forwarding every
/// user-initiated speed change to Xbase++ and adopting whatever it
/// actually accepted, and a self-rescheduling `poll()` loop that
/// advances ::DataMgr by one step every POLL_MS and writes the result
/// into the signals - never what anything looks like (see
/// ::getComponents()/::getSpindle()/::getTempTrend() for that).
/// Returned as the bare script body for ::getFormDefinition() to
/// splice in last, after all three.
/// </summary>
///
METHOD MachineControlForm:getScript()
   LOCAL cScript

   TEXT INTO cScript WRAP
       const { signal, effect } = Reactor;

       // fetched once, before any component needing a limit is built -
       // see MachineDataMgr:getLimits() for why this is the single
       // source of truth instead of a locally hard-coded copy.
       // Note: DTO member/property names are automatically transformed to
       // lowercase by default (HTMLWindowSettings:dtoMemberCasing)!
       const { maxspeed: MAX_SPEED, tempwarn: TEMP_WARN, temptrip: TEMP_TRIP } = View.getLimits();

       const DEG_C      = "\u00B0C";
       const HISTORY    = 300;    // trend samples (60 s at 5 Hz)
       const VISUAL_RPS = 1.5;    // spindle turns per second shown at MAX_SPEED
       const POLL_MS    = 200;    // View.getState() poll interval

       // quick-set buttons, as fractions of MAX_SPEED (itself fetched
       // above, never hard-coded) instead of fixed rpm numbers that could
       // stop making sense if the limit ever changes
       const PRESETS = [0, 0.25, 0.5, 0.75, 1].map(f => Math.round(f * MAX_SPEED / 50) * 50);

       // user owned: the desired speed as last requested by a button, sent
       // to Xbase++ on every change via View.setSpeed() and immediately
       // corrected to whatever it actually accepted (clamped) - the
       // control itself never waits for a poll
       const speedSet = signal(Math.min(1500, MAX_SPEED));

       // machine owned: filled from View.getState() on every poll, never
       // written to from anywhere else on the page; tempLevel/loadLevel
       // are one of "ok"/"warn"/"alarm", already decided by MachineDataMgr
       // (see its own comments).
       const speedAct  = signal(0);
       const temp      = signal(25);
       const tempLevel = signal("ok");
       const load      = signal(0);
       const loadLevel = signal("ok");
       const running   = signal(false);
       const fault     = signal(null);
       const tempHistory = signal([]);

       // machine owned, confirmed: the setpoint Xbase++ has actually
       // recorded, echoed back on every poll (as `setpoint`) from the same
       // atomic snapshot as the rest of the state. Only the readout in
       // SpeedTile uses this, never the buttons in Controls, so a poll
       // landing right after a click never fights what the operator just
       // pressed.
       const setpoint = signal(0);

       // setpoint -> Xbase++: forwarded on every user-initiated change,
       // never derived or compared here - View.setSpeed() only clamps and
       // records it, MachineDataMgr:getState() does the ramping. The
       // control adopts the value actually accepted as its own new
       // position, so it can never show a request Xbase++ didn't agree to.
       function setSpeed(rpm) {
         speedSet.value = View.setSpeed(rpm);
       }
       function step(delta) {
         setSpeed(Math.max(0, Math.min(MAX_SPEED, speedSet.value + delta)));
       }

       document.body.append(<App />);

       // Xbase++ -> page: a self-rescheduling poll loop, the same pattern
       // as the dashboard sample's loop() - View.getState() advances
       // MachineDataMgr by one step and returns the new reading; this only
       // ever assigns it to signals, it never derives anything from it.
       function poll() {
         // Note: DTO member/property names are automatically transformed to
         // lowercase by default (HTMLWindowSettings:dtoMemberCasing)!
         const state = View.getState();
         speedAct.value  = state.speed;
         temp.value      = state.temp;
         tempLevel.value = state.templevel;
         load.value      = state.load;
         loadLevel.value = state.loadlevel;
         running.value   = state.running;
         fault.value     = state.fault;
         setpoint.value  = state.setpoint;
         tempHistory.value = tempHistory.value.slice(-(HISTORY - 1)).concat([state.temp]);
         setTimeout(poll, POLL_MS);
       }

       // send the initial desired setpoint and adopt whatever Xbase++
       // actually accepted as the confirmed button state, before the
       // first poll - the same round trip setSpeed() does on every later change
       speedSet.value = View.setSpeed(speedSet.value);
       poll();
   ENDTEXT
RETURN cScript
