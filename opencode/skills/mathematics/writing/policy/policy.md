---
name: mathematical-writing-policy
description: Use when writing, editing, or reviewing reader-facing mathematical prose in any repository (exposition, definitions, theorems, examples, remarks, resource annotations, docs books, wikis, papers), or when a contribution, commit, or review cites a writing-policy code such as PR-30, DEF-26, SYM-1, or STANCE-05.
---

# Mathematical writing policy

This is the one catalogue of mathematical writing rules for every repository
that points here. Each rule has a stable code, a banned example, and the
preferred replacement. Cite the codes in contributions, commit messages, and
review.

## The single principle

Mathematical writing is the economical, logically organized presentation
of objects, constructions, relationships, and proofs in the native
language and established conventions of the subject. It is not
explanatory prose made rigorous by adding notation, categorical
vocabulary, construction detail, or citations, and it is not notation
made readable by adding prose. Notation, diagrams, sequences, and
displayed formulas are the primary language. Prose carries only what the
notation does not already state: hypotheses, the claim, the reason a step
holds, and the consequence drawn.

One test decides every sentence, in both directions: **does the sentence
state information the reader cannot recover from the notation already on
the page?**

- If the notation is absent, the sentence is a paraphrase and owes the
  object. "$A$ sits inside $B$" owes the mono; "the two constructions
  agree" owes the comparison morphism or the commuting diagram; "$M$
  admits an embedding" owes the point of the embedding object; "the
  mixed terms vanish" owes the zeroed map (`STR-5`, `STR-6`, `DIA-7`,
  `MA-17`, `PR-74`).
- If the notation is present, the sentence is bookkeeping and is deleted.
  An arrow written $\iota\colon S\injects M$ is a monomorphism; writing
  "the image subobject" or "the underlying monomorphism" beside it adds
  no information (`PR-76`). Two definition blocks define two objects;
  writing "defined independently" beside them adds none (`PR-79`). A
  display enlarges nothing: it exposes structure the sentence cannot
  hold (`PR-75`).

The same test fixes the level at which the mathematics is stated. The
level is the one at which the claim is a theorem of the subject: the
category in which the construction has its universal property
(`FORM-11`, `FORM-12`), and the hypotheses the claim needs rather than
the hypotheses a proof found convenient (`STR-8`). At that level the
mathematics has a definite shape:

- Constructions arise from universal properties, functors, and coherent
  diagrams, not from elementwise descriptions (`EV-5`, `EV-8`, `DIA-7`).
- The general construction comes first, and its variants are recovered
  by established categorical operations: fibers, pullbacks, factorization
  through a monomorphism (`DEF-42`, `DEF-48`, `TERM-18`, `SEC-12`).
- Kernels, cokernels, exact sequences, and obstructions are stated
  through the relationships they stand in, never as isolated symbols
  (`EV-9`, `DEF-40`, `PR-75`, `CITE-7`).
- The conventional textbook formulation is the floor, not the ceiling.
  A notion the document has placed in a more structured setting is
  stated there, and the elementary formulation is the proposition
  recovered from it (`DEF-41`, `DEF-47`, `TERM-16`).
- Concision follows from structure: an established construction carries
  its meaning, so prose that re-explains it is deleted (`PR-76`), and
  standard terminology and notation record that the writer recognizes
  the established theory (`NOT-4`, `NOT-5`, `TERM-20`).

Categorical vocabulary is not categorical reasoning: naming a forgetful
functor, calling a map a morphism, or writing "underlying" does not
place the argument in the category; computing the kernel, cokernel, or
splitting there does (`MA-18`).
The style presupposes a writer who knows the theory at the generality
where its constructions are native. A rewrite of sentences toward its
surface — the vocabulary without the construction, its category, and its
standard source — reproduces the appearance and not the mathematics.

## The object on the page and the object in the writer's head

A definition gives the reader an object with exactly one known
property: its definition. The writer holds a richer object under the
same symbol: the definition, and everything the writer has proved,
computed, or read about it. The difference between the two objects is a
list of theorems. The rules on blocks, definitions, and commentary all
police that difference, and none of them fires for a writer who does
not see it.

The writer does not see it because, to the writer, the list is part of
what the symbol means. A fact with a one-line argument, or an argument
run long ago, is recalled together with the name. Writing it down feels
like saying what the object is, not like claiming something about it.
Knuth's question, "What does the reader know so far?" (Knuth, Larrabee,
Roberts, *Mathematical Writing*, 1988, §1), has a definite answer at
each point of a mathematical text: the definitions and the statements
above that point, and nothing else.

### Two acts

A sentence in a mathematical text performs one of two acts.

