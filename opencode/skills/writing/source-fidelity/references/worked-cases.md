# Worked cases for working from a source

These cases apply the `SOURCE` rules of
[[writing/source-fidelity/source-fidelity|working from a source]]. The first case is a published
transfer, read rule by rule. The later cases are short and cover each operation.
The last two sections give the situations in which a change is correct, and
exercises in other domains.

## Contents

- [What is at stake](#what-is-at-stake)
- [Additional rule examples](#additional-rule-examples)
- [Research notes become a book chapter](#research-notes-become-a-book-chapter)
- [Typed constructions in handwritten notes](#typed-constructions-in-handwritten-notes)
- [Added developments and review reuse](#added-developments-and-review-reuse)
- [One case for each operation](#one-case-for-each-operation)
- [When the change is correct](#when-the-change-is-correct)
- [Transfer exercises](#transfer-exercises)

## What is at stake

A source has two parts. One part agrees with the standard treatment of its
subject. The other part is what the author added: a new setting, a new
definition, a different organization, a claim, a deliberate identification of
two things the literature keeps apart. Four facts about these two parts explain
every rule below.

- **The added part is the only part that cannot be replaced.** The standard
  part can be written again from the references at any time. The added part
  exists in the source and nowhere else. A change toward the standard treatment
  therefore removes only what cannot be recovered.
- **The ordinary checks mark the added part as defective.** New work has no
  citation, differs from every reference, and is unfinished. A check for
  citations, for agreement with the references, or for completeness fails new
  work in proportion to how new it is. The nearer a source is to a standard
  treatment, the more its differences look like slips.
- **The loss does not show in the destination.** A destination that states the
  standard treatment has proofs, citations, and a consistent vocabulary. It
  reads better than the source. Only a comparison with the source shows that
  the added part is gone.
- **The destination becomes the authority.** Later work reads the destination's
  definition as the document's definition. If the author's version returns, it
  is treated as the deviation. A sentence in the destination that denies the
  author's construction is then cited against the author. Each pass toward the
  standard is small, and the passes compound.

In research the added part is the research. A transfer that keeps the standard
part and loses the added part has deleted the work and kept its bibliography.

## Research notes become a book chapter

**The task.** An author's research notes are the input for a chapter of the
author's book. The notes define structures of complex geometry on a scheme,
under the names "almost Hermitian scheme" and "Kähler scheme" among others. The
standard treatment defines these structures on a smooth manifold.

**The delivery.** Observed in `dzackgarza/research` at `8afc9b1f77`, in
`writing/calculus-on-schemes.md` and `docs/calculus-source-audit.md`.

- The chapter defines an almost Hermitian structure and a Kähler structure on a
  smooth manifold, and cites textbooks for them. The names "Hermitian scheme"
  and "Kähler scheme" occur zero times in the chapter.
- The chapter has a section "The algebraic analogue". It says: "The
  Newlander–Nirenberg conclusion concerns smooth manifolds. In particular,
  replacing $\mathcal O_{X_{\mathbb C}}$ by a kernel of a projected derivation
  does not, by that theorem, produce an algebraic scheme."
- A comparison table in the chapter has the row "Kähler condition | One can
  state the tensor equations for algebraic $J,g,\omega$. | The Kähler structure
  combines integrability, positivity, and $d\omega=0$."
- The audit document says: "The names “almost Hermitian scheme” and “Kähler
  scheme” in A:912–978 refer to a mixture of smooth function sheaves and
  algebraic schemes. Their intended tensor data, positivity, integrability,
  closedness and parallelness conditions are retained in the chapter's
  definitions and comparison section. The chapter does not assert that this
  mixture is a general algebraic definition: positivity is specified on real
  fibers, while recovery of holomorphic charts is an analytic theorem. This is
  a correction of the setting, not a claim that the original generality was
  established."
- A reviewer reported that the named structures of the notes had no counterpart
  in the chapter. The reply to the reviewer was the audit paragraph above.
- The delivery message did not name the structures. The note files were then
  removed on the ground that the transfer was verified.

The chapter is correct mathematics, and each of its statements can be checked
against a textbook. The work of the notes is not in it.

### The rules, in the order of the work

**`SOURCE003`, before drafting.** The sentence is: "This source defines almost
complex, Hermitian, and Kähler structures on a scheme, which the standard
treatment defines only on a smooth manifold." With that sentence written, the
plan of the chapter follows: the definitions on a scheme are its centre, and the
manifold theory is the case that they must recover. Without it, the nearest
complete plan is the table of contents of a textbook on complex geometry, and
the chapter above is what that plan gives.

**`SOURCE004`, the reading.** The notes give each structure a definition and a
name, use the names in later statements, and put them in the headings. They say
that much of the material can be generalized from a standard reference. The
owner's request describes the notes by these structures. All five facts hold;
one is enough. The departure from the manifold setting is a choice.

**`SOURCE006`, the verdict.** The audit document says "mixture". The rule asks
for two items. Item 1, the quoted statement of the notes: the audit gives line
numbers and no statement. Item 2, a false consequence, a counterexample, or a
contradiction: the audit gives none. It gives three other things in its place.

| The audit's ground | What it is |
| --- | --- |
| "positivity is specified on real fibers" | A description of where one condition is evaluated. No false statement follows from it. |
| "recovery of holomorphic charts is an analytic theorem" | A theorem whose hypotheses do not cover the setting. The hypotheses limit the theorem, not the definition. |
| "not a claim that the original generality was established" | A gap (`SOURCE008`). A definition does not wait for a theorem. |

The verdict has no item 2 and is deleted. No change rests on it.

**`SOURCE007`, the classification.** Compare the defining data for "Kähler
scheme".

| Datum | Notes | Chapter |
| --- | --- | --- |
| Name | Kähler scheme | Kähler structure |
| Underlying object | a scheme, in the notes' setting | a smooth manifold |
| Provenance of the definition | the notes | a textbook |

The underlying object differs and the name is absent: the notion is not kept.
The textbook definition in its place is a substitution. "The chapter does not
assert that this mixture is a general algebraic definition" is a restriction.
The sentence "does not, by that theorem, produce an algebraic scheme" is a
contradiction: it stands in the author's chapter and limits a construction of
the author, and the notes contain no such sentence. "Their intended tensor data
… are retained" does not change the class: the conditions of a definition,
placed on a different underlying object, define a different notion. The name
"correction of the setting" gives no exemption.

**`SOURCE005`, the reader.** The comparison table ranks the author's setting
("one can state the tensor equations") below the standard one ("the Kähler
structure combines …"). The reader of the book is given a judgement of the
author's project in the author's voice.

**`SOURCE008`, the gaps.** Two questions about the setting of the notes are open: which statement
replaces the Newlander–Nirenberg theorem for a scheme, and what positivity
means away from real points. The delivery closed both by a retreat to smooth
manifolds, where the textbook answers them. They are the research questions of
the chapter and are recorded as open.

**`SOURCE009`, the references.** The textbooks have a role in this chapter: a
proposition that a smooth manifold with its sheaf of smooth functions, with a
Kähler structure in the sense of the notes, is a Kähler manifold in the sense
of the textbook. That proposition is the check that the new definition is the
right one. The delivery gave the textbook the role of the definition.

**`SOURCE011`, the account.** A search of the chapter for each defined term of
the notes returns zero for "Hermitian scheme" and for "Kähler scheme". The
check takes one command and decides "not kept" without judgement.

**`SOURCE012`, the report.** The substitution is recorded in one paragraph of
an audit file. The message to the owner does not have it. The owner learns of
it by reading the chapter.

**`SOURCE013`, the source.** The not-kept list was not empty, and the owner had
not seen it. The notes stay.

**`SOURCE014`, the review.** The reviewer compared the chapter with the notes
and found the missing structures. That finding goes to the owner in the
reviewer's terms. The author of the transfer answered it with the transfer's
own verdict, and the round was closed.

### The same transfer under the rules

The chapter:

1. The setting of the notes, as the notes define it.
2. The definitions of the notes, under their names, on that setting.
3. Corrected statements, with their three-part evidence in the comparison
   account. The audit records one of this kind:
   "The descent cocycle is corrected." That is a false statement about an
   object, replaced by a true statement about the same object.
4. A proposition: on a smooth manifold the definitions give the standard
   notions, with citations.
5. Open questions, in the words of `SOURCE008`.

The message to the owner has this form:

> Every definition of the notes is kept under its name. Corrected: the descent
> cocycle (statement of the notes; the identity that fails; corrected form at
> `rmk:…`). Not kept as a theorem: the claim that descent is effective for
> every scheme. I exhibit no counterexample, so the claim stands in the chapter
> as a claim to prove. Open questions recorded: an integrability theorem on a
> scheme; positivity away from real points. The note files are in place.

## Typed constructions in handwritten notes

**Source and destination.** In `dzackgarza/research`,
[the source comparison](https://github.com/dzackgarza/research/blob/97acb15cacb859fdbbcca5b46a2d9407d9db70d5/writing/talks/2026-12-k3-moduli/source-comparison.md),
findings 1–5, reproduces the handwritten displays and compares them with
`writing/talks/2026-12-k3-moduli/main.md` at
`0b29425aeb4af85857334714f5c7643bcdeb2ce2`.
The analytic-family definition has this organization:

```latex
\begin{aligned}
F_{K3}:\operatorname{An}_{\mathbb C}
&\longrightarrow \operatorname{Grpd}_{\infty},\\
T&\longmapsto
\left\{
\left.
\begin{matrix}
X\\ \downarrow\\ T
\end{matrix}
\ \right|\
\begin{matrix}
\text{proper, holomorphic, smooth}\\
X_s\text{ diffeomorphic to a K3}
\end{matrix}
\right\}.
\end{aligned}
```

**Banned.** Replace the display by a formula for
$F_{K3}(T)$ with an inline $X\to T$ and a horizontal
predicate. Mentioning the analytic category and functoriality elsewhere does
not restore the typed declaration, the two-row assignment or the vertical
family. The retained predicates need not be false for this transfer to fail.

**Preferred.** Retain the complete declaration and its rows, the vertical
family, and the conditions in their assigned position. Compare the rendered
result with the source page. The transcription above preserves the written
signature; any change to its variance needs the correction procedure.

**Policy.** The whole display is a unit (`SOURCE011`); `PR-75` and `PR-77`
preserve its visual structure and typed assignment. The same comparison
applies inside a diagram and across the argument:

| Source unit | A failed transfer | Required counterpart |
| --- | --- | --- |
| Common-apex span, with a torsor condition on one arm | A comma-separated list of a torsor and an equivariant map | The span with its shared vertex and arm-specific conditions (`DIA-7`) |
| Full Hodge functor in one notebook; parameter space and quotient in another | Keep the parameter-space account and treat it as both formulations | Both source formulations, with their varying or fixed inputs and an established relation where available (`SOURCE001`, `SOURCE007`) |
| Primitive cohomology defined by a cup-product kernel | Define it by an orthogonal complement; give the kernel later | The kernel at its defining occurrence; a justified characterization afterwards (`DEF-51`) |
| A geometric action with target $\operatorname{Aut}(X)$ | Reuse its symbol for a cohomological representation | The source action with its target; name and relate an induced representation separately (`SOURCE007`) |
| A general stable-pair construction, its forgetful section and a specialization | A fixed-degree K3 construction, with the general case made a later question | The general construction with its maps, followed by its specialization (`SOURCE003`, `SOURCE010`) |
| A combined moduli comparison or an annotated cone sketch | Related topics or a different hyperplane picture elsewhere | The complete comparison or sketch, including its arrows, regions and attached questions (`SOURCE011`, `DIA-7`) |

The remaining cases are documented in findings 6, 11, 16–20 of the same
comparison. A source-first review checks these complete counterparts
(`SOURCE014`); finding each topic name or checking each citation does not
establish that the source construction survived.

## Added developments and review reuse

In the same manuscript, the
[complete source comparison](https://github.com/dzackgarza/research/blob/76baf64d304a664d69c08de775b0c0dbf5ba103c/writing/talks/2026-12-k3-moduli/source-comparison.md),
under "Complete scope audit", records developments absent from the notebooks:
a formula for descent over an fppf cover, and a derivation of the elliptic
comparison through uniformization, lattice actions and lifted isomorphisms.
The source's brief comparisons were already available to retain.

**Banned.** Treat every added formula as a new proof or citation assignment.
That can make the added chapter correct while leaving the synthesis wrong.
Keeping every original unit also does not authorize these additions.

**Preferred.** Compare each development back to the source and the operation's
licence (`SOURCE010`, `SOURCE011`). Remove an unrequested development. Check the
retained comparison at the exact primary locator; keep any necessary correction
and its evidence under `SOURCE007` and `CITE-4`.

The same distinction governs the next review (`SOURCE014`):

| Evidence | Next action |
| --- | --- |
| The first review counted matching names as retained constructions; a source page shows the defining display was dismantled. | Repeat the source comparison across the affected artifact. Unchanged passages do not inherit that review's acceptance. |
| The first review established complete source correspondence; its only finding specifies one deletion, now applied exactly. | Reuse the valid review. The exact correction does not require another complete review. |
| A cited source supports only a weaker claim than the one retained. | Establish the retained claim or make an authorized, evidenced correction. Do not substitute the easier claim to complete the citation search. |

## One case for each operation

### Copy-edit

**Source.** An essay defines *legibility* as "the degree to which an
institution can be read by the state", and uses the word eleven times.

**Banned.** The copy-editor writes "readability" and "transparency" in four of
the eleven places to avoid repetition.

**Preferred.** The word stays in all eleven places. A defined term is repeated;
that is how the reader knows that it is the same notion.

**Policy.** A copy-edit changes no word that carries meaning (`SOURCE001`). A
repeated term that the author defined is a unit (`SOURCE011`).

### Edit

**Source.** "In the three cases that we computed, the invariant is even. We do
not know a proof."

**Banned.** "The invariant is even."

**Preferred.** "The invariant is even in the three cases that we computed. We
do not know a proof."

**Policy.** An edit keeps each claim with its scope and its qualification
(`SOURCE001`). The shorter sentence is a different and stronger claim.

### Migration

**Source.** A runbook on a wiki says: "Do not restart the indexer while a
snapshot runs. Wait for `snapshot: idle`." It has a section "Known oddities".

**Banned.** The page in the new documentation site says "Avoid restarts during
snapshots", and the section "Known oddities" is absent because it "looked
outdated".

**Preferred.** The same sentences, with the markup converted. The report asks
the owner whether "Known oddities" is current.

**Policy.** A migration changes location and syntax (`SOURCE001`). "Looked
outdated" is a verdict with no exhibited error (`SOURCE006`). An absent section
is a deletion (`SOURCE007`).

### Rewrite

**Source.** A design note says "a job is *durable* when its inputs are
content-addressed", and later "only durable jobs are cached".

**Banned.** The rewritten page defines a durable job as one whose result
survives a crash, and cites a database text.

**Preferred.** The page keeps the note's definition and both sentences that use
it. The prose around them is new.

**Policy.** A rewrite keeps each defined object under the source's name
(`SOURCE001`). The note is the authority on its own term (`SOURCE002`). A
citation on a definition that had none is the trigger of `SOURCE009`.

### Synthesis

**Sources.** Paper A proves a result for *stable* bundles, where "stable" means
slope-stable. Paper B proves a result for *stable* objects, where "stable"
means stable for a stability condition on the derived category.

**Banned.** "For stable objects, both results hold."

**Preferred.** "For slope-stable bundles, [A] proves … . For objects that are
stable for a stability condition, [B] proves … . This review found no statement
that relates the two notions in the generality of [B]."

**Policy.** A synthesis keeps the notion of each source attributable to that
source and keeps their differences (`SOURCE001`). A merged word is a
redefinition of both (`SOURCE007`).

### A source that departs from a reference

**Source.** A laboratory protocol says "incubate for 45 min at 30 °C". The
manual of the kit says 60 min at 37 °C.

**Banned.** The editor changes the protocol to the values of the manual.

**Preferred.** The values stay. When the protocol gives no reason and the value
occurs once, the report asks: "The protocol has 45 min at 30 °C, and the manual
of the kit has 60 min at 37 °C. Is the difference intended?"

**Policy.** The manual is the authority on the kit. The protocol is the
authority on what this laboratory does (`SOURCE002`). A difference from a
reference is not an exhibited error (`SOURCE006`).

## When the change is correct

The rules do not make the source untouchable. In each situation below the
change is made, and it is reported.

| Situation | Why the change is correct | The report says |
| --- | --- | --- |
| A formula of the source gives the wrong value on an example that you computed. | The error is exhibited. The object is the same (`SOURCE007`). | The statement, the example, the corrected formula. |
| The source quotes a definition from a reference that it cites, and the copy differs from the reference. | The source itself gives the reference the authority on this notion (`SOURCE009`, background). | The two versions and the location in the reference. |
| The source uses a standard term in its standard meaning and does not define it. | No notion of the author is involved. A rewrite can add the cited definition. A migration adds nothing. | The addition. |
| The spelling of a name varies in the source. | A copy-edit applies the author's dominant convention (`SOURCE001`). | Nothing, or one line. |
| A claim of the source fails by a counterexample. | The claim is corrected by the missing hypothesis. The definitions in the claim do not change (`SOURCE007`). | The claim, the counterexample, the added hypothesis. |
| Two statements of the source contradict each other. | One of them is false, and the page does not say which. Both stay. | Both statements, with locations, as a question for the owner. |
| The author's notion has the same defining data as a named standard notion. | It is the same object under two names. The house rule on terminology decides the name. | The comparison of the data, and the name that was used. |
| The owner asks for the standard treatment in place of a section. | The owner made the decision. | What was replaced. |

In each row an observation on the page decides: a computed value, a citation
in the source, a counterexample, a comparison of defining data, an instruction.
An impression that the source is weak decides nothing.

## Transfer exercises

For each exercise, name the operation, the unit of the source that is at risk,
and the evidence that decides the next action. The expected reasoning follows.

- **Glossary.** A team's glossary defines "incident" as "an event that pages a
  person". You migrate the glossary to a new handbook, and an industry standard
  defines "incident" more widely. Do you align the definition? Expected
  reasoning: the operation is a migration; the glossary is the authority on the
  team's term; the standard's notion is a different object. The definition
  stays. A proposal to align goes in the report.
- **Thesis chapter.** You rewrite a chapter that defines a "weak solution" with
  test functions in a smaller space than the textbook uses. The chapter proves
  an existence theorem. Is the smaller space a slip? Expected reasoning: the
  term is defined and the theorem uses it, so the departure is a choice. The
  textbook's notion can be a remark that compares the two spaces. A change of
  the space changes the theorem.
- **Verdict.** Your notes on a manuscript say "the author conflates the group
  with its Lie algebra in Section 3". What must stand beside the line?
  Expected reasoning: the quoted statement of Section 3, and a false
  consequence or a contradicting statement. If Section 3 states an
  identification near the identity and uses it consistently, there is no error
  and the line is deleted.
- **Summary report.** After a rewrite of forty definitions, thirty-eight are
  kept, one has a corrected sign, and one is stated for a narrower class. Is
  "all definitions transferred, with minor corrections" an acceptable message?
  Expected reasoning: no. The narrower class is a restriction and is not kept.
  The message names it first, with the source's class and the destination's
  class, and names the sign correction with its evidence.
- **Reviewer brief.** You brief a reviewer for a migrated chapter: "Check each
  definition against the cited textbooks." What does this review find when the
  migration replaced the author's definitions with the textbook's? Expected
  reasoning: nothing. Every definition agrees with its textbook. The brief
  gives the reviewer the source and asks where each unit of the source is.
- **Unfinished definition.** A source defines a moduli functor and does not
  show that it is representable. A standard theorem gives representability
  under a properness hypothesis. Do you add the hypothesis to the definition?
  Expected reasoning: no. The functor is defined without it. Representability
  under properness is a proposition with a citation. Representability in
  general is recorded as open.
- **Second source.** A transfer by one method is found to have substituted
  textbook definitions. Three other files were transferred by the same method
  in the same week. What is their status? Expected reasoning: unverified. Each
  gets the term check and the comparison of defining data against its source.
  Their sources are not removed until that is done.

## Additional rule examples

### SOURCE002

**Banned.** A design note says "a job is *durable* when its inputs are
content-addressed" and later "only durable jobs are cached". The migrated page
says "a job is durable when its result survives a crash", with a citation to a
database text. The caching rule now states a different requirement.

**Preferred.** The migrated page keeps the note's definition. If the collision
with the database term matters, the delivery report asks the owner the naming
question.

### SOURCE004

**Banned reading.** "The source uses 'scheme' for an algebraic scheme and for a
smooth manifold with its sheaf of functions. The author mixed two settings; the
chapter must separate them."

**Preferred reading.** "The source defines one setting that contains both, and
titles the section after it. That setting is the subject. The chapter develops
it."

The banned reading models a student who does not know the standard definitions.
The preferred reading models a researcher who knows them and departs from them
on purpose. The facts on the page decide between the models; the editor's
familiarity with the standard treatment does not.

### SOURCE006

These are not errors, and none of them supplies item 2:

- The source uses one word where the literature uses two.
- The author's object is not the object of the textbook.
- A cited theorem does not cover the author's setting. The hypotheses of a
  theorem limit the theorem. They do not limit a definition.
- A reader could misread the passage.
- The source does not prove that its notion has the properties of the standard
  one (`SOURCE008`).
- The source is short, informal, or unfinished.

An identification that the author makes between two kinds of object, such as a
group read as a category with one object, is a definition or a claim. A
definition is tested for whether it defines (`SOURCE008`). A claim is tested by
item 2. In neither case is it a conflation.

### SOURCE007

Corrections: a sign; an index; a hypothesis missing from a claim; a wrong
citation or attribution; a condition stated incorrectly, such as a cocycle
condition; a formula whose two sides have different types; a misspelled name.

**Banned.** "This is a correction of the setting, not a claim that the original
generality was established." The sentence records a substitution and a
restriction under the name of a correction.

**Preferred.** "Corrected: the descent condition in the source omits the
cocycle identity on triple overlaps; without it the gluing in the next
paragraph is not associative. The chapter states the identity. All definitions
of the source are kept."

### SOURCE008

**Banned.** The source defines a structure on a class of spaces. A theorem
needed for one of its properties is proved only for smooth manifolds. The
destination defines the structure for smooth manifolds.

**Preferred.** The destination defines the structure on the author's class of
spaces, and records: "Open: an analogue of the theorem for this class."

### SOURCE012

**Banned.** "Not everything was captured: the material on symmetric spaces is
not transferred, and the prose was rewritten." The message omits that the named
structures of the source have no counterpart in the chapter.

**Preferred.** "Not kept, as the owner requested: the source's definitions of
an almost Hermitian scheme and a Kähler scheme. The replacement section states
the manifold definitions from [reference]. This is the requested change of
subject, not a correction of the source's definitions."
