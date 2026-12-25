import RegisterDesk

/-- The clerk's program on the review host. It takes nothing from its caller but the form: sudo names
the calling user, and the place of the key and of the register is fixed here. -/
def main (arguments : List String) : IO UInt32 := do
  try
    let filer ← match ← IO.getEnv "SUDO_USER" with
      | some name => pure name
      | none => OpenMath.Clerk.refused "The clerk takes forms through sudo only."
    OpenMath.Clerk.serve (OpenMath.Clerk.reviewDesk filer) arguments
    return 0
  catch problem =>
    IO.eprintln problem
    return 1
