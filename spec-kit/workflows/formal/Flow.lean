import Program

def main (args : List String) : IO UInt32 := do
  OpenMath.Clerk.connect
  if args == ["speckit", "check-review-host"] then
    OpenMath.Clerk.checkConnection
    return 0
  OpenMath.Flow.run args
