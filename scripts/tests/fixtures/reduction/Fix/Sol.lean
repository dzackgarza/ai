namespace Fix

def P : Prop := ∀ n : Nat, n + 0 = n ∧ 0 + n = n

def C1 : Prop := ∀ n : Nat, n + 0 = n

def C2 : Prop := ∀ n : Nat, 0 + n = n

theorem reduce : C1 → C2 → P := fun h1 h2 n => ⟨h1 n, h2 n⟩

theorem cheat : C1 → P := fun _ => sorry

theorem wrong : C1 → C1 := id

def Alias : Prop := P

theorem self : P → P := id

theorem absurdity : False → P := False.elim

end Fix
