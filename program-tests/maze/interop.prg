#include "fileio.ch"

static s_calls := F_ERROR
static s_replies := F_ERROR
static s_stopped := .F.

// The program reports that it started before the first line of Main runs, even if it never makes a call.
init procedure StartInterop()
   local callsPath := GetEnv("INTEROP_CALLS")
   local repliesPath := GetEnv("INTEROP_REPLIES")

   if Empty(callsPath) .or. Empty(repliesPath)
      OutErr("INTEROP_CALLS and INTEROP_REPLIES must name the two pipes." + hb_eol())
      StopProgram(1)
   endif
   s_calls := FOpen(callsPath, FO_WRITE)
   s_replies := FOpen(repliesPath, FO_READ)
   if s_calls == F_ERROR .or. s_replies == F_ERROR
      OutErr("The pipes in INTEROP_CALLS and INTEROP_REPLIES could not be opened." + hb_eol())
      StopProgram(1)
   endif
   ExecInterop("program_started", 0)
return

// Sends one call with the line of the student's code that made it, and returns the reply's value.
// It stops the program if the engine replies with an error, or says the scenario is complete.
function ExecInterop(name, line, arguments)
   local message := name + Chr(9) + hb_ntos(line)
   local argument, reply, status, tab
   local value := ""

   // After a stop, the program's "always" blocks and exit procedures still run, and a call from one of them is ignored.
   if s_stopped
      return value
   endif
   if arguments != nil
      for each argument in arguments
         message += Chr(9) + ToText(argument)
      next
   endif
   if FWrite(s_calls, message + Chr(10)) != Len(message) + 1
      StopProgram(1)
   endif

   reply := ReadReply()
   status := reply
   tab := At(Chr(9), reply)
   if tab > 0
      status := Left(reply, tab - 1)
      value := SubStr(reply, tab + 1)
   endif
   if status == "done"
      StopProgram(0)
   endif
   if !(status == "ok")
      StopProgram(1)
   endif
return value

static function ReadReply()
   local reply := ""
   local char := " "

   do while FRead(s_replies, @char, 1) == 1 .and. !(char == Chr(10))
      reply += char
   enddo
return reply

static function ToText(value)
   if HB_ISLOGICAL(value)
      return iif(value, "true", "false")
   endif
   if HB_ISNUMERIC(value)
      return hb_ntos(value)
   endif
return value

static procedure StopProgram(code)
   s_stopped := .T.
   ErrorLevel(code)
   quit
return
