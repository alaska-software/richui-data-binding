//////////////////////////////////////////////////////////////////////
///
/// <summary>
/// CustomerForm - an XbpHTMLWindow showing a customer record as a
/// Sciter/HTML form, two-way bound to native Xbase++ code. Sciter
/// exposes this object's EXPORTED methods to the page's script as a
/// global `View` (so the script's `View.getCustomer()` runs
/// ::getCustomer() below); a DataObject handed to script, or handed
/// back from it, is converted automatically to/from a plain JS object
/// at that boundary - no JSON, no parsing. Reading and writing the
/// actual record is delegated to CustomerDataMgr (see
/// customer-data-mgr.prg); this class only owns the page and the
/// bridge to it.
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
/// Builds its page in ::getFormDefinition() (and the three helpers
/// below it) and implements the bridge methods ::getCustomer(),
/// ::saveCustomer() and ::cancel() that the page's script reaches
/// through `View`.
/// </summary>
///
CLASS CustomerForm FROM XbpHTMLWindow
   PROTECTED:
   VAR Theme

   METHOD getFormDefinition()
   METHOD getFormFields()
   METHOD getScript()
   METHOD getModernStyles()
   METHOD getDarkStyles()

   EXPORTED:
   METHOD init()
   METHOD getCustomer()
   METHOD setTheme( cTheme )
   METHOD saveCustomer( oCustomer )
   METHOD cancel()
ENDCLASS


/// <summary>
/// Loads the page built by ::getFormDefinition(); its startup script
/// then calls back into ::getCustomer() to fill the form.
/// </summary>
///
METHOD CustomerForm:init()
  SUPER
  ::layoutAlign := XBPLAYOUT_LEFT+XBPLAYOUT_TOP+XBPLAYOUT_RIGHT+XBPLAYOUT_BOTTOM
  ::Theme := "modern"
  ::setHTML( ::getFormDefinition() )
RETURN SELF


/// <summary>
/// Bridge target for `View.getCustomer()`. Forwards to
/// CustomerDataMgr:get(); the DataObject it returns becomes
/// `form.value` on the page, filling every field whose name matches a
/// member (see ::getFormFields()).
/// </summary>
///
METHOD CustomerForm:getCustomer()
RETURN CustomerDataMgr():get()


METHOD CustomerForm:setTheme(cTheme)
  ::Theme := cTheme
  ::setHTML( ::getFormDefinition() )
RETURN 0


/// <summary>
/// Bridge target for `View.saveCustomer(form.value)`, called by the
/// Save button and by Ctrl-S. Forwards the DataObject Sciter built
/// from the form to CustomerDataMgr:save() and returns a short status
/// for the page's `#status` line.
/// </summary>
///
METHOD CustomerForm:saveCustomer( oCustomer )
   CustomerDataMgr():save(oCustomer)
RETURN "saved " + oCustomer:Name


/// <summary>
/// Bridge target for `View.cancel()`, called by the Cancel button and
/// by Esc. Closes the window.
/// </summary>
///
METHOD CustomerForm:cancel()
  PostAppEvent( xbeP_Close )
RETURN SELF


/// <summary>
/// Assembles the page from three independent pieces - ::getStyles()
/// (CSS), ::getFormFields() (the input rows) and ::getScript() (the
/// binding code) - spliced with StrTran() into this method's own
/// skeleton (page structure, title, Save/Cancel actions, status line).
/// Kept apart so each concern can be read and changed on its own.
/// Returns the finished markup for ::setHTML() in :init().
/// </summary>
///
METHOD CustomerForm:getFormDefinition()
   LOCAL cHTML

   TEXT INTO cHTML WRAP
   <html>
   <head>
      <meta http-equiv="content-type" content="text/html; charset=utf-8">
      <style>
      ::STYLES
      </style>
   </head>
   <body>
      <div .header>
         <h1>Customer</h1>
         <div .theme-selector>
            <label for="theme">Theme</label>
            <select #theme>
               <option value="modern">Modern</option>
               <option value="dark">Dark</option>
            </select>
         </div>
      </div>

      <form #person>
      ::FIELDS
         <div .actions>
            <button #save class="primary">Save <small>(Ctrl-S)</small></button>
            <button #cancel class="primary">Cancel <small>(Esc)</small></button>
         </div>
      </form>

      <div #status>Status: Ready.</div>

      <script>
      ::SCRIPT
      </script>
   </body>
   </html>
   ENDTEXT

   IF ::Theme=="modern"
     cHTML := StrTran( cHTML, "::STYLES", ::getModernStyles() )
   ELSE
     cHTML := StrTran( cHTML, "::STYLES", ::getDarkStyles() )
   ENDIF
   cHTML := StrTran( cHTML, "::FIELDS", ::getFormFields() )
   cHTML := StrTran( cHTML, "::SCRIPT", ::getScript() )
   cHTML := StrTran( cHTML, "::THEME", ::Theme )
