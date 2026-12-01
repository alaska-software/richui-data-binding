//////////////////////////////////////////////////////////////////////
///
/// <summary>
/// Stand-in for the machine-control sample's "data layer" - here it
/// doubles as the simulated hardware itself: MachineDataMgr owns the
/// spindle's actual speed, temperature, running and fault state, and
/// advances that state by exactly one step every time :getState() is
/// called. A real application would replace the simulation inside
/// :getState() with a read from the PLC/fieldbus and keep the same
/// shape (one DataObject per call, everything the page needs already
/// computed): the ramp towards the setpoint, the temperature curve,
/// the overtemperature trip, the load reading and even the warn/alarm
/// classification of temperature and load are all worked out here,
/// once, in Xbase++ - the page only ever renders what this class
/// hands it; it never compares a raw number against a threshold
/// itself.
/// </summary>
///
/// <copyright>
/// Copyright 2026 Alaska Software. All rights reserved.
/// </copyright>
///
//////////////////////////////////////////////////////////////////////


/// <summary>
/// In-memory stand-in for the spindle motor and its controller.
/// MachineControlForm creates one instance in :init() and keeps
/// calling :getState() on it at a fixed poll interval, so the ramp,
/// the temperature and a tripped fault all persist across calls for
/// the life of the window - exactly the way a real controller's own
/// state would.
/// </summary>
///
CLASS MachineDataMgr
   PROTECTED:
   VAR MaxSpeed
   VAR TempWarn
   VAR TempTrip
   VAR LoadWarn
   VAR LoadTrip
   VAR ActualSpeed
   VAR SetPoint
   VAR Temp
   VAR Running
   VAR Fault

   EXPORTED:
   METHOD init()
   METHOD getLimits()
   METHOD setSpeed( nRpm )
   METHOD start()
   METHOD stop()
   METHOD reset()
   METHOD getState()
ENDCLASS


/// <summary>
/// Cold-start state: stopped, no fault, at ambient temperature and
/// zero speed/setpoint - mirrors a controller that has just been
/// switched on. ::LoadWarn/::LoadTrip are not part of :getLimits() -
/// unlike the temperature limits, the page never needs their numeric
/// value (it has nothing to print them in), only the ok/warn/alarm
/// verdict :getState() derives from them.
/// </summary>
///
METHOD MachineDataMgr:init()
   ::MaxSpeed    := 3000
   ::TempWarn    := 75
   ::TempTrip    := 90
   ::LoadWarn    := 75
   ::LoadTrip    := 90
   ::ActualSpeed := 0
   ::SetPoint    := 0
   ::Temp        := 25
   ::Running     := .F.
   ::Fault       := NIL
RETURN SELF


/// <summary>
/// Bridge target for the page's `View.getLimits()` call, made once by
/// the script at startup, before it builds any signal or component
/// that depends on a speed/temperature limit. Returns the machine's
/// static configuration as a DataObject {:maxSpeed, :tempWarn, :tempTrip}
/// - the single source of truth for these three numbers; the page
/// never hard-codes its own copy, so a limit changed here can never
/// drift out of sync with what the page displays or lets the operator
/// request.
/// </summary>
///
METHOD MachineDataMgr:getLimits()
   LOCAL oLimits := DataObject():new()

   // Note: DTO member names automatically arrive as lowercase in 
   // JavaScript by default (see HTMLWindowSettings:dtoMemberCasing).
   oLimits:maxSpeed := ::MaxSpeed
   oLimits:tempWarn := ::TempWarn
   oLimits:tempTrip := ::TempTrip
RETURN oLimits


/// <summary>
/// Bridge target for the page's `View.setSpeed(rpm)` call, fired
/// whenever the +/-100 or a preset button changes the desired speed
/// (see MachineControlForm:getScript()'s `step()`/`setSpeed()`).
/// Clamps the desired speed to [0, ::MaxSpeed] and returns the value
/// actually accepted, so the page can adopt it as the confirmed
/// setpoint immediately instead of trusting its own unclamped request;
/// :getState() also reports it on every poll (as `setpoint`) and ramps
/// ::ActualSpeed towards it, the way a real drive would.
/// </summary>
///
METHOD MachineDataMgr:setSpeed( nRpm )
   ::SetPoint := Max( 0, Min( ::MaxSpeed, nRpm ) )