- **It binds.** It attaches a symbol or a term to a referent: a
  definition, a notation, a convention, "let". The writer could have
  chosen otherwise, so the sentence cannot be false.
- **It asserts.** It says something of a referent that is already
  bound. The referent decides whether the sentence is true, so it can
  be false, and the reader is owed the reason. "When your reader
  reaches the period of a sentence, they should either know why each
  claim up to that point is true or know that an explanation will
  follow" (Bell, Kadets, Srinivasan, Triantafillou, Vogt, "Practical
  Suggestions for Mathematical Writing", *Notices of the AMS*, June
  2021, §3.3, "Don't leave your reader hanging").

There is no third act. Describing, explaining, comparing, summarizing,
clarifying, and "recalling what $X$ is" are names the writer gives to
assertions made without noticing. A sentence that neither binds nor
asserts points somewhere (to a use, a source, a later block) or
motivates, and it says nothing of a bound object that the reader could
check.

### The question

Read each sentence with one question, for each phrase in it that
refers to a bound object:

> What does this sentence tell the reader about the referent that its
> binding did not?

- **Nothing.** The sentence restates the binding. Delete it (`PR-76`),
  or keep it as a link to the binding.
- **Something.** The sentence asserts. Find its hypotheses, its proof
  or citation, and the block that owns it (`SEC-11`, `SEC-22`,
  `SEC-20`).

The question is asked of phrases, not of sentences, because the
assertion is often not the main clause. An adjective, an apposition, a
definite article, a table cell, a second symbol, and a block title each
attach a predicate to a referent. `SEC-23` lists the grammatical places
observed so far. A predicate in a place it does not list is found by
the same question.

A second test isolates the writer's contribution. Cover everything on
the page except the binding of $X$ and the sentence. If the reader
needs an argument to accept the sentence, the argument is the missing
proof, whatever its length.

### The signal is the feeling that no proof is needed

The sentences in the blind spot are the ones that feel like
description. "This is just what $X$ is", "of course", "clearly", "by
definition" when the sentence is not the definition, and the absence of
any urge to justify are marks of a fact held in the writer's object and
absent from the page's object. They are not evidence that the fact is
trivial. Bell et al. (§3.3, "Explain the 'obvious'") report a proofreading pass that found a false
claim preceded by "clearly", and half a dozen more on searching for
the word. An assertion outside a statement block gets no proof, so a
false one survives: `SEC-23` records one from this policy's own
evidence.

### The same difference inside a definition

A binding contains only what determines the referent. The writer's
richer object enters a definition in three ways, and each puts an
assertion where the reader cannot see or cite it.

- **A hypothesis the defining expression does not use.** The writer
  knows the theorem that matters holds under $H$, so the definition is
  stated under $H$. Delete $H$: if the defining expression still
  denotes an object, $H$ belongs to the theorems that need it, and the
  value of the object where $H$ fails is a theorem (`DEF-50`,
  `DEF-38`, `STR-8`).
- **A characterization in place of the construction.** The writer
  knows an equivalent description and offers it as the definition.
  The symbol then has two anchors. The equivalence, which was the
  content, is a theorem with no statement, and every earlier use of the
  symbol has changed meaning (`DEF-22`, `DEF-39`).
- **A consequence inside the definition block** (`DEF-16`, `DEF-44`).

The question for a definition block is the mirror of the question for
a sentence: which parts of this block did the writer choose, and which
parts are true of the result?

### Conversation is not exempt

A reply to a collaborator, a review comment, and a summary are text
about bound objects. A relation, a value, or a case distinction
reported there is an assertion with no page under it. It is written in
the document as a statement with its proof first; the reply then cites
the label.

### The opposite defect

The two acts do not make every sentence a block. A binding, a
convention, a pointer, and a motivation assert nothing and stay prose.
An assertion that one proof uses once is a step of that proof
(`SEC-20`). A sentence that repeats a proved statement in other words
is deleted, not promoted (`PR-76`). A statement block with no later
use is moved to its use or deleted (`SEC-20`). A revision that answers
"this is a claim" by wrapping every sentence between blocks in a block,
without asking what each one tells the reader, has changed the markup
and not the reading.

## The preferences under the rules

The rules on structure, notation, and register are instances of four
preferences. A passage no rule names is judged by them.

- **The reader is an expert who shares the literature, and the cost of
  a sentence is its decoding load.** A standard name, symbol, label, or
  compact object is decoded by recall, in one step, and links the reader
  to the literature's theorems and examples. A local definition,
  coinage, nickname, prose description, re-derivation, or unpacking is
  decoded by a full parse, must be checked against the standard it
  replaces, and links to nothing. Compression to the field's form — the
  term with its citation, the label, the compact object over its family
  of components, the defined symbol over its expansion — is taken at
  every opportunity (`TERM-20`, `XREF-7`, `SEC-19`, `DEF-45`, `DEF-46`,
  `PR-76`).
