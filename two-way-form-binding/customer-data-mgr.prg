//////////////////////////////////////////////////////////////////////
///
/// <summary>
/// Stand-in for the sample's "data layer": CustomerDataMgr is where a
/// real application would read and write a customer record from a
/// database. Here :get() hands back one hard-coded DataObject and
/// :save() only prints it, so the rest of the sample (CustomerForm,
/// see customer-form.prg) can focus on the two-way Sciter/Xbase++ form
/// binding without a real persistence layer getting in the way.
/// </summary>
///
/// <copyright>
/// Copyright 2026 Alaska Software. All rights reserved.
/// </copyright>
///
//////////////////////////////////////////////////////////////////////


/// <summary>
/// In-memory stand-in for a customer repository. Both methods are
/// CLASS METHODs (no instance is ever created) since there is nothing
/// to hold state in - :get() always returns the same sample record.
/// </summary>
///
CLASS CustomerDataMgr
  EXPORTED:
  CLASS METHOD get()
  CLASS METHOD save( oCustomer )
ENDCLASS


/// <summary>
/// Returns one sample customer as a plain DataObject, with one member
/// per field of the HTML form in CustomerForm:getFormDefinition()
/// (name, age, email, role, notes, active). Called from
/// CustomerForm:getCustomer(), whose result crosses the Sciter bridge
/// straight into the page's `form.value`.
/// </summary>
///
CLASS METHOD CustomerDataMgr:get()
  LOCAL oCustomer := Dataobject():new()
   oCustomer:name := "Jean-Luc Picard"
   oCustomer:age  := 59
   oCustomer:email := "jean-luc.picard@starfleet.corp"
   oCustomer:role := "admin"
   oCustomer:notes := "Captain, USS Enterprise NCC-1701-D. Earl Grey, hot."
   oCustomer:active := .T.
RETURN oCustomer


/// <summary>
/// Persists an edited customer record. oCustomer is the DataObject the
/// Sciter bridge built from the page's `form.value` when the user
/// clicked Save (or pressed Ctrl-S); see CustomerForm:saveCustomer().
/// This sample has no real storage, so it only prints the customer data
/// as proof that the data arrived.
/// </summary>
///
CLASS METHOD CustomerDataMgr:save( oCustomer )
   // $TODO: replace with a real write (DBF/SQL/REST/...) once this
   // sample is used as the basis for an actual application.
   ? "Save"
   ? Var2JSON( oCustomer )
RETURN SELF