RETURN ::SetPoint


/// <summary>
/// Bridge target for the page's `View.start()` call (Start button).
/// Refuses to start while a fault is active - the page must call
/// :reset() first, same as a real controller's interlock.
/// </summary>
///
METHOD MachineDataMgr:start()
   IF ::Fault == NIL
      ::Running := .T.
   ENDIF
RETURN SELF


/// <summary>
/// Bridge target for the page's `View.stop()` call (Stop button).
/// Always allowed, fault or not.
/// </summary>
///
METHOD MachineDataMgr:stop()
   ::Running := .F.
RETURN SELF


/// <summary>
/// Bridge target for the page's `View.reset()` call (Reset button,
/// shown only while a fault is active). Clears the fault only once
/// the spindle has cooled back below the warning threshold - the page
/// never decides this itself, it only shows/hides the button based on
/// `fault` and lets Xbase++ decide whether the reset actually takes.
/// </summary>
///
METHOD MachineDataMgr:reset()
   IF ::Temp < ::TempWarn
      ::Fault := NIL
   ENDIF
RETURN SELF


/// <summary>
/// Bridge target for `View.getState()`, called by the page's poll loop
/// (see MachineControlForm:getScript()) every POLL_MS. Advances the
/// simulated hardware by one step - ramps ::ActualSpeed towards
/// ::SetPoint (towards zero when not ::Running), lets ::Temp drift
/// towards a value derived from the current speed, trips the fault and
/// stops the drive once ::Temp reaches ::TempTrip - and returns a
/// DataObject {:speed, :temp, :tempLevel, :load, :loadLevel, :running,
/// :fault, :setpoint} matching the page's state signals. `:tempLevel`/
/// `:loadLevel` are the already-decided "ok"/"warn"/"alarm" verdict
/// against the four thresholds (see the class header for why that
/// decision is made here, not on the page). `:tempLevel` stays "alarm"
/// for as long as ::Fault is set, even once ::Temp has cooled - the
/// same rule :reset() enforces. `load` is randomized around the
/// current speed with RandomInt() purely so the reading visibly
/// jitters like a real sensor; everything else is a deterministic
/// function of the state this method owns.
/// </summary>
///
METHOD MachineDataMgr:getState()
   LOCAL oState     := DataObject():new()
   LOCAL nTarget    := IIF( ::Running, ::SetPoint, 0 )
   LOCAL nLoad
   LOCAL cTempLevel
   LOCAL cLoadLevel

   ::ActualSpeed += Max( -60, Min( 60, nTarget - ::ActualSpeed ) )
   ::Temp        += ( ( 25 + ::ActualSpeed / ::MaxSpeed * 75 ) - ::Temp ) * 0.02

   IF ::Running .AND. ::Temp >= ::TempTrip
      ::Running := .F.
      ::Fault   := "Overtemperature - machine stopped"
   ENDIF

   nLoad := Round( ::ActualSpeed / ::MaxSpeed * 80, 0 ) + RandomInt( 0, 4 )

   IF ::Fault != NIL
      cTempLevel := "alarm"
   ELSEIF ::Temp >= ::TempTrip
      cTempLevel := "alarm"
   ELSEIF ::Temp >= ::TempWarn
      cTempLevel := "warn"
   ELSE
      cTempLevel := "ok"
   ENDIF

   IF nLoad >= ::LoadTrip
      cLoadLevel := "alarm"
   ELSEIF nLoad >= ::LoadWarn
      cLoadLevel := "warn"
   ELSE
      cLoadLevel := "ok"
   ENDIF

   // Note: DTO member names automatically arrive as lowercase in 
   // JavaScript by default (see HTMLWindowSettings:dtoMemberCasing).
   oState:speed     := Round( ::ActualSpeed, 0 )
   oState:temp      := Round( ::Temp, 1 )
   oState:tempLevel := cTempLevel
   oState:load      := nLoad
   oState:loadLevel := cLoadLevel
   oState:running   := ::Running
   oState:fault     := ::Fault
   oState:setPoint  := ::SetPoint
RETURN oState
