#!/bin/sh
# usage: check.sh path/to/tla2tools.jar   Checks every model against every property.
jar=$1; out=$(mktemp -d)
for m in Good BadSelf BadStale; do for p in P1 P2 P3; do
  printf 'SPECIFICATION Spec\nCONSTRAINT Bounded\nCHECK_DEADLOCK FALSE\nINVARIANT %s\n' $p > "$out/$m$p.cfg"
  java -cp "$jar" tlc2.TLC -noGenerateSpecTE -metadir "$out/$m$p" -config "$out/$m$p.cfg" $m.tla > "$out/$m$p.txt" 2>&1
  echo "$m $p: $(grep -m1 -E 'No error|is violated|rror:' "$out/$m$p.txt")"
done; done