- **Compression is lossless.** A compressed form carries every datum of
  the expanded one. A word or symbol that drops a datum — the ambient of
  a relative construction, the component of a tuple, the map a
  relationship word asserts, the universal property "canonical" claims,
  the hypothesis a name presupposes — is an omission the reader must
  reconstruct and may reconstruct wrongly. The test is whether the
  expanded form is recoverable from the compressed one alone (`EV-11`,
  `FORM-13`, `PR-57`, `STR-5`, `MA-17`, `DEF-39`, `DIA-7`).
- **The level is the structure.** A notion is defined in the category
  where it is an instance, by conditions on objects and maps —
  containments, equalities of maps, vanishing terms of sequences — and
  never elementwise. The general construction is defined once; the
  subcategory's version is its composite with a functor; special cases,
  numerical invariants, auxiliary witnesses, and elementwise
  descriptions follow as propositions and examples; parallel notions
  are defined by one pattern (`DEF-47`, `DEF-48`, `DEF-39`, `DEF-40`,
  `DEF-41`, `DEF-42`, `TERM-18`, `SEC-12`).
- **Form is content.** The block type is the logical status of its
  content; a display is a structural unit and an inline formula a
  reference to one; a map is given with its source, its target, and its
  complete assignment; a sequence is given whole; one object has one
  spelling; the field's sentence is used for the field's statement
  (`SEC-11`, `PR-75`, `PR-77`, `NOT-6`, `TERM-19`, `SEC-7`).

Ten judgments apply the test. Each is answered by a cited rule, never by
the writer's recollection of what rigorous writing looks like.

