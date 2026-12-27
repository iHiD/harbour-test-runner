// Each function passes ProcLine(1), which is the line of the code that called it.

// Moves the character one cell forward.
function Move()
   ExecInterop("move", ProcLine(1))
return nil

// Turns the character 90 degrees to its left.
function TurnLeft()
   ExecInterop("turn_left", ProcLine(1))
return nil

// Turns the character 90 degrees to its right.
function TurnRight()
   ExecInterop("turn_right", ProcLine(1))
return nil

// Says whether the cell ahead of the character is free.
function CanMove()
return ExecInterop("can_move", ProcLine(1)) == "true"

// Says whether the cell to the character's left is free.
function CanTurnLeft()
return ExecInterop("can_turn_left", ProcLine(1)) == "true"

// Says whether the cell to the character's right is free.
function CanTurnRight()
return ExecInterop("can_turn_right", ProcLine(1)) == "true"
