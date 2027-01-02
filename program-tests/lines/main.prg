procedure Main()
   local stepCount := Walk(2)
   local cells := { 1 }
   Move(); TurnLeft()
   cells[1] := 5
   AAdd(cells, Twice(1) + Twice(2))
   // a comment that mentions STEPCOUNT
   stepCount := Count(3)
return

static function Walk(n)
   local i
   for i := 1 to n
      Move()
   next
return n

function Twice(x)
   local doubled := x * 2
return doubled

function Count(n)
   if n == 0
      return 0
   endif
return 1 + Count(n - 1)
