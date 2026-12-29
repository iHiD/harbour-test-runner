// Feature: programs.stdout_per_line
// This file replaces QOut and QQOut, which ? and ?? call, and OutStd.
// Each sends what it would print as @stdout_written, with the line of main.prg that called it, in place of printing it.

function QOut(...)
   Written(hb_eol() + Joined(hb_AParams()))
return nil

function QQOut(...)
   Written(Joined(hb_AParams()))
return nil

function OutStd(...)
   Written(Joined(hb_AParams()))
return nil

// Formats each value as ? does, with a space between them.
static function Joined(aValues)
   local cText := "", xValue
   for each xValue in aValues
      cText += iif(xValue:__enumIndex() > 1, " ", "") + hb_ValToStr(xValue)
   next
return cText

// A print from the world's library is sent with no line.
static procedure Written(cText)
   local cLine := ""
   if WorldsIsStudentFile(ProcFile(2))
      cLine := hb_ntos(ProcLine(2))
   endif
   WorldsSend("@stdout_written" + Chr(9) + cLine + Chr(9) + WorldsEscape(cText) + Chr(10))
return