RETURN cHTML


/// <summary>
/// One labelled input per member of the DataObject CustomerDataMgr
/// exchanges (name, age, email, role, notes, active). A field's
/// `name="..."` is the binding: the page collects every named field of
/// `<form #person>` into one object (`form.value`) and fills/reads it
/// the same way, field by field, see ::getCustomer()/::saveCustomer().
/// To adapt this sample to a different record: change the labels here
/// and the matching DataObject members in CustomerDataMgr.
/// ::getScript() needs no change either way, since it only ever passes
/// `form.value` as a whole.
///
/// Note: DTO member names appear as lowercase properties in JavaScript 
/// by default. Lowercase field names must be used with this default 
/// for the binding via `name="..."` and the assignment to `form.value` 
/// to work properly.
/// </summary>
///
METHOD CustomerForm:getFormFields()
   LOCAL cFields

   TEXT INTO cFields WRAP
    <div class="field">
      <label for="f-name">Name</label>
      <input #f-name name="name" />
    </div>

    <div class="row">
      <div class="field">
        <label for="f-age">Age</label>
        <input|number #f-age name="age" min="0" max="150" />
      </div>
      <div class="field">
        <label for="f-role">Role</label>
        <select #f-role name="role">
          <option value="admin">Admin</option>
          <option value="editor">Editor</option>
          <option value="viewer">Viewer</option>
        </select>
      </div>
    </div>

    <div class="field">
      <label for="f-email">Email</label>
      <input #f-email name="email" />
    </div>

    <div class="field">
      <label for="f-notes">Notes</label>
      <textarea #f-notes name="notes"></textarea>
    </div>

    <button|checkbox name="active">Active</button>
   ENDTEXT
RETURN cFields


/// <summary>
/// The page's script. `View` is Sciter's bridge back to this object.
/// Each `View.xxx(...)` below calls the matching ::xxx() method above.
/// `document.$(selector)` finds one element by a CSS selector (as used
/// in ::getStyles()); `.on("click", fn)` attaches a handler to it, the
/// Sciter/JS equivalent of an Xbp event handler. Loads the record on
/// startup, saves it on Save-click or Ctrl-S, cancels on Cancel-click
/// or Esc. Returned as the bare script body for ::getFormDefinition()
/// to splice in.
/// </summary>
///
METHOD CustomerForm:getScript()
   LOCAL cScript

   TEXT INTO cScript WRAP
         const form   = document.$("form#person");
         const status = document.$("div#status");
         const theme  = document.$("select#theme");

         theme.value = "::THEME";
         theme.on("change", function() {
            View.setTheme(this.value);
         });

         function load() {
            // Note: DTO member names appear as lowercase properties by
            // default. This allows lowercase field names to be matched 
            // to members in the object returned by `View.getCustomer()`,
            // regardless of the casing used in method :getCustomer().
            form.value = View.getCustomer();
            status.textContent = "Status: Loaded.";
         }

         document.$("button#save").on("click", function() {
            var result = View.saveCustomer(form.value);
            status.textContent = "Status: " + result;
         });

         document.$("button#cancel").on("click", function() {
            View.cancel();
         });

         // Ctrl-S / Cmd-S = Save, Esc = Cancel, without leaving the keyboard.
         document.on("keydown", evt => {
            if (evt.code === "KeyS" && (evt.ctrlKey || evt.metaKey)) {
               evt.preventDefault();
               View.saveCustomer(form.value);
               return true;   // handled
            }
            if (evt.code === "Escape") {
               evt.preventDefault();
               View.cancel();
               return true;
            }
         });

         load();
   ENDTEXT
RETURN cScript


