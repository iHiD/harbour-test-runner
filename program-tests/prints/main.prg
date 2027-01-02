procedure Main()
   local count := 3
   ? "Starting"
   ?? "on", "one line", count
   Greet("Ada")
   OutStd("tab" + Chr(9) + "and \ backslash")
   AEval({ 1, 2 }, {|n| QOut(n * 10) })
   ? .T., nil, { 1 }
return

static procedure Greet(cName)
   ? "Hello", cName
return
