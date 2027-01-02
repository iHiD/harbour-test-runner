// hbrun runs this file in place of the student's program.
// It loads each hook, then the world's library, then the student's code, and runs the student's code.
#include "hbhrb.ch"
#include "fileio.ch"

// hb_hrbLoad unloads a file when its handle is freed, so every handle is kept here.
static s_handles := {}
static s_calls := F_ERROR

procedure WorldsLaunch()
   local aFile, hMain

   // A hook replaces functions that already exist, such as __dbgEntry.
   // Lazy binding lets one hook call a function from a hook loaded after it.
   for each aFile in ASort(Directory("hook-*.hrb"), , , {|a, b| a[1] < b[1]})
      AAdd(s_handles, hb_hrbLoad(hb_bitOr(HB_HRB_BIND_OVERLOAD, HB_HRB_BIND_LAZY), aFile[1]))
   next
   AAdd(s_handles, hb_hrbLoad("lib.hrb"))

   // Lazy binding looks up each function when it is called.
   // A call to a function that doesn't exist, such as Mvoe(), then fails on its own line.
   hMain := hb_hrbLoad(HB_HRB_BIND_LAZY, "main.hrb")
   AAdd(s_handles, hMain)
   hb_hrbDo(hMain)
return

// Sends one event on the calls pipe, from any hook.
// The interop layer writes to the same pipe through its own handle.
// Both write each line with one unbuffered FWrite, so the lines keep their order.
procedure WorldsSend(cText)
   if s_calls == F_ERROR
      s_calls := FOpen(GetEnv("INTEROP_CALLS"), FO_WRITE)
   endif
   FWrite(s_calls, cText)
return

// Escapes a field of an event, as the engine reads it.
function WorldsEscape(cText)
   cText := StrTran(cText, "\", "\\")
   cText := StrTran(cText, Chr(9), "\t")
   cText := StrTran(cText, Chr(10), "\n")
return StrTran(cText, Chr(13), "\r")

// Says whether a frame of the call stack runs the student's code.
function WorldsIsStudentFile(cFile)
return Lower(hb_FNameName(cFile)) == "main"