| Judgment | Rule |
| --- | --- |
| Which formulation states the mathematics | `TERM-16`, `TERM-19`, `MA-19`, `DEF-39`, `DEF-41`, `DEF-42`, `DEF-43`, `PR-15` |
| Which hypotheses are intrinsic and which are proof artifacts | `STR-3`, `STR-8`, `DEF-50`, `CITE-6` |
| Which notation is standard, which is necessary, which is redundant | `NOT-4`, `NOT-5`, `NOT-6`, `NOT-10`, `SYM-14`, `SYM-16` |
| Which relation earns a diagram or sequence, which an equation | `DIA-7`, `DEF-40`, `PR-75`, `PR-77` |
| How to present several facts about one mathematical construction, including in an interactive figure | [`DIA-9`](references/diagrams.md#dia-9-compose-the-relation-before-annotating-it) |
| Which construction is foundational, which an immediate consequence | `DEF-16`, `DEF-22`, `DEF-44`, `DEF-45`, `SEC-16`, `SEC-18`, `SEC-19`, `STR-6` |
| Which fact is obvious, which needs a proof or a citation | `PR-9`, `EV-1`, `CITE-1`, `CITE-7`, `CITE-8`, `SEC-6` |
| Which name is a handle into the literature, which a coinage | `TERM-20`, `TERM-16`, `NOT-4`, `XREF-7`, `SEC-19`, `DEF-45` |
| Which relationship word names a map, which stands where one belongs | `EV-11`, `FORM-13`, `PR-57`, `DIA-7`, `DEF-40` |
| Which annotation is a sentence defect, which owes a construction, a theorem, a placement, or a level | `DEF-49`, `SEC-20`, `SEC-21`, `CITE-9`, `TERM-20`, `DEF-41` |
| Which direction a map runs | `SYM-17`, `NOT-2`, `EV-11` |

## Gradients

Each axis below runs from an underspecified formulation through an
overshoot to the target. The overshoot is a defect of the same rank as
the underspecification: a revision that lands there has moved along the
axis without reaching the mathematics. The rules column names the tests
that decide the position.

| Axis | Underspecified | Overshoot | Target | Rules |
| --- | --- | --- | --- | --- |
| Maps | "the map factors through the kernel" | the lift, its triangle, and a sentence restating each, at every occurrence | the lift and its triangle where the argument uses them; the kernel's notation thereafter | `EV-11`, `EV-8`, `DIA-7`, `PR-76` |
| Ambient category | a morphism by its "underlying function"; a Hom-object as a set; "underlying" for a component of a pair | arrows and "forgetful" around an argument that runs on elements | the construction in the category where it has its universal property; Hom-objects with their structure; a component by its symbol or by the named functor | `FORM-11`, `FORM-12`, `FORM-13`, `MA-18` |
| Precision | "the image subobject determined by $f$" | "injective monomorphism"; a paragraph of category terminology | $\operatorname{im}(f)$; the signature with its defining equation | `PR-76`, `PR-77`, `NOT-10` |
| Set theory | "the underlying set of the cokernel consists of classes" | categorical vocabulary as a reformulation after the fact | the adjoint and its kernel; the structure organizes the argument | `MA-18`, `DEF-39`, `STR-1` |
| Diagrams | prose for a pullback | a display for every declaration; one construction over several displays | the square when the relation is diagrammatic; one display per construction | `DIA-7`, `PR-75`, `PR-77` |
| Constructions | variants by near-identical formulas; the special case defined first, elementwise, in the subcategory alone | named variants with no relation between them; the general case stated and the special case re-defined beside it | one general construction; variants as fibers and pullbacks; the subcategory's version as the composite with the reduction functor; the named special case as an example; the standard construction at its owner | `DEF-42`, `DEF-48`, `SEC-12`, `DEF-41` |
| Definitions | a formula-dependent definition; a property defined through a derived invariant or the existence of a witness; consequences inside the block; a general notion redefined at its special case | a characterization through machinery the notion is not an instance of | the definition in the framework where the notion is an instance; the condition on the structure, with the invariant and the witness as propositions; consequences as propositions; the general notion recalled at its owner and the special case defined through it | `DEF-41`, `DEF-47`, `DEF-16`, `DEF-22`, `DEF-45` |
| Theorems | a recipe as the statement; the claim after a paragraph of constructions | notation setup as the statement | the assertion, first after its hypotheses; the construction in the proof | `SEC-16`, `SEC-18`, `DEF-44` |
| Hypotheses | an unjustified restriction | the hypotheses one proof used | the claim's hypotheses, in the block; a definition with only the hypotheses its defining expression uses | `STR-8`, `STR-3`, `DEF-50`, `CITE-6` |
| Notation | an alias for a standard construction; two symbols or two spellings for one object; a nickname for a result; a relative notion with no ambient; components extracted from a graded functor | a name for every map | standard, minimal, stable; one spelling per construction; the ambient in the symbol; the functor as the functor | `NOT-4`, `NOT-5`, `NOT-6`, `NOT-10`, `NOT-11`, `XREF-7`, `PR-57` |
| Sameness | a relation asserted with no map: "the same", "coincide", "agrees canonically", "factors through", "differs from" | "canonical" asserted after a choice, or with no universal property proved | the specified isomorphism; the drawn lift; naturality; independence of the choice | `EV-11`, `MA-1`, `DIA-7` |
| Classification | elementary conditions; one case of a trichotomy with the others named in passing; a congruence with no statement of what it classifies | a local classification with no global object | the global structural formulation, with the local description as its consequence; the whole classification — every class, the deciding invariant, the enumeration — as one theorem with its citation | `DEF-41`, `TERM-16`, `SEC-21`, `EX-3` |
| Provenance | an unsupported claim; "consequently" and "classical" with no antecedent or locator | a citation in place of the statement or construction | the complete statement with its provenance | `CITE-1`, `CITE-6`, `CITE-7`, `CITE-8`, `EV-9` |
| Scholarly credit | a generated derivation described as an original proof | a supporting reference presented as evidence of authorship | credit for the result and the method, with prior work compared before a novelty claim | `CITE-10` |
| Density | pedagogical overexplanation; classical background re-exposed | technical density with no reader | economy calibrated to the reader | `PR-18`, `PR-9`, `PR-76`, `SEC-19` |
| Register | "objects satisfying $P$ form a subcategory"; a standard statement in a paraphrased locution | formal register with no formal content | "the $P$-objects form a full subcategory", when that is the claim; the field's sentence for the field's statement | `PR-15`, `TERM-16`, `TERM-19` |
| Generality | the lattice defined before the pairing; nondegeneracy inside the definition of a lattice; unimodularity before $I$-modularity; the signature as a pair of integers; a local–global condition quantified over places | general hypotheses over the special case's proof: "for a ring $R$" where the argument uses $\mathbb Z$ | general pairings, then bilinear modules, then lattices; nondegenerate lattices as a full subcategory; $I$-modular with $I=R$ the unimodular case; the signature indexed by the real places; an invariant defined on the structured object and restricted; the adelic object with the local family as its projection | `TERM-18`, `DEF-42`, `DEF-46`, `SEC-12`, `SEC-9`, `STR-8` |
| Families | a form defined pointwise; the quadratic module by inline relations; one $f^*$ as "functoriality" | a representing object named and never used; the fibers still defined one by one | $\mathbf{Bil}_{R,W}(M)=\operatorname{Hom}(T_R(M)_2,W)$ and $\mathbf{Quad}_{R,W}(M)=\operatorname{Hom}(\Gamma^2_R(M),W)$; the category over all $W$ with the fixed-value categories as its fibers; pullback as the contravariant functor; $\Gamma^2_R(M)$ at its owner | `PR-41`, `PR-55`, `DEF-42`, `SEC-12`, `TERM-10` |
| Categories | "the category of lattices" with no morphisms; a functor as a "function"; $\perp$ as an operation; a functor applied to one object of a Hom-set and to no morphism | the names with the data absent: "monoidal" with no unit, "natural" with no square, "functor" with no action on morphisms | objects, morphisms, composition, identities; the functor with its action on morphisms at the defining occurrence, used on both sides of the Hom-set; the monoidal tuple with its coherence; the naturality square | `MA-13`, `MA-20`, `PR-14`, `PR-67`, `FORM-12`, `MA-18` |
| Obstructions | a property of one map stated alone, with no sequence measuring its failure; a surjectivity sentence with no sequence | a sequence truncated to the fragment a computation needs; a codomain truncated to the image; "exact" with an undefined term | the full exact sequence with each term named, the natural codomain and the continuation cokernel; the extension class and its splitting | `DEF-39`, `DEF-40`, `EV-9`, `EV-11`, `CITE-7` |
| Counting | a count, or a set of representatives, with no classifying structure under it | a groupoid named and then counted by hand; "groupoid cardinality" for a plain count | the groupoid as a construction; embeddings, comparison morphisms, and classes distinguished; the class set as $\pi_0$, the class number as its cardinality, the mass as the groupoid cardinality | `DEF-43`, `DEF-40`, `NOT-4`, `TERM-7` |
| Ontology | the set-level statement with no derived object | "homotopy pullback" or "derived" with the projections and coherence absent | the derived or higher-categorical object with its projections and coherence; the classical statement as its truncation | `DEF-9`, `DEF-36`, `DEF-32`, `STR-4` |
| Coordinates | the form as a matrix; properties of the form as determinant conditions; a codomain coarser than the construction determines | "intrinsic" asserted over an argument that computes in a basis | the form as a morphism; the Gram matrix after a basis is chosen; properties through the adjoint and its sequence; the codomain the construction determines, with the monomorphism into the coarse object named | `DEF-39`, `PR-58`, `PR-61`, `SYM-16`, `EV-10` |
| Fluency | a local term, symbol, or adjective where the document or the literature already has one; a first-principles definition of a notion the literature names; a hypothesis named by an undefined term; an established object re-described in prose | a local name recorded beside the standard one; the literature's notion in the place of a notion that the author defines with different data | the established term and symbol, with its citation, and the document's definition as its instance; the author's own notion under the author's name, with the standard notion as the case it recovers; the document's own symbol at every occurrence, including every later statement; the hypothesis written as its condition; semantic macros with their operands | `TERM-16`, `TERM-17`, `TERM-19`, `TERM-20`, `TERM-7`, `MA-19`, `NOT-4`, `NOT-6`, `NOT-7`, `DEF-51` |
| Architecture | a catch-all chapter; a fact filed where it was first needed; classical background exposed at the document's own level | chapters named after theories whose bodies are lists of facts | general pairings, bilinear modules, lattices, discriminant forms, then the definite, indefinite, hyperbolic, embedding, and arithmetic theories; Eichler and Miranda–Morrison theory as developments of their own; classical notions cited at first use | `SEC-9`, `SEC-12`, `SEC-13`, `SEC-14`, `SEC-15`, `SEC-19` |
| Blocks | a Proposition as a container for a definition, a computation, and a remark; a claim inside a definition; a definition inside an example; a result inside a remark; the claim or the defined term after a paragraph of constructions | typed blocks with the wrong types: a Theorem for a computation, a Lemma for a definition's consequence | one lede per block, first after its hypotheses; the block type as the logical status of its content; claim and hypotheses in the block, the construction in the proof; a definition's consequences as a proposition after it; a computation as an example; a failed implication as a counterexample; a characterization as a proposition, not the definition; the equality or containment of two defined objects as a proposition, not a "comparison" remark or table; every sentence between blocks that has the form of a claim as a labelled statement | `DEF-44`, `SEC-11`, `SEC-7`, `SEC-16`, `SEC-18`, `SEC-22`, `SEC-23`, `DEF-16`, `DEF-22`, `EX-2`, `PR-64` |
| Commentary | a sentence about the mathematics in place of the mathematics: that a notion is standard, carries more information, differs from another, is defined independently of another, or behaves additively; a causal metaphor for an implication | the commentary kept with a formula appended | the statement with its hypotheses and citation; the equations; the map that separates the two notions; the comparison of two objects with the hypotheses of equality and the separating element; the implication in logical vocabulary | `PR-51`, `PR-52`, `PR-74`, `PR-78`, `PR-79`, `EV-11`, `CITE-4`, `SEC-17` |
| Level | a theory organized over the field of fractions $K$ while its objects live over the ring $R$: idempotents of $K[G]$, auxiliary cokernels, scalar extension in the definitions | the ring renamed, the constructions still rational | kernels of $R[G]$-endomorphisms, saturations, and complements as the definitions; base change as a proof step | `DEF-49`, `MA-16`, `NOT-5`, `TERM-18` |
| Direction | an isomorphism written from the whole to the sum of its parts | an arrow with a formula in neither direction | the map the inclusions induce, from the sum, decorated once proved | `SYM-17`, `NOT-2`, `EV-11` |
| Sources | the source's convention, sign, and reading instruction inside the statement; a hypothesis named after its source | a result re-derived from memory | the result in the document's conventions with the source cited; the translation once, at the definition | `CITE-9`, `CITE-1`, `TERM-7` |
| Consumers | a true proposition with no block that uses it; an example or corollary appended to give it a purpose | — | the block before its consumer, or deleted | `SEC-20`, `SEC-6`, `SEC-9` |

## Oscillation gate

A one-directional instruction, "write the structure," produces the
opposite defect: verbalized formalism, gratuitous displays, categorical
vocabulary in place of categorical reasoning. A revision that patches a
reported defect with its opposite does not converge. The gate is
mandatory and has no judgment clause.

**Trigger.** A review reports, at a location revised in response to an
earlier review, a defect in the opposite family from the earlier report:
precision asked and formalism reported, or the reverse; a symbol asked
and overdefined notation reported, or the reverse; a display asked and
unreadable displays reported, or the reverse.

**Consequence.** Stop editing the sentence. Write down three facts
before the rewrite: the object or claim in the notation of the subject's
standard source; what the reader must know at this point that the
notation does not state; the hypotheses the claim needs. Rewrite the
passage from those facts, then apply the test above to each sentence of
the rewrite.

A writer who cannot name the standard source's formulation has not
reached the rewrite step (`TERM-16`, `DEF-41`).

## Annotation gate

A proposal answering a review annotation is judged by how the theory
develops after it, not by whether the annotated sentence now reads
correctly. A technically elaborate proposal can satisfy the literal
wording of an annotation and violate its intent: more notation for a
precision request, a named comparison morphism for a hidden map, an
appended example for a block with no purpose. The gate is mandatory and
has no judgment clause.

**Trigger.** A review annotation on a mathematical document, or a
proposal written in answer to one.

**Consequence.** Record five facts before writing the proposal. A
proposal written without them is a draft and is not reported as
remediation.

1. **Class.** Which of these the annotation reports: an established
   construction written in a local form (`TERM-20`, `DEF-41`, `NOT-4`);
   a theorem or a classification owed (`SEC-21`, `SEC-20`, `EX-3`); a
   block in the wrong place (`SEC-20`, `SEC-9`, `SEC-12`); a theory at
   the wrong level (`DEF-49`, `FORM-11`, `SYM-16`); or a sentence
   defect (`PR-*`, `EV-*`). Only the last is fixed at the sentence.
2. **Sweep.** Every instance of the reported mechanism in the
   manuscript, with its location. One proposal covers all of them.
3. **Notation ledger.** For each symbol the proposal uses: the label
   of its defining occurrence, with its source, target, direction, and
   hypotheses; or the standard source that defines it, with the
   citation; or the new defining occurrence the proposal adds. A
   precision annotation on an object the document already has is
   answered with that object's established notation, never with a new
   symbol, a new category, a comparison morphism, or a universal
   construction (`MA-19`, `NOT-5`, `SYM-17`).
4. **Transformation scope.** The judgment rules the proposal applies,
   each where its test decides it. The annotated location is one of
   those places. A proposal that applies a rule at the annotated
   location alone, or that reports the opposite family from the
   earlier review, triggers the oscillation gate.
5. **Level and consumer.** The ring or category the proposal's
   definitions live in, and the block that uses each statement block
   the proposal adds (`DEF-49`, `FORM-11`, `SEC-20`). A block with no
   consumer is moved to one or deleted.

## Scope

The rules govern contributor-written mathematical copy: chapters, pages,
definition and theorem blocks, examples, remarks, solutions, resource
descriptions, headings, introductions, and public project descriptions. They
govern structure, exposition, rigour, precision, linking, and the relationship
that the copy sets up with its readers and with other authors.

They do not decide which definition, generality, or foundations a document
adopts. That mathematics comes from the sources the document draws on and from
its house conventions. A quoted source statement, such as an exam problem,
keeps the source's wording and notation.

When the copy is made from the author's own source (notes, a draft, an
earlier manuscript), that source decides the definitions, their names, and
their generality. [[writing/source-fidelity/source-fidelity|working from a source]]
governs what the transfer changes, and it applies before the rules below. A
rule here that prefers the literature's term or formulation applies to a notion
of the author's source only when that notion is the literature's notion
(`DEF-51`). A notion that the author defines differently from the textbook is the
content of the document. It is not a defect of terminology, precision, or
rigour, and no rule of this policy replaces it with the textbook's.