/// <summary>
/// Plain CSS for the page layout and form look. No Xbase++ or Sciter
/// specifics here - adjust freely for a different visual style.
/// </summary>
///
METHOD CustomerForm:getModernStyles()
   LOCAL cCSS

   TEXT INTO cCSS WRAP

    html { background: var(--page); }
    body {
      margin: 0;
      padding: 32dip;
      font: 10pt system-ui, "Segoe UI", sans-serif;
      color: var(--text);
      flow: vertical;
      border-spacing: 16dip;
    }

    div.header { flow: horizontal; vertical-align: middle; border-spacing: 16dip; width: *; }
    div.header h1 { width: *; margin: 0; }
    div.theme-selector { flow: horizontal; vertical-align: middle; border-spacing: 8dip; }
    div.theme-selector > * { vertical-align: middle; }
    select#theme { width: 100dip; }

    form.card { flow: vertical; border-spacing: 16dip; width: 440dip; }
    form.card h1 { margin: 0; font-size: 16pt; font-weight: 600; color: var(--text); }

    /* actual element is <form #person> (no .card class), so give it
       its own vertical flow - otherwise div.field/div.row/div.actions
       stack with no gap at all and a label touches the field above it */
    form { flow: vertical; border-spacing: 12dip; }

    div.field { flow: vertical; border-spacing: 2dip; }
    div.row { flow: horizontal; border-spacing: 12dip; }
    div.row > div.field { width: *; }

    label { color: var(--muted); transition: color linear 150ms; }

    input, select, textarea {
      width: *;
      color: var(--text);
      font: inherit;
      transition: border-color linear 150ms, background-color linear 150ms;
    }
    textarea { height: 72dip; }

    /* focus marker on the label of the focused field */
    div.field:owns-focus > label { color: var(--accent); }

    button[type="checkbox"] { color: var(--text); margin: 4dip 0; }

    /* actual element is <div .actions> (see ::getFormFields()), not
       div.buttons - without this the two buttons get no spacing rule
       at all and rely on incidental markup whitespace */
    div.actions { flow: horizontal; border-spacing: 16dip; }
    button.primary, button.secondary {
      background-image: none;
      cursor: pointer;
      font-weight: 600;
      transition: background-color linear 150ms;
    }

    div#status { color: var(--muted); min-height: 1em; font-size: 9pt; }
    div#status.error { color: var(--error); }

    div#json {
      white-space: pre;
      font: 9pt monospace;
      width: 440dip;
      padding: 12dip;
      overflow: auto;
    }

    /* ---- theme ---- */
    :root {
      --page:   #eef0f3;
      --card:   #ffffff;
      --text:   #1f2937;
      --muted:  #6b7280;
      --accent: #2563eb;
      --field:  #f1f3f6;
      --line:   #c4c9d2;
      --error:  #c62828;
    }

    form.card {
      background: var(--card);
      padding: 28dip;
      border-radius: 6dip;
      box-shadow: 0 2dip 10dip rgba(0,0,0,0.08);
    }

    label { font-size: 8.5pt; }

    /* filled fields with an underline */
    input, select, textarea {
      background: var(--field);
      border: none;
      border-bottom: 2dip solid var(--line);
      border-radius: 4dip 4dip 0 0;
      padding: 3dip 8dip;
    }
    input:hover, select:hover, textarea:hover { background: #e7eaef; }

    /* focus: underline turns accent, field tints blue */
    input:focus, select:focus, textarea:focus {
      border-bottom-color: var(--accent);
      background: #e8effd;
    }

    button.primary {
      background-color: var(--accent);
      color: white;
      border: none;
      border-radius: 4dip;
      padding: 8dip 20dip;
      text-transform: uppercase;
      letter-spacing: 0.5dip;
    }
    button.primary:hover { background-color: #1d4fd8; }

    button.secondary {
      background-color: transparent;
      color: var(--accent);
      border: none;
      border-radius: 4dip;
      padding: 8dip 16dip;
      text-transform: uppercase;
      letter-spacing: 0.5dip;
    }
    button.secondary:hover { background-color: #e8effd; }

    select#theme {
      background: transparent;
      border: none;
      border-radius: 0;
      padding: 3dip 6dip;
    }
    select#theme:hover { background: #e2e6eb; }
    select#theme:focus { background: #e2e6eb; }

    button:focus { outline: 2dip solid rgba(37,99,235,0.45); outline-offset: 2dip; }

    div#json { background: #263238; color: #cfd8dc; border-radius: 6dip; }
   ENDTEXT
RETURN cCSS


/// <summary>
/// Dark CSS for the page layout and form look, using the same structure
/// and interactions as the modern theme.
/// </summary>
///
METHOD CustomerForm:getDarkStyles()
   LOCAL cCSS

   TEXT INTO cCSS WRAP

    html { background: var(--page); }
    body {
      margin: 0;
      padding: 32dip;
      font: 10pt system-ui, "Segoe UI", sans-serif;
      color: var(--text);
      flow: vertical;
      border-spacing: 16dip;
    }

    div.header { flow: horizontal; vertical-align: middle; border-spacing: 16dip; width: *; }
    div.header h1 { width: *; margin: 0; }
    div.theme-selector { flow: horizontal; vertical-align: middle; border-spacing: 8dip; }
    div.theme-selector > * { vertical-align: middle; }
    select#theme { width: 100dip; }

    form.card { flow: vertical; border-spacing: 16dip; width: 440dip; }
    form.card h1 { margin: 0; font-size: 16pt; font-weight: 600; color: var(--text); }

    form { flow: vertical; border-spacing: 12dip; }

    div.field { flow: vertical; border-spacing: 2dip; }
    div.row { flow: horizontal; border-spacing: 12dip; }
    div.row > div.field { width: *; }

    label { color: var(--muted); transition: color linear 150ms; }

    input, select, textarea {
      width: *;
      color: var(--text);
      font: inherit;
      transition: border-color linear 150ms, background-color linear 150ms;
    }
    textarea { height: 72dip; }

    div.field:owns-focus > label { color: var(--accent); }

    button[type="checkbox"] { color: var(--text); margin: 4dip 0; }

    div.actions { flow: horizontal; border-spacing: 16dip; }
    button.primary, button.secondary {
      background-image: none;
      cursor: pointer;
      font-weight: 600;
      transition: background-color linear 150ms;
    }

    div#status { color: var(--muted); min-height: 1em; font-size: 9pt; }
    div#status.error { color: var(--error); }

    div#json {
      white-space: pre;
      font: 9pt monospace;
      width: 440dip;
      padding: 12dip;
      overflow: auto;
    }

    :root {
      --page:   #1d1d1d;
      --card:   #252525;
      --text:   #e8e8e8;
      --muted:  #aaaaaa;
      --accent: #6ea8dc;
      --field:  #2b2b2b;
      --line:   #454545;
      --error:  #ef8989;
    }

    form.card {
      background: var(--card);
      padding: 28dip;
      border-radius: 6dip;
      box-shadow: 0 2dip 8dip rgba(0,0,0,0.25);
    }

    label { font-size: 8.5pt; }

    input, select, textarea {
      background: var(--field);
      border: none;
      border-bottom: 2dip solid var(--line);
      border-radius: 4dip 4dip 0 0;
      padding: 3dip 8dip;
    }
    input:hover, select:hover, textarea:hover { background: #333333; }

    input:focus, select:focus, textarea:focus {
      border-bottom-color: var(--accent);
      background: #303030;
    }

    select#theme {
      background: transparent;
      border: none;
      border-radius: 0;
      padding: 3dip 6dip;
    }
    select#theme:hover { background: #2b2b2b; }
    select#theme:focus { background: #2b2b2b; }

    button.primary {
      background-color: #3c78aa;
      color: #ffffff;
      border: 1dip solid #4b87b9;
      border-radius: 2dip;
      padding: 5dip 14dip;
      text-transform: none;
      letter-spacing: 0;
    }
    button.primary:hover { background-color: #477fac; }

    button.secondary {
      background-color: #303030;
      color: var(--text);
      border: 1dip solid #505050;
      border-radius: 2dip;
      padding: 5dip 14dip;
      text-transform: none;
      letter-spacing: 0;
    }
    button.secondary:hover { background-color: #3a3a3a; }

    button:focus { outline: 2dip solid rgba(110,168,220,0.5); outline-offset: 2dip; }

    div#json { background: #171717; color: #d4d4d4; border-radius: 4dip; }
   ENDTEXT
RETURN cCSS
