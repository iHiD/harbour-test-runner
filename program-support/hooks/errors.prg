// Feature: programs.structured_errors
// This file sets the error block, which Harbour calls when the program raises an error.
// It sends the error and the frames of the student's code, writes the error to stderr as Harbour does, and stops the program.
#include "error.ch"

static s_previous

init procedure WorldsErrorsStart()
   s_previous := ErrorBlock({|oErr| WorldsReportError(oErr)})
return

static function WorldsReportError(oErr)
   local n := 1, nLine, aFrames := {}, cMessage, cFrames := ""

   // Harbour's own handler gives a default for these, and the program carries on.
   if (oErr:genCode == EG_ZERODIV .and. oErr:canSubstitute) .or. ;
         (oErr:genCode == EG_LOCK .and. oErr:canRetry) .or. ;
         (oErr:genCode == EG_OPEN .and. oErr:osCode == 32 .and. oErr:canDefault) .or. ;
         (oErr:genCode == EG_APPENDLOCK .and. oErr:canDefault)
      return Eval(s_previous, oErr)
   endif

   do while !Empty(ProcName(++n))
      if WorldsIsStudentFile(ProcFile(n))
         if nLine == nil
            nLine := ProcLine(n)
         endif
         cFrames += "@error_frame_added" + Chr(9) + hb_ntos(ProcLine(n)) + Chr(9) + "main.prg" + Chr(9) + ;
            WorldsEscape(WorldsSpelling(ProcName(n))) + Chr(10)
      endif
   enddo

   cMessage := iif(HB_ISSTRING(oErr:description), oErr:description, "")
   if !Empty(oErr:filename)
      cMessage += ": " + oErr:filename
   elseif !Empty(oErr:operation)
      cMessage += ": " + oErr:operation
   endif
   WorldsSend("@error_raised" + Chr(9) + "runtime" + Chr(9) + iif(nLine == nil, "", hb_ntos(nLine)) + Chr(9) + ;
      WorldsEscape(ErrorType(oErr)) + Chr(9) + WorldsEscape(cMessage) + Chr(10) + cFrames)

   OutErr(hb_eol() + "Error " + ErrorType(oErr) + "  " + cMessage)
   n := 1
   do while !Empty(ProcName(++n))
      OutErr(hb_eol() + "Called from " + ProcName(n) + "(" + hb_ntos(ProcLine(n)) + ")  ")
   enddo
   ErrorLevel(1)
   quit
return .F.

// Gives the error's type, such as BASE/1081.
static function ErrorType(oErr)
return iif(HB_ISSTRING(oErr:subsystem), oErr:subsystem, "???") + "/" + iif(HB_ISNUMERIC(oErr:subCode), hb_ntos(oErr:subCode), "???")
