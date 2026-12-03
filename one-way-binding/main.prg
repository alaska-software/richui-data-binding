//////////////////////////////////////////////////////////////////////
///
/// <summary>
/// Entry point of the reactor-dashboard sample: creates the
/// application's top-level window and shows it. The window itself is
/// a plain XbpDialog whose entire client area is filled by a
/// DashboardForm (see dashboard-form.prg) - a Sciter/Reactor (JSX)
/// based HTML dashboard that pulls its live KPIs and regional sales
/// figures from native Xbase++ code through DashboardDataMgr (see
/// dashboard-data-mgr.prg).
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
   LOCAL oDashboard

   SET CHARSET TO ANSI

   // Top-level window; AppDesktop() is both parent and owner since this
   // dialog has no other Xbase++ window above it.
   oDialog := XbpDialog():new( AppDesktop(), AppDesktop(), ;
                               {100, 100}, {820, 440}, , .T. )
   oDialog:title := "Xbase++ RichUI for Desktop - one way binding"
   oDialog:drawingArea:clipChildren := .T.
   oDialog:taskList := .T.
   oDialog:create()

   // The HTML dashboard fills the dialog's drawing area completely;
   // its own :init() loads the page markup (see
   // DashboardForm:getFormDefinition()). The page re-renders itself
   // at an adjustable interval (1 second by default, changeable from
   // its own header drop-down), pulling a fresh snapshot via
   // `View.getStats()` each time.
   oDashboard := DashboardForm():new()
   oDashboard:create( oDialog:drawingArea, , {0, 0}, oDialog:drawingArea:currentSize() )
   SetAppFocus( oDashboard )

   // Blocks here until the dialog is closed.
   oDialog:showModal()

RETURN
