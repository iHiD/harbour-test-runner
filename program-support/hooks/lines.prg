// Feature: programs.executed_lines
// hbrun's debugger calls __dbgEntry before each line of code compiled with -b, which is only main.prg.
// This file replaces __dbgEntry, and sends each line and each change to a local variable.
#include "hbdebug.ch"

#define LINE_LIMIT 10000

// One entry for each frame of the student's code, outermost first: { level, function, last line, hash of name => value text }
static s_frames := {}
static s_lines := 0
// The student's own spelling of each name, by its name in capitals, which is how the debugger gives it.
static s_spellings
// The lines of main.prg that start with return, after which the function has ended.
static s_returnLines

init procedure WorldsLinesStart()
   ReadMain(hb_MemoRead("main.prg"))
return

procedure __dbgEntry(nMode, uParam1, uParam2, uParam3)
   if nMode == HB_DBG_GETENTRY
      __dbgSetEntry()
   elseif nMode == HB_DBG_ACTIVATE
      // uParam1 is the debugger's handle, uParam2 the level and uParam3 the call stack, innermost first.
      if ++s_lines > LINE_LIMIT
         __dbgSetGo(uParam1)
         WorldsSend("@lines_stopped" + Chr(9) + hb_ntos(uParam3[1][HB_DBG_CS_LINE]) + Chr(10))
      else
         OnLine(uParam3[1])
      endif
   endif
return

static procedure OnLine(aTop)
   local nLine := aTop[HB_DBG_CS_LINE]
   local nLevel := aTop[HB_DBG_CS_LEVEL]
   local cFunction := aTop[HB_DBG_CS_FUNCTION]
   local nBase := __dbgProcLevel()
   local aFrame, aVar, cName, cValue, hValues
   local cEvents := "", lNew := .F.

   // Frames deeper than this one have returned.
   do while Len(s_frames) > 0 .and. ATail(s_frames)[1] > nLevel
      ASize(s_frames, Len(s_frames) - 1)
   enddo
   // A frame at the same level is a new call if it runs another function, or if its last line was a return.
   if Len(s_frames) > 0 .and. ATail(s_frames)[1] == nLevel .and. ;
         (!(ATail(s_frames)[2] == cFunction) .or. ATail(s_frames)[3] $ s_returnLines)
      ASize(s_frames, Len(s_frames) - 1)
   endif
   if Len(s_frames) == 0 .or. ATail(s_frames)[1] < nLevel
      // A new call sends its parameters after its first line has started, so the line is one step.
      lNew := .T.
      AAdd(s_frames, { nLevel, cFunction, nLine, { => } })
   endif
   aFrame := ATail(s_frames)
   hValues := aFrame[4]

   // The changes belong to the line that ran before this one in the same frame.
   for each aVar in aTop[HB_DBG_CS_LOCALS]
      cName := aVar[HB_DBG_VAR_NAME]
      cValue := hb_ValToExp(__dbgVMVarLGet(nBase - aVar[HB_DBG_VAR_FRAME], aVar[HB_DBG_VAR_INDEX]))
      if cName $ hValues
         if hValues[cName] == cValue
            loop
         endif
      elseif cValue == "NIL"
         // A local with no value yet hasn't changed.
         hValues[cName] := cValue
         loop
      endif
      hValues[cName] := cValue
      cEvents += "@variable_changed" + Chr(9) + hb_ntos(aFrame[3]) + Chr(9) + ;
         WorldsEscape(WorldsSpelling(cName)) + Chr(9) + WorldsEscape(cValue) + Chr(10)
   next
   aFrame[3] := nLine
   if lNew
      WorldsSend("@line_started" + Chr(9) + hb_ntos(nLine) + Chr(10) + cEvents)
   else
      WorldsSend(cEvents + "@line_started" + Chr(9) + hb_ntos(nLine) + Chr(10))
   endif
return

// Gives the student's spelling of a name, such as Double for DOUBLE.
function WorldsSpelling(cName)
return hb_HGetDef(s_spellings, Upper(cName), cName)

// Finds the student's spelling of each name and the lines that start with return.
// It skips comments and strings.
static procedure ReadMain(cSource)
   local nPos := 1, nLen := Len(cSource), nLine := 1, c, nStart, cWord, cUpper
   local lLineStart := .T.

   s_spellings := { => }
   s_returnLines := { => }
   do while nPos <= nLen
      c := SubStr(cSource, nPos, 1)
      if c == Chr(10)
         nLine++
         lLineStart := .T.
         nPos++
      elseif c == " " .or. c == Chr(9) .or. c == Chr(13) .or. c == ";"
         nPos++
      elseif SubStr(cSource, nPos, 2) == "//" .or. SubStr(cSource, nPos, 2) == "&&" .or. (c == "*" .and. lLineStart)
         do while nPos <= nLen .and. !(SubStr(cSource, nPos, 1) == Chr(10))
            nPos++
         enddo
      elseif SubStr(cSource, nPos, 2) == "/*"
         nPos += 2
         do while nPos <= nLen .and. !(SubStr(cSource, nPos, 2) == "*/")
            if SubStr(cSource, nPos, 1) == Chr(10)
               nLine++
            endif
            nPos++
         enddo
         nPos += 2
      elseif c == '"' .or. c == "'"
         nPos++
         do while nPos <= nLen .and. !(SubStr(cSource, nPos, 1) $ c + Chr(10))
            nPos++
         enddo
         nPos++
         lLineStart := .F.
      elseif IsAlpha(c) .or. c == "_"
         nStart := nPos
         do while nPos <= nLen .and. (IsAlpha(SubStr(cSource, nPos, 1)) .or. IsDigit(SubStr(cSource, nPos, 1)) .or. SubStr(cSource, nPos, 1) == "_")
            nPos++
         enddo
         cWord := SubStr(cSource, nStart, nPos - nStart)
         cUpper := Upper(cWord)
         if !(cUpper $ s_spellings)
            s_spellings[cUpper] := cWord
         endif
         if lLineStart .and. Len(cUpper) >= 4 .and. "RETURN" = cUpper
            s_returnLines[nLine] := .T.
         endif
         lLineStart := .F.
      else
         nPos++
         lLineStart := .F.
      endif
   enddo
return