## House conventions

Each repository's `CONTRIBUTING.md` fixes what depends on its medium and
audience:

- the syntax of numbered blocks and the list of block classes (`DEF-4`);
- the reference resolver, its label format, and the link syntax (`XREF-1`,
  `XREF-4`, `XREF-5`);
- the mark for a term at its defining occurrence (`DEF-26`);
- the audience, and so the level that `PR-18` protects;
- the default ontology. `DEF-8` to `DEF-14` apply where the house adopts the
  derived and homotopical ontology;
- the proof obligation: whether every claim in a statement block is proved,
  or whether a standard result may be stated with a citation and no proof
  (`SEC-6`, `EX-2`);
- whether one definition block may define an explicitly enumerated family of
  predicates on the same data (`DEF-15`);
- whether a pullback square is drawn where fiber-product notation is used, or
  is reached through the linked definition of the fiber product (`MA-8`);
- where open problems and deferred generalizations are recorded outside the
  document (`PR-72`);
- rules that exist only for that repository, under that repository's own
  codes.

A house convention adds a mechanism. It does not restate, weaken, or renumber
a rule here. Examples in the references use one house's syntax (`\ref`,
`::: {#def-…}`, `@def-…`); read them with the house's own mechanism.

## Families

Load the family file for the defect under review. Each file is a list of rules
in code order.

