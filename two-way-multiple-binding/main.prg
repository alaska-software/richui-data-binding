//////////////////////////////////////////////////////////////////////
///
/// <summary>
/// Entry point of the machine-control sample: creates the
/// application's top-level window and shows it. The window itself is
/// a plain XbpDialog whose entire client area is filled by a
/// MachineControlForm (see machine-control-form.prg) - a
/// Sciter/Reactor (JSX) based HTML dashboard that shows a single
/// spindle's live speed, temperature and load, and lets the operator
/// set a speed setpoint and start/stop/reset the drive, through native
/// Xbase++ code in MachineDataMgr (see machine-data-mgr.prg).
/// </summary>
///
/// <copyright>
/// Copyright 2026 Alaska Software. All rights reserved.
/// </copyright>
///
//////////////////////////////////////////////////////////////////////

#pragma library( "xppwui.lib" )

PROCEDURE Main()
   LOCAL oDialog
   LOCAL oMachine

   SET CHARSET TO ANSI

   // Top-level window; AppDesktop() is both parent and owner since this
   // dialog has no other Xbase++ window above it.
   oDialog := XbpDialog():new( AppDesktop(), AppDesktop(), ;
                               {100, 100}, {820, 640}, , .T. )
   oDialog:title := "Xbase++ RichUI for Desktop - machine control"
   oDialog:drawingArea:clipChildren := .T.
   oDialog:taskList := .T.
   oDialog:create()

   // The HTML dashboard fills the dialog's drawing area completely;
   // its own :init() loads the page markup (see
   // MachineControlForm:getFormDefinition()). The page polls
   // `View.getState()` every 200 ms and sends setpoint/command changes
   // back through `View.setSpeed()`/`View.start()`/`View.stop()`/
   // `View.reset()`.
   oMachine := MachineControlForm():new()
   oMachine:create( oDialog:drawingArea, , {0, 0}, oDialog:drawingArea:currentSize() )
   SetAppFocus( oMachine )

   // Blocks here until the dialog is closed.
   oDialog:showModal()

RETURN
