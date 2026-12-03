//////////////////////////////////////////////////////////////////////
///
/// <summary>
/// Stand-in for the reactor-dashboard sample's "data layer":
/// DashboardDataMgr is where a real application would pull live KPIs
/// and regional sales figures from. :getStats() hands back one
/// freshly randomized DataObject (via RandomInt()) every time it is
/// called, so the Reactor-based page (see dashboard-form.prg) has
/// something that visibly changes on every refresh, without a real
/// data source getting in the way.
/// Every value the page needs to DISPLAY but would otherwise have to
/// CALCULATE - the trend delta of a KPI, which region currently leads,
/// its bar's fill percentage, the sales total - is worked out here,
/// once, in Xbase++. The page only ever renders what this class hands
/// it; it never recomputes anything from raw numbers itself. That is
/// also why this is an instance now, not a stateless CLASS METHOD: a
/// trend delta needs last call's values to compare against, and this
/// is where that memory belongs - not in the page's script.
/// </summary>
///
/// <copyright>
/// Copyright 2026 Alaska Software. All rights reserved.
/// </copyright>
///
//////////////////////////////////////////////////////////////////////


/// <summary>
/// In-memory stand-in for a dashboard/reporting repository. Holds the
/// previous call's KPI snapshot (::PrevKpis) purely to compute each
/// KPI's trend delta on the next call; DashboardForm creates one
/// instance in :init() and keeps calling :getStats() on it, so this
/// memory survives across refreshes for the life of the window.
/// </summary>
///
CLASS DashboardDataMgr
  PROTECTED:
  VAR PrevKpis

  EXPORTED:
  METHOD init()
  METHOD getStats()
ENDCLASS


/// <summary>
/// No previous snapshot yet: the first :getStats() call will find
/// ::PrevKpis empty and report every KPI's trend as "no change"
/// rather than guess at a delta.
/// </summary>
///
METHOD DashboardDataMgr:init()
   ::PrevKpis := NIL
RETURN SELF


/// <summary>
/// Returns one dashboard snapshot as a plain DataObject with three
/// members, matching the shape DashboardForm:getComponents()'s Main/
/// Card/Bar expect from `View.getStats()`:
/// - kpis:  array of DataObjects { icon, label, value, delta[, prefixcp] }
/// - sales: array of DataObjects { name, value, color, leader, percent }
/// `icon` and `prefixcp` are plain ASCII hex strings naming a Unicode
/// code point (e.g. "1F465"), never the glyph itself: the bridge that
/// carries this DataObject's strings to Sciter is not a clean Unicode
/// pipe (plain text is assumed to be the native single-byte code page
/// and gets re-encoded), so a glyph outside that code page - any emoji
/// included - cannot survive the trip as literal text. Hex digits are
/// plain ASCII and round-trip through any single-byte code page
/// unchanged; the page turns them back into glyphs with
/// String.fromCodePoint() (see DashboardForm:getComponents()'s
/// `icon()` helper) - that is a display-encoding workaround, not a
/// calculation, so it stays on the page side.
/// `delta` is this KPI's change since the previous call, worked out
/// here against ::PrevKpis (NIL, i.e. "no change", on the very first
/// call). `leader` and `percent` are likewise decided here, once, from
/// the region values, and `sales` total is summed here too - the page
/// only ever displays these, it never recomputes them from raw values.
/// Every value is randomized with RandomInt() so each refresh visibly
/// changes - the page re-renders at an adjustable interval (see
/// DashboardForm's ::RefreshMs and the script's self-rescheduling
/// `loop()`), so the exact cadence is not this method's concern.
/// Called from DashboardForm:getStats(). The result crosses the Sciter 
/// bridge into the page's `getStats()` return value.
/// </summary>
///
METHOD DashboardDataMgr:getStats()
   LOCAL oStats  := DataObject():new()
   LOCAL aKpis   := {}
   LOCAL aSales  := {}
   LOCAL oKpi
   LOCAL oRegion
   LOCAL nMax
   LOCAL nTotal
   LOCAL nI

   oKpi         := DataObject():new()
   oKpi:icon    := "1F465"                       // busts in silhouette
   oKpi:label   := "Customers"
   oKpi:value   := RandomInt( 1200, 1300 )
   AAdd( aKpis, oKpi )

   oKpi         := DataObject():new()
   oKpi:icon    := "1F6D2"                       // shopping trolley
   oKpi:label   := "Orders today"
   oKpi:value   := RandomInt( 40, 90 )
   AAdd( aKpis, oKpi )

   oKpi         := DataObject():new()
   oKpi:icon    := "1F4B6"                       // banknote with euro sign
   oKpi:label   := "Revenue"
   oKpi:value   := RandomInt( 8000, 12000 )
   oKpi:prefixcp:= "20AC"                        // euro sign
   AAdd( aKpis, oKpi )

   oKpi         := DataObject():new()
   oKpi:icon    := "1F3AB"                       // ticket
   oKpi:label   := "Open tickets"
   oKpi:value   := RandomInt( 3, 15 )
   AAdd( aKpis, oKpi )

   // Trend delta: compared here, against last call's values, so the
   // page never has to remember a "previous" snapshot itself.
   FOR nI := 1 TO Len( aKpis )
      IF ::PrevKpis != NIL .AND. Len( ::PrevKpis ) == Len( aKpis )
         aKpis[nI]:delta := aKpis[nI]:value - ::PrevKpis[nI]:value
      ELSE
         aKpis[nI]:delta := NIL
      ENDIF
   NEXT
   ::PrevKpis := aKpis

   oRegion        := DataObject():new()
   oRegion:name   := "North"
   oRegion:value  := RandomInt( 20, 100 )
   oRegion:color  := "#00c6ff"
   AAdd( aSales, oRegion )

   oRegion        := DataObject():new()
   oRegion:name   := "South"
   oRegion:value  := RandomInt( 20, 100 )
   oRegion:color  := "#ffd200"
   AAdd( aSales, oRegion )

   oRegion        := DataObject():new()
   oRegion:name   := "East"
   oRegion:value  := RandomInt( 20, 100 )
   oRegion:color  := "#38ef7d"
   AAdd( aSales, oRegion )

   oRegion        := DataObject():new()
   oRegion:name   := "West"
   oRegion:value  := RandomInt( 20, 100 )
   oRegion:color  := "#ff6a00"
   AAdd( aSales, oRegion )

   // Leader, bar percentage and total: all decided here, from the raw
   // region values, so the page only ever renders a ready percentage
   // and a ready boolean - it never ranks or sums the regions itself.
   nMax   := aSales[1]:value
   nTotal := 0
   FOR nI := 1 TO Len( aSales )
      nTotal += aSales[nI]:value
      IF aSales[nI]:value > nMax
         nMax := aSales[nI]:value
      ENDIF
   NEXT

   FOR nI := 1 TO Len( aSales )
      aSales[nI]:leader  := ( aSales[nI]:value == nMax )
      aSales[nI]:percent := Round( 100 * aSales[nI]:value / nMax, 1 )
   NEXT

   oStats:kpis       := aKpis
   oStats:sales      := aSales
   oStats:salestotal := nTotal
RETURN oStats