| Family | Codes | Governs | File |
| --- | --- | --- | --- |
| Authorial stance | `STANCE-*` | The relationship that copy sets up with readers, authors, and institutions. | [authorial-stance](references/authorial-stance.md) |
| Research questions | `STANCE-22` | From a result to a consequence, expectation or open question, with examples from arXiv. | [Questions and conjectures](references/authorial-stance.md#stance-22-follow-a-result-with-a-mathematical-question) |
| Prose | `PROSE-*` | Sentences that spend attention on an imagined teaching situation instead of mathematics. | [prose](references/prose.md) |
| Resource descriptions | `RESOURCE-*`, `PROVENANCE-*` | Resource pages, bibliographic annotations, and source claims. | [resource-descriptions](references/resource-descriptions.md) |
| Precision | `PRECISION-*` | Prose that stands in for a definition, scope, object, or universal property. | [precision](references/precision.md) |
| Prose tells | `PR-*` | Sentence-level defects in mathematical writing. | [prose-tells](references/prose-tells.md) |
| Evasion | `EV-*` | Prose that stands in for mathematical work not done. | [evasion](references/evasion.md) |
| Mathematical tells | `MA-*` | Colloquial or reinvented parlance for a standard notion. | [mathematical-tells](references/mathematical-tells.md) |
| Terminology | `TERM-*` | Foreign, coined, colliding, or shifting terms. | [terminology](references/terminology.md) |
| Definitions | `DEF-*` | Defining occurrences, the form of a definition, and the default ontology. | [definitions](references/definitions.md) |
| Cross-references | `XREF-*` | Links to blocks, pages, and defining occurrences. | [cross-references](references/cross-references.md) |
| Citations | `CITE-*` | Bibliographic citation. | [citations](references/citations.md) |
| Diagrams | `DIA-*` | Authored commutative diagrams. | [diagrams](references/diagrams.md) |
| Formation conventions | `FORM-*` | Universes, pullbacks, repleteness, nerves, truncation, and induced functors. | [formation-conventions](references/formation-conventions.md) |
| Notation | `NOT-*` | Meaning and consistency of symbols. | [notation](references/notation.md) |
| Symbols and binding | `SYM-*` | Declaring symbols, maps, and data before use. | [symbols-and-binding](references/symbols-and-binding.md) |
| Properties and structure | `STR-*` | Chosen structures and stated hypotheses. | [properties-and-structure](references/properties-and-structure.md) |
| Examples | `EX-*` | The form and status of examples. | [examples](references/examples.md) |
| Axioms | `AX-*` | Stating axioms inside definitions. | [axioms](references/axioms.md) |
| Parentheticals | `PAR-*` | What a parenthetical may carry. | [parentheticals](references/parentheticals.md) |
| Section structure | `SEC-*` | Statement blocks as the skeleton of a section; the placement and titles of chapters. | [section-structure](references/section-structure.md) |

[Recurring patterns](references/recurring-patterns.md) groups the rules by the
failure that produced them.

## Applying the policy

- A tell is stylistic; the defect is usually missing mathematics. The fix for
  an `EV-*`, `PRECISION-*`, or `PR-30`-type finding is the definition, the
  named map, or the stated theorem, not a nicer phrase.
- Read the whole artifact for `STANCE-*`. The defect is a relationship that
  many small sentences set up, not one adjective.
- Before applying a writing correction, find the rule it instantiates and
  cite it. If no rule covers it, record the new rule here in the same change.
- Apply the sentence test in both directions. A finding of missing structure
  and a finding of verbalized formalism are one defect seen from two sides; a
  fix that trades one for the other triggers the oscillation gate.
- A proposal answering a review annotation passes the annotation gate
  before it is written: its class, its sweep, its notation ledger, its
  transformation scope, and its level and consumer are recorded first.
- Never write a definition or a citation from memory. Read the source and
  transcribe from it (`DEF-2`, `CITE-1`).
- The source of a notion is the place that defines it: the author's notes for
  a notion that the author introduces, the literature for a notion of the
  literature. Transcribe each from its own source. A textbook is not the
  source of the author's notion (`DEF-51`).
- The [[policy-index/SKILL#policy-registry|Bridge-Burning Policies]] also
  apply to every artifact that this policy governs.

## Not flags

Standard mathematical hedging and signposting that carry real content are not
violations: "provided", "up to isomorphism", "without loss of generality", a
genuine sign or normalization convention, and a remark that explains a real
subtlety in context. The test is whether removing the phrase removes
information. A tagline removes none.

## Maintaining this policy

The **Yes/no examples** in the family files pair an observed manuscript
defect with a worked mathematical replacement and a deciding test.
Use the replacement's hypotheses and conventions when applying it.
An annotation identifies the passage; the calculation or cited source
supports the mathematics of the replacement.

The current examples draw on a live `GET /v1/annotations` read from
the local Zettlr API on 2026-10-13. Selection used descending
`createdAt` across all returned states.

| Selection | Value |
| --- | --- |
| Returned annotations | 314 |
| Latest annotations inspected | 300 |
| Newest creation timestamp (UTC) | 2026-10-10T11:15:03.002Z |
| Oldest selected creation timestamp (UTC) | 2026-10-04T19:33:50.390Z |

Each example records its annotation IDs. The quoted passages are the
API's captured manuscript text; some targets are orphaned, so these
quotations identify the reviewed text rather than the current file revision.

A change to this policy requires the same work it demands of other writing.

- Start from an observed defect. Quote the passage with its repository, file,
  revision, and heading. An invented caricature is easier to recognize than
  the plausible prose in which the defect occurred.
- Extract the general mechanism. One page supplies the evidence; the rule
  states the pattern at the level where it applies.
- Cover every correction since the last update, not only the last one.
- When reading a document for any purpose, look for new instances of the
  recorded patterns, and record each new pattern as a general rule with the
  example that shows it.
- For a stance defect, say who is judged, supervised, or spoken for, and which
  authority the writer assumes. Teach recognition and severity: show how
  repeated helpful-looking sentences set up sustained condescension or
  professional contempt. Address the temptation to reduce the defect to
  verbosity, a missing citation, or an isolated mistake.
- Make the preferred form show the actual correction. A softer command, a
  first-person suggestion, or "Suggested reading" can keep the same hierarchy.
  Replace a prescription with the knowledge it displaced and the reasons that
  support it.
- Ground every preferred form in a standard formulation, structure, or
  convention found by reading textbooks and papers. Read the standard source
  and transcribe from it. Do not invent the preferred form from memory. For a
  notion that the document's author introduces, the author's source is the
  ground of the preferred form (`DEF-51`).
- When a later correction shows that an earlier rule has the wrong model,
  rewrite or delete the earlier rule. An appended stronger rule that leaves
  the contradiction authoritative keeps the defect.
- A rule states the test that decides both directions. A rule that only
  pushes toward more formalism, or only toward less, reproduces the
  oscillation it was written to stop.
- Keep one source of truth. Integrate a new rule into its family under the
  next free code. Do not start an overlapping catalogue or a parallel policy
  document. Never reuse or renumber a code: repositories and commit histories
  cite them.
- Keep evidence apart from proposals. Observed quotations establish the
  finding. A preferred form must not invent coverage, history, or facts about
  a source.
- Do not quote a private message. Quote repository prose only.

The policy must make a difficult recognition reproducible for a later
contributor. Recording agreement, adding prohibitions, or adding policy text
does not show that it does.
