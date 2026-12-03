//////////////////////////////////////////////////////////////////////
///
/// <summary>
/// Entry point of the simple-form sample: creates the application's
/// top-level window and shows it. The window itself is a plain
/// XbpDialog whose entire client area is filled by a CustomerForm
/// (see customer-form.prg) - a Sciter-based HTML form that is
/// two-way bound to native Xbase++ code through CustomerDataMgr
/// (see customer-data-mgr.prg).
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
   LOCAL oCForm

   // Top-level window; AppDesktop() is both parent and owner since this
   // dialog has no other Xbase++ window above it.
   oDialog := XbpDialog():new( AppDesktop(), AppDesktop(), ;
                               {100, 100}, {720, 530}, , .T. )
   oDialog:title := "Xbase++ RichUI for Desktop - two-way-binding"
   oDialog:drawingArea:clipChildren := .T.
   oDialog:taskList := .T.
   oDialog:create()

   // The HTML form fills the dialog's drawing area completely; its own
   // :init() loads the page markup (see CustomerForm:getFormDefinition()).
   oCForm := CustomerForm():new()
   oCForm:create( oDialog:drawingArea, , {0, 0}, oDialog:drawingArea:currentSize() )
   SetAppFocus(oCForm)

   // Blocks here until the dialog is closed.
   oDialog:showModal()

RETURN
