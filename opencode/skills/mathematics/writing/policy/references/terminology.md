# Terminology (`TERM-*`)

Use established mathematical terms in their standard meanings. Do not coin a
name for a notion that already has one. Do not import a term from another
field where the document owes a standard mathematical object. Do not overload a
standard word with a project-management or implementation meaning.

Terminology failures have three recurring forms:

- **Foreign-discipline substitution.** A technical term from another field is
  used where the document owes a standard mathematical object and definition.
- **Project coinage.** An undefined word is made to do mathematical work.
- **Colliding overload.** A standard word such as "kernel", "core", or
  "fiber" is reused with a project-management or implementation meaning.

Make these replacements:

| Term to avoid | Required mathematical statement |
| --- | --- |
| ontology | a specified functor, strict 2-functor, or pseudofunctor into $\mathbf{Cat}$; say *presentation of a category or 2-category by generators and relations* only after specifying those generators, relations, and closure operations |
| project lexicon | the defined categories, functors, predicates, and constructions, each with its type |
| corpus, when used for a generated object | the generated sub-2-category |
| graph or tree, when used for the whole object | a specified functor $I\to\mathbf{Cat}$, or a specified strict 2-functor or pseudofunctor $\mathcal I\to\mathbf{Cat}$; for a finite indexing poset $I$, say *tree-shaped* only when its undirected Hasse diagram is connected and acyclic |
| node | category or object, whichever is meant |
| edge | functor or morphism, whichever is meant |
| seed | generator |
| constructor | the named categorical construction or 2-functor |
| cut or axiom cut | a replete full subcategory defined by an object property, or a specified forgetful functor from structured objects |
| cut owner | the category whose objects satisfy the property, or the domain of the forgetful functor |
| cut instantiation | for $F\colon\mathcal D\to\mathcal C$ and a full subcategory $\mathcal C_P\hookrightarrow\mathcal C$, the full subcategory of $\mathcal D$ on objects $D$ satisfying $P(FD)$; or the pullback of $p\colon E\to B$ along a named map $f\colon X\to B$ |
| implication edge | the inclusion induced by a stated implication, with its proof |
| generation rule or square | the pullback of a replete full subcategory along a functor |
| minimal graph | an inclusion-minimal generating subdiagram relative to stated targets, permitted closure operations, and a specified equivalence relation on the class of presentations; uniqueness is a separate claim |
| Level-0 generic | the general construction and the parameter choice producing the instance |
| operation home | the domain, codomain, and type of the functor, natural transformation, object property, invariant, or operation |
| route | a composite or factorization of functors |
| preferred route or preferred functor | a distinguished functor or factorization with comparison maps, or an implementation dispatch policy confined to an implementation page |
| routing diamond | a commutative square, strictly or up to a specified natural isomorphism |
| tether or alignment | the specified equality, isomorphism, equivalence, natural isomorphism, or factorization |
| realization functor | the actual functor with source and target; use *forgetful functor* only when structure is forgotten and *realization* only for a defined realization construction |
| witness-level datum | the chosen basis, enumeration, presentation, section, or other auxiliary datum |
| free or torsion fiber | for a named functor $F\colon\mathcal D\to\mathcal C$, the full subcategory of $\mathcal D$ on objects mapped into the specified free or torsion full subcategory of $\mathcal C$; add finiteness only when it is a hypothesis |
| unified O | for an ordinary category $\mathcal C$, $\operatorname{Aut}\colon\mathcal C^{\simeq}\to\mathbf{Grp}$, with $O(X):=\operatorname{Aut}(X)$ as an instance |
| homsets-as-parents | the hom-bifunctor, the core groupoid, or $\operatorname{Iso}_{\mathcal C}(X,Y)$, which is a bitorsor under $\operatorname{Aut}(Y)$ on the left and $\operatorname{Aut}(X)$ on the right when $X\cong Y$ |
| residue | the missing definition or unformalized theorem |
| gap row | a documented missing formalization; this already has a precise implementation meaning |
| Synthetic layer | a provisional axiomatization, with its axioms and conjectures declared |
| base of an axiom | the property or structure and the category whose objects satisfy or support it; for a classifying fibration, its domain, codomain, and universal property |
| transport of an axiom | the pullback of the specified family along the named functor, when that family and its universal property have been defined |
| owned at or ownership, when used mathematically | the property of objects of the named category, or a chosen structured object in the fiber of a specified forgetful functor |

## `TERM-1`: Retired substitutions

These terms survived one round of editing and are withdrawn.

**Banned:** "multi-sorted signature"; "semantic interpretation"; "executable
interpretation"; Mathlib identifiers used as prose nouns.

**Preferred:** state the actual categories, functors, predicates, and
constructions. Name the mathematical functor or the implementation operation
actually meant. Restrict Mathlib identifiers to code-formatted implementation
anchors.

## `TERM-2`: "Homomorphism" for a morphism or map

Modern $\infty$-categorical and spectral literature writes "morphism" or
"map" in the relevant $\infty$-category — a morphism in $\mathbf{CAlg}$,
a map of $\mathbb{E}_\infty$-ring spectra, a morphism of commutative
algebra objects in $\mathbf{Sp}$ — not "homomorphism of commutative
rings." "Homomorphism" is classical universal-algebra language for a
set-map preserving operations, tied to the truncated story where a ring is
a set with addition and multiplication. In a document whose
rings are $\mathbb{E}_\infty$-ring spectra (DEF-13) and whose maps are maps of
spectra with $\mathbb{E}_\infty$-structure, the standard word is
"morphism" or "map."

**Banned:** "Let $\varphi\colon A\to B$ be a homomorphism of commutative
rings."

**Preferred:** "Let $\varphi\colon A\to B$ be a morphism of commutative
rings" (in a genuinely classical passage where $A = \pi_0 HA$) or "let
$\varphi\colon A\to B$ be a map of $\mathbb{E}_\infty$-ring spectra" / "a
morphism in $\mathbf{CAlg}$." Use "morphism" or "map" with the
$\infty$-category stated; in such a document, use "homomorphism" in no
passage.

## `TERM-3`: "Value module" for codomain or target

"Value module" is a coinage for the codomain or target of a bilinear
form. The standard terms are codomain, target, or value object. Do not
coin a synonym for a standard categorical term.

**Banned:** "whose value module is $B\otimes_A W$."

**Preferred:** "with codomain $B\otimes_A W$" or "with target
$B\otimes_A W$."

## `TERM-4`: "Torsion theory" with no referent

"Torsion theory" is not a mathematical object. There are hereditary
torsion pairs, $t$-structures, and localizing subcategories with torsion
functors — each with a definition. A passage that writes "a torsion
theory has been specified" invents a term with no definition, no
citation, and no construction, and uses it as if it were standard.
Name the precise structure.

**Banned:** "Over a general ring, a torsion subcategory is used only
after a torsion theory has been specified."

**Preferred:** "Over a general $\mathbb{E}_1$-ring spectrum $R$, a
torsion subcategory is used only after a hereditary torsion pair
$(\mathcal{T},\mathcal{F})$ on $\mathbf{LMod}_R$ has been specified" or "after a $t$-structure
$(\mathbf{LMod}_R^{\ge0},\mathbf{LMod}_R^{\le0})$ has been specified."

## `TERM-5`: Colloquial "lands", "property", "structure" without a precise definition

Colloquial terms "lands (in)", "property", "structure", "stuff" are used
as if their meaning were obvious — "a theorem that $F$ lands in $D_P$ is
a factorization," "being torsion-free is a property," "being a torsor is
structure" — without ever giving the precise categorical definition. Each
has a precise meaning: "$F$ lands in $D_P$" means a
factorization $F\simeq i\circ\bar F$ through the replete full inclusion
$i\colon D_P\hookrightarrow D$ (with $\bar F$ the corestriction and
$\alpha\colon F\simeq i\circ\bar F$ the specified equivalence);
"property" means the forgetful functor $U\colon\mathcal{S}\to\mathcal{C}$
is fully faithful, "structure" means $U$ is faithful, "stuff" means
$U$ is arbitrary (STR-1), each with its fiber condition. Do not use the
colloquial term in a definition, theorem, or title before the precise
term has been defined.

**Banned:** "A theorem that $F\colon\mathcal{C}\to\mathcal{D}$ lands in a
replete full subcategory $i\colon D_P\hookrightarrow D$ is a factorization
$F=i\circ\bar F$" — uses "lands in" as if defined, with no
definition of "lands in" as factorization.

**Preferred:** first define: "**Definition.** A functor
$F\colon\mathcal{C}\to\mathcal{D}$ **lands in** a replete full
subcategory $i\colon D_P\hookrightarrow\mathcal{D}$ if there exists a
functor $\bar F\colon\mathcal{C}\to D_P$ and a specified natural
equivalence $\alpha\colon F\simeq i\circ\bar F$. The triple
$(\bar F,\alpha)$ is a factorization of $F$ through $D_P$." Then
later: "Proposition: The functor $F$ lands in $D_P$ via $\bar F$ with
$\alpha$."

## `TERM-6`: "Embedding" for "monomorphism" without definition or identification

"Monomorphism" and "embedding" are used interchangeably mid-passage —
"some monomorphism $A\to B$ exists" then "a construction that uses an
embedding names a particular monomorphism" — without ever defining
either term or stating the identification. In an $\infty$-categorical
document a monomorphism is a $(-1)$-truncated map ($f$ is mono if …), an
embedding is a fully faithful functor (or, for spaces, an embedding as a
$(-1)$-truncated map with extra condition) — each with its definition. Do
not switch terms without defining the identification. State the relation
that holds in the category at hand: in $\mathbf{Set}$, a monomorphism is an
injective map.

**Banned:** "some monomorphism $A\to B$ exists … a construction that
uses an embedding names a particular monomorphism" — switches from
"monomorphism" to "embedding" with no definition of either and no link
between them.

**Preferred:** choose one term and define it, or define both and state
the identification: "A **monomorphism** ($f\colon A\rightarrowtail B$)
is … . An **embedding** is … . In
$\mathbf{Sets}$, every monomorphism is an embedding; in general …" Link
each use to its defining occurrence (XREF-5).

## `TERM-7`: Colloquial term without definition, and confabulated term that hides necessary details

A term is used as if its meaning were obvious when it is not defined
anywhere in the document and is not obvious to an undergraduate. Colloquial
terms — "apex" for the vertex of a cone, "carries," "transports,"
"identifies conventions," "value module" — and confabulated terms that
sound technical but have no referent — "torsion theory," "apex" as a
standalone noun for a terminal cone — hide necessary details. "Apex"
alone names no cone and no universal property; its standard counterpart
is the (terminal) cone $(P\to X, P\to Z)$ over $X\to Y\leftarrow Z$ that
is terminal among cones, introduced once in the definition of pullbacks.
Every technical term beyond what an undergraduate would know is defined
at a defining occurrence before use; a colloquial term is not used in its place.
A term that stands for a hypothesis does not state it. When the
condition the term abbreviates can be written in notation already on
the page, the condition is written; the term, if the document defines
it, follows as its name (`TERM-17`).

Observed in `dzackgarza/research`,
`research/lattice-theory/Isometries-and-Arithmetic-Invariants.md`
(working tree over `76d4ef22ae`), proposition "Matrix realizations of
isometry and automorphism groups", and
`references/mathematical-theory-foundations.md` at `76d4ef22ae`, Remark
26.5.

**Banned:** "the fiber … is the apex of the cartesian square";
"objects that carry both structures" (EV-2); "the discriminant package"
(EV-3); "a torsion theory has been specified" (TERM-4); "In the
homocyclic case this gives
$\Aut\qty{(\bZ/d\bZ)^n}\cong\GL_n(\bZ/d\bZ)$"; "In the homocyclic case
$A\simeq(R/I)^n$, the familiar matrix subgroup description is valid".

**Preferred:** "the fiber is the pullback $X\times_Y 1$ with its terminal
cone $(X\times_Y 1\to X, X\times_Y 1\to1)$"; "a structure on $X$ is a
chosen object in the fiber over $X$ of $U\colon\mathcal{S}\to\mathcal{C}$";
"a hereditary torsion pair $(\mathcal{T},\mathcal{F})$ has been
specified"; "when $d_1=\dots=d_r=d$, so that $A\cong(\bZ/d\bZ)^{\oplus r}$
is a free $\bZ/d\bZ$-module of rank $r$,
$\Aut_{\bZ}(A)\cong\GL_r(\bZ/d\bZ)$" — the hypothesis written as the
condition on the invariant factors already on the page.

"The local homothetic condition" is the same tell at a hypothesis: a
noun phrase for a condition the document has not stated, where the
condition is one clause in the notation on the page.

Observed in `dzackgarza/research`,
`research/lattice-theory/discriminant-forms-and-genus.md` at
`57c8eb1cb0`, definition "Local modular Jordan constituents".

**Banned:** "the local homothetic condition".

**Preferred:** the condition the phrase abbreviates, written as an
equation in the block's notation — for $\mathfrak p^k$-modularity,
"$\mathfrak p^kL_{\mathfrak p}^\vee=L_{\mathfrak p}$".

## `TERM-8`: Colloquial "cartesian square" and technical term not defined in the document

"Cartesian square" is colloquial for a pullback square and, when used
without definition, also hides a theorem: when a square's projection is
a (co)cartesian fibration and the square is a pullback in
$\mathbf{Cat}_\infty$, the projection is a (co)cartesian fibration. More
generally, any technical term beyond what an undergraduate would know —
"pullback," "cartesian fibration," "torsion pair," "annihilator," "basis"
— must be defined in the document before use, not used as if
its meaning were obvious or as if the reader will supply the definition
from prior knowledge. Colloquial and undefined technical terms are not
interchangeable with the precise defined terms.

**Banned:** "the apex of the cartesian square"; "a torsion theory has
been specified" (TERM-4); "$\mathbf{Sh}_\Sigma$ for a diagram category"
(MA-3) without definition.

**Preferred:** "the pullback square exhibiting $X\times_Y 1$" (with the
pullback defined) or "the square exhibiting the pullback."
Reserve "cartesian fibration" for the fibration property and prove when a
pullback square has that property. Define every non-undergraduate
technical term at a defining occurrence before its first use.

## `TERM-9`: "Value module" with no definition, fixing a single $W$

"Value module" is not a standard term with a defined referent and, as
used in "the value module of the forms below," asserts a single $W$
fixed for a section where the mathematics requires $W$ varying over
$\mathbf{LMod}_R$ (PR-37). Forms are $W$-valued for varying $W$; the
codomain is part of the datum $b\colon M\otimes_R M\to W$, not a global
choice.

**Banned:** "the value module $W$ of the forms below"; "fix the value
module $W$."

**Preferred:** "let $W\in\mathbf{LMod}_R$ and let $b\colon M\otimes_R
M\to W$ be a $W$-valued bilinear form" (PR-37); or "a bilinear form
valued in $W$" with $W$ quantified in the definition. Do not reify "the
value module" as a once-fixed object.

## `TERM-10`: "Presheaf" overloaded for $\mathbf{Mod}_R^{\mathrm{op}}\to\mathbf{Mod}_R$ / "$R$-module of maps" functor

A presheaf on $\mathcal C$ is a functor $\mathcal C^{\mathrm{op}}\to
\mathbf{Set}$ (stably $\mathcal C^{\mathrm{op}}\to\mathcal S$). An
$R$-module-valued functor $\mathcal C^{\mathrm{op}}\to\mathbf{Mod}_R$
is an $\mathbf{Mod}_R$-valued presheaf, or an $\mathbf{Mod}_R$-enriched
presheaf when the self-enrichment of $\mathbf{Mod}_R$ by its internal Hom is meant — not a
"presheaf" unqualified. Overloading the generic name hides which
enrichment and which $\operatorname{Bil}$ is named (the $R$-module
$\operatorname{Bil}_{R,W}(M)$ vs. the functor
$M\mapsto\operatorname{Bil}_{R,W}(M)$) and adds no content beyond
"functor," since
$\operatorname{Bil}_{R,W}(M)=\operatorname{Hom}_R(M\otimes_R M,W)$ is
already functorial in $M$ by the Hom — $f\mapsto (f\otimes_R f)^*$.

Concrete standards:

* **Presheaf:** $\operatorname{PSh}(\mathcal C):=
  \operatorname{Fun}(\mathcal C^{\mathrm{op}},\mathbf{Set})$, stably
  $\operatorname{Fun}(\mathcal C^{\mathrm{op}},\mathcal S)$ (Stacks Project,
  Tag 00VG; Lurie, HTT 0.6.5).

* **$R$-module-valued:** a functor $\mathbf{Mod}_R^{\mathrm{op}}\to
  \mathbf{Mod}_R$ is an $\mathbf{Mod}_R$-valued presheaf on
  $\mathbf{Mod}_R$, equivalently an $\mathbf{Mod}_R$-enriched presheaf via
  the self-enrichment of $\mathbf{Mod}_R$ by its internal Hom. Name the enrichment when it
  matters.

* **At the point of use:** no "defines a presheaf" to name functoriality
  that is already the Hom's.

**Banned:** "Pullback along $f\colon M\to N$ sends $b$ to
$f^*b(x,y)=b(fx,fy)$, and defines a presheaf
$\operatorname{Bil}_{R,W}\colon(R\text{-}\mathbf{Mod})^{\mathrm{op}}\to
R\text{-}\mathbf{Mod}$."

**Preferred:** "$\operatorname{Bil}_{R,W}(M):=
\operatorname{Hom}_R(M\otimes_R M,W)$ as $R$-module, functorial in $M$
by $(f\colon M\to N)\mapsto (f\otimes_R f)^*\colon
\operatorname{Hom}_R(N\otimes_R N,W)\to\operatorname{Hom}_R(M\otimes_R
M,W)$, $f^*b(x,y)=b(fx,fy)$ as the element formula for $(f\otimes_R f)^*b$."
If the word is needed, "as an $\mathbf{Mod}_R$-valued presheaf on
$\mathbf{Mod}_R$ (resp. $\mathbf{Mod}_R$-enriched presheaf via the
self-enrichment of $\mathbf{Mod}_R$)"; otherwise just "as a functor
$\mathbf{Mod}_R^{\mathrm{op}}\to\mathbf{Mod}_R$."

## `TERM-11`: Bare "maps $M\to W$" with no category — egregiously imprecise, and wrong for quadratics

"Map $M\to W$" unqualified in $\mathbf{Mod}_R$ means morphism in
$\mathbf{Mod}_R$ — i.e. $R$-linear. A quadratic $q\colon M\to W$ is
*not* $R$-linear (and not a morphism in $\mathbf{Mod}_R$); it is a
function on underlying sets for the forgetful
$U\colon\mathbf{Mod}_R\to\mathbf{Set}$ satisfying $q(rx)=r^2q(x)$ and
$R$-bilinearity of the polarization
$b_q(x,y):=q(x+y)-q(x)-q(y)$. "Maps $M\to W$" without "of sets" / "of
underlying sets" / "in $\mathbf{Set}$ after $U$" therefore names the
wrong hom, hides which forgetful is meant (Set vs. $\mathcal S$ vs.
anima stably matters), and leaves no object to enrich — the later "as
$R$-module, under pointwise operations" then has no category to attach
to.

This is the general form behind PR-37/PR-38: a set-level datum
described as if it were a morphism in the ambient $R$-linear category,
mislocating structure and forcing filler.

Concrete standards — name the category, and use the classifier so no
"maps $M\to W$" is needed:

* **Underlying sets:** let $U\colon\mathbf{Mod}_R\to\mathbf{Set}$ be the
  forgetful. A quadratic function is a map $U(M)\to U(W)$ in
  $\mathbf{Set}$ with those two conditions. Stably $U\colon\mathbf{LMod}_R
  \to\mathcal S$.

* **Classifier (so no "maps $M\to W$" to describe):** fix the divided
  power (Whitehead) classifier $\Gamma^2_R$ once, at a defining occurrence, with its
  universal property. Then
  $\operatorname{Quad}_{R,W}(M):=\operatorname{Hom}_R(\Gamma^2_R(M),W)$
  as $R$-module (stably
  $\mathbf{RHom}_R(\mathbf{\Gamma}^2_R(M),W)$). Its underlying set is the
  set of functions $U(M)\to U(W)$ satisfying the quadratic condition;
  its $R$-module structure is the self-enrichment of $\mathbf{Mod}_R$ on
  that Hom, not "pointwise via $W$" on a set of maps whose category was
  never named. Similarly $\operatorname{Sym}_{R,W}(M):=
  \operatorname{Hom}_R(\operatorname{Sym}^2_R(M),W)$ for symmetric,
  $\operatorname{Bil}_{R,W}(M)=\operatorname{Hom}_R(M\otimes_R M,W)$ as
  above — each Hom classifies the flavour, no element-level "maps
  $M\times M\to W$ / $M\to W$" to re-spell.

**Banned:** "of maps $q\colon M\to W$ for which $q(rx)=r^2q(x)$ and …"
with no "of sets / of underlying sets / in $\mathbf{Set}$ after $U$";
"Let $\operatorname{Quad}_{R,W}(M)$ be the $R$-module, under pointwise
operations, of maps $M\to W$ …"

**Preferred:** "Let $U\colon\mathbf{Mod}_R\to\mathbf{Set}$ be the
forgetful. A **quadratic form** on $M$ valued in $W$ is a function
$q\colon U(M)\to U(W)$ with $q(rx)=r^2q(x)$ and $b_q(x,y)$ $R$-bilinear"
— or, classifier-first and with no "maps $M\to W$": "Put
$\operatorname{Quad}_{R,W}(M):=\operatorname{Hom}_R(\Gamma^2_R(M),W)$ as
$R$-module. Its elements are the functions $U(M)\to U(W)$ with that
condition." Name $\mathbf{Set}$ / $U$ when the map is not $R$-linear;
for bilinear/symmetric/quadratic never write bare "maps $M\to W$" or
"$M\times M\to W$" once the classifier ($\otimes$, $\operatorname{Sym}^2$,
$\Gamma^2$) is defined.

"$R$-linear" as the whole type of a map between structured objects is
the same imprecision from the other side: it names the forgetful
category where the document has the structured Hom-set, so "an
$R$-linear map $f$ with $b_N(fx,fy)=\lambda b_M(x,y)$" is
"$f\in\Hom_{\mathbf{Bil}_R}(M(\lambda),N)$" (`SYM-14`, `MA-20`).

Observed in `dzackgarza/research`,
`research/lattice-theory/Isometries-and-Arithmetic-Invariants.md` at
`ab530c1dcc`, the definition of a similarity of scale.

**Banned:** "A *similarity of scale* $\lambda\in R$ … is an $R$-linear
map $f$ with".

**Preferred:** "$f\in\Hom_{R\text{-}\mathbf{Mod}}(M,N)$" when the
module category is meant; "$f\in\Hom_{\mathbf{Bil}_R}(M(\lambda),N)$"
when the condition makes it a morphism of forms.

## `TERM-12`: "Quadratic refinements" with no defined refinement relation — fossilized adjective with no map

"Refinement" is plausible because the polar
$b_q(x,y):=q(x+y)-q(x)-q(y)$ does give a map
$\gamma^*\colon\operatorname{Quad}_{R,W}(M)\to\operatorname{Bil}_{R,W}(M)$,
$q\mapsto b_q$, so a $q$ with $b_q=b$ can be called a quadratic refinement
of $b$. That meaning requires the named $R$-linear
$\gamma^*\colon\operatorname{Hom}_R(\Gamma^2_R(M),W)\to\operatorname{Hom}_R(M\otimes_RM,W)$
(induced by $\Gamma^2_R(M)\xrightarrow{\gamma}\operatorname{Sym}^2_R(M)\to M\otimes_R M$)
to be defined, with its (non-)injectivity/surjectivity and fiber discussed —
is a refinement a section, a lift, a fiber over $b$? No $\gamma^*$ was named
and no $\ker(\gamma^*)/\operatorname{coker}(\gamma^*)$ was stated, so there
is no sense, even informally, in which either direction could be called a
refinement, and "quadratic refinements" is just "quadratics" preceded by a
math-adjacent word with no referent. It is also nonstandard in the
direction used here: the associated object is the bilinear *polar* $b_q$
of $q$, not $q$ "refining" $b$ without the map.

Concrete standard — name $\gamma^*$ and its fiber, then "refinement" is
the fiber:

"**Definition.** Put
$\operatorname{Quad}_{R,W}(M):=\operatorname{Hom}_R(\Gamma^2_R(M),W)$ and
$\operatorname{Bil}_{R,W}(M):=\operatorname{Hom}_R(M\otimes_RM,W)$ as
$R$-modules. The $R$-linear
$\gamma^*\colon\operatorname{Quad}_{R,W}(M)\to\operatorname{Bil}_{R,W}(M)$
sends $q$ to its polar $b_q(x,y)=q(x+y)-q(x)-q(y)$. A **quadratic
refinement** of $b\in\operatorname{Bil}_{R,W}(M)$ is a $q$ with
$\gamma^*(q)=b$ — i.e. a point in the fiber over $b$."

**Banned:** "quadratic refinements retain …" with no $\gamma^*$,
no $b$, no fiber.

**Preferred:** "the fiber of $\gamma^*\colon\operatorname{Quad}_{R,W}(M)\to
\operatorname{Bil}_{R,W}(M)$ over $b$" / "the set of $q$ with $b_q=b$"
with $\gamma^*$ named; or just "$q\in\operatorname{Quad}_{R,W}(M)$."

The same adjective appears as a verb: "refining its length $v^2$" for
the pair $(\divisibility_L(v),[v^*])$ asserts a map from the pair to $v^2$ that
does not exist — $v^2$ is determined by $(\divisibility_L(v),[v^*])$ only
modulo $2\divisibility_L(v)^2$ — so "refines" names no relation and the
sentence is false.

Observed in `dzackgarza/research`,
`research/coble/compactifications/scattone-cusp-method.md` (working
tree over `9be9b833a6`), the remark under "Divisibility and the
discriminant group".

**Banned:** "refining its length $v^2$."

**Preferred:** "$(\divisibility_L(v),[v^*])$ determines $v^2$ modulo
$2\divisibility_L(v)^2$:
$v^2\equiv\divisibility_L(v)^2\,q_L([v^*])\pmod{2\divisibility_L(v)^2}$" — the relation
that holds, as an equation.

## `TERM-13`: "Discriminant setting" is not a mathematical object — the object is the category of torsion bilinear/quadratic modules

There is no mathematical object called a "setting." What is meant is a
*category* — torsion $R$-modules with nondegenerate $W$-valued forms,
e.g. finite $\mathcal O_X$-modules, $D_L:=L^\vee/L$ with
$\mathbb Q/\mathbb Z$- or $\mathbb Q/2\mathbb Z$-valued form — which
has not been defined. Sign-posting it here in a sentence about $2W=W$
also inverts dependency order and violates theory-of-mind: only
$\operatorname{Bil}_{R,W}(M)$ for general $M\in\mathbf{Mod}_R$ has been
defined; lattices, duals $L^\vee:=\operatorname{Hom}_R(L,R)$, finite
quotients $D_L$, and their induced torsion forms are later, so the
reader does not yet know what "discriminant" means. A general
$\operatorname{Bil}/\operatorname{Quad}$ cannot be motivated by a
specialization that has not been introduced.

Concrete standards:

* **Object, not setting:**
  "**Definition.** Let $\mathbf{TorBil}_{R,W}$ (resp.
  $\mathbf{TorQuad}_{R,W}$) be the category whose objects are pairs
  $(T,\bar b)$ with $T\in\mathbf{Mod}_R$ torsion of finite length and
  $\bar b\colon T\otimes_R T\to W/\operatorname{Val}$ nondegenerate
  $W$-valued torsion bilinear (resp. quadratic) form."

* **Discriminant as object of that category, defined later:**
  "**Definition.** For a lattice $L$ with $b\colon L\otimes L\to R$
  nondegenerate, put $D_L:=L^\vee/L$ and let $\bar b$ / $\bar q\colon
  D_L\to\mathbb Q/\mathbb Z$ ($\to\mathbb Q/2\mathbb Z$ for quadratic) be
  the induced torsion form."

**Banned:** "in the discriminant setting."

**Preferred:** name the category
$\mathbf{TorBil}_{R,W}$ / $\mathbf{TorQuad}_{R,W}$ when it is defined,
and the object $(D_L,\bar q)$ when $L$ is defined; do not sign-post
discriminants in the general $\operatorname{Bil}/\operatorname{Quad}$
section before lattices and $L^\vee/L$ exist.

**In the literature.** [arXiv:1607.01324, PDF p. 7](https://arxiv.org/pdf/1607.01324#page=7) — “We let $A_\Lambda := \operatorname{Hom}(\Lambda,\mathbb Z)/\Lambda$ be the discriminant group of $\Lambda$.” The preceding pairing gives the inclusion $v\mapsto(v,-)$ implicit in the quotient. Give that map when the identification is new.

## `TERM-14`: "Index" always means $p-q$, "signature" always means the full tuple $(p,q)$ or $(p,q,r)$ — not vice versa

Competing conventions abound — manifold theory / $L$-theory
($\sigma(M)=p-q$ called "signature"), arithmetic lattices (often
"signature $(p,q)$" called "index"), Sterk-style indefinite lattices
("signature $(p,q)$" vs. "$2$-elementary $(r,a,\delta)$"), etc. —
but under this rule **index** always means the integer

$$ \operatorname{ind}(b):=p-q\in\mathbb Z, $$

and **signature** always means the full tuple

$$ \operatorname{sig}(b):=(p,q)\quad\text{or}\quad(p,q,r)\in\mathbb Z^2\text{ resp. }\mathbb Z^3 $$

(with $r:=\dim\operatorname{rad}$, $p+q+r=n$ when defined). This abuse
is not pedantry: the Hodge index theorem computes $p-q$ and *deduces*
$(p,q)$ (since $p+q=n-r$ is known), so calling $p-q$ the *index* is
philosophically correct — it is the Fredholm / operator-theoretic index
$\operatorname{ind}= \dim\ker_+ - \dim\ker_-$ (number of positive minus
negative eigenvalues of $G_e(b)$), i.e. the $L^2$-index that Hodge
computes, while $(p,q)$ is the more refined *signature* that follows
from it. Manifold-theoretic "$\sigma(M)=p-q$ is the signature"
conflates the two; here $\sigma(M)=p-q$ is the index and $(p,q)$ is the
signature.

**Banned:** "the signature $p-q$" / "the index $(p,q)$" / "signature
$(p,q)$ called the index."

**Preferred:** "The form $b$ has **signature** $(p,q)$ (resp.
$(p,q,r)$) and **index** $p-q$." / "Hodge computes the index
$p-q$ and hence the signature $(p,q)$ since $p+q=n-r$."

## `TERM-15`: Module and algebra bilinear forms

A *module bilinear form* is an element of
$\operatorname{Hom}_{R\text{-}\mathbf{Mod}}(M\otimes_R M,R)$.
An *algebra bilinear form* is an element of
$\operatorname{Hom}_{R\text{-}\mathbf{Alg}}(A\otimes_R A,R)$ with the tensor
product of $R$-algebras. An associative pairing
on a unital algebra is a condition on a module bilinear form on $U(A)$,
equivalently a trace pairing $\varepsilon\circ\mu$.

## `TERM-16`: Standard terminology and notation before local language

Use the established terminology and notation of the relevant literature
first. A local synonym, decoration, or notation is justified only when
standard language genuinely does not encode the required distinction —
and then it is defined once, at its defining occurrence (DEF-26). Do not
coin a paraphrase for a notion that representation theory, lattice
theory, or another established field already names; do not introduce new
letters for objects with standard symbols.

The rule governs the name of an object that the literature has. An object
that the author defines with different defining data is not that object,
and the author's term for it is not a synonym to remove. `DEF-51` gives the
comparison that decides.

**Banned:** "a lattice with no repeated constituents" for *simple /
completely reducible*; a project coinage for what the literature calls
reducible, indecomposable, or semisimple; renaming $\widetilde\Orth(L)$
or $\Orth^+(L)$ with local symbols when the standard notation —
discriminant kernel $\widetilde\Orth(L)=\ker\rho_L$, spinor-norm kernel
$\Orth^+(L)$, and their intersection $\widetilde\Orth^+(L)$ — already
distinguishes the three groups; $n$-torsion written out per-instance
instead of the standard $L[n]$ and $L^{\mathrm{prim}}[n]$; "let
$\gamma\colon A_T\xrightarrow{\sim}A_S$ be the gluing anti-isometry" in
a document whose twist functor $(-)(-1)$ already makes the object an
isometry (`dzackgarza/research`,
`research/coble/surfaces-and-moduli/k3-automorphisms.md` at
`2b758e124b`).

**Preferred:** the standard term and symbol at the defining occurrence —
*reducible*, *completely reducible*, *simple*, *indecomposable*,
*semisimple*; $L[n]:=q^{-1}(n)$ and $L^{\mathrm{prim}}[n]$ defined once
at their natural owner (SEC-12); $\widetilde\Orth$, $\Orth^+$,
$\widetilde\Orth^+$ with their definitions as kernels; "the gluing
isometry $\gamma\colon A_{T,q}\xrightarrow{\sim}A_{S,q}(-1)$", a
morphism of the document's category of torsion quadratic modules
(`FORM-12`). A local name is recorded only as a pointer to the
standard one.

The coinages the annotation round found have standard counterparts in
the literature the documents cite: "carrier module" for the
underlying module; "adjoint cokernel" for the coradical (`DEF-39`);
"common equalizer" for the invariants $L^G=\Hom_{\bZ[G]}(\bZ,L)$;
"dual form" for the form $b_K|_{L^\vee}$ on the dual lattice
$L^\vee\subseteq L\otimes_RK$; "finite module" for a torsion module of
finite length (`TERM-17`); "$v$ with $q(v)\neq0$" for an anisotropic
vector; and a new adjective "split" for a lattice that decomposes as
$U^{\perp2}\perp M$, where the standard sentence is "$L'$ splits
$U^{\perp2}$" or "$L'\cong U^{\perp2}\perp M$" and the adjective
collides with the split forms of [@MH73] (`DEF-16`).

Observed in `dzackgarza/research`:
`research/lattice-theory/Lattices-and-Discriminant-Forms.md` (working
tree over `57c8eb1cb0`), definition "$p$-elementary lattices", and at
`57c8eb1cb0`, definition "Radical and adjoint cokernel";
`research/lattice-theory/invariant-and-coinvariant-lattices.md`
(working tree over `9be9b833a6`), definition "Invariant and
coinvariant lattices";
`research/lattice-theory/special-lattices-and-transformations.md` at
`ab530c1dcc`, proof under "The scaled hyperbolic plane $U(2)$";
`research/lattice-theory/Isometries-and-Arithmetic-Invariants.md` at
`ab530c1dcc`, definition "Reflection in a vector" and proposition
"Matrix realizations of isometry and automorphism groups";
`research/lattice-theory/embeddings-and-overlattices.md` at
`ab530c1dcc`, definition "Split maximal lattices".

**Banned:** "discriminant carrier module"; "the **adjoint cokernel**
$Q_b$"; "common equalizer"; "dual form"; "For a finite module with mixed invariant factors"; "let
$v\in L$ satisfy $q(v)\neq0$" where the sentence means an anisotropic
vector; "A maximal lattice $L'$ of signature $(2, n)$ is **split** if
it decomposes as".

**Preferred:** "$A_L$" or "the underlying module $U(A_L)$"; "the
coradical $\operatorname{corad}(b)$"; "the invariants
$L^G=\Hom_{\bZ[G]}(\bZ,L)$"; "the form $b_K|_{L^\vee}$ on $L^\vee$";
"a finite-length torsion module"; "an anisotropic vector $v$"; "a
maximal lattice $L'$ of signature $(2,n)$ with $L'\cong U^{\perp2}\perp M$".

A standard invariant stated as a congruence or a property it satisfies,
without its name, is the same defect at the level of the object: the
reader is given the behaviour of a thing the field has named and cited
(`TERM-20`).

Observed in `dzackgarza/research`,
`research/lattice-theory/discriminant-forms-and-genus.md` at
`57c8eb1cb0`, theorem "Milgram's formula".

**Banned:** "In particular $A_{L,q}$ determines $n_+-n_-$ modulo $8$."

**Preferred:** "$\sign(A_{L,q})\equiv n_+-n_-\pmod8$, where
$\sign(A_{L,q})\in\bZ/8$ is the signature of the finite quadratic
form [@Nik80]".

**In the literature.** [Gritsenko, Hulek and Sankaran, (6)](https://arxiv.org/pdf/1012.4155v2#page=11) write “The stable orthogonal group of an even lattice $L$ is defined as the kernel” and display $\widetilde O(L)=\ker(O(L)\to O(D(L)))$. They then use a superscript $+$ for the real spinor norm condition. The tilde and the plus record different tests on an isometry.

## `TERM-17`: Set-theoretic adjectives do not replace algebraic properties

"Finite", "countable", "infinite" describe the underlying set. When the
property doing mathematical work is algebraic — finitely generated,
torsion, finite length, finite presentation, finite exponent, finite
cardinality — name that property, because the proof uses it and the
reader cannot recover which one from the set adjective. "Finite
module" is usually the wrong phrase: a finitely generated torsion
$\mathbb Z$-module is finite, but finiteness as a bare adjective hides
whether the proof uses generation, torsion, or both. Name the
algebraic property actually used (`STR-3`).

**Banned:** "finite module" where the proof uses finitely generated
torsion; "finite group" where the proof uses finite exponent or finite
length; "a finite object" as the hypothesis of a theorem whose proof
invokes structure theory (classification of finite abelian groups,
Jordan–Hölder, structure of f.g. modules over a PID); "have finite free
underlying $R$-modules" and "for finite free $M,N$" where the argument
chooses a finite basis (`dzackgarza/research`,
`research/lattice-theory/Isometries-and-Arithmetic-Invariants.md`,
working tree over `2b758e124b`, proposition "The adjoint in
coordinates" and definition "Similarity morphisms").

**Preferred:** "let $M$ be a finitely generated torsion
$R$-module"; "let $M$ and $N$ be finitely generated free
$R$-modules"; "$M$ has finite length, so
$\operatorname{length}_R(M)<\infty$ and $M$ has a Jordan–Hölder
filtration"; "the discriminant group $D_L$ is finite of exponent $N$"
— each property named at the place the proof uses it, with the
set-theoretic consequence ("therefore $|M|<\infty$") as the corollary
it is.

## `TERM-18`: The parametrized notion before its special cases

A notion that exists in parametrized form is defined with its
parameter, and the special case is introduced as the parameter's
value — never the reverse. "Unimodular" is the case $I=R$ of
$I$-modularity; a signature indexed by one real place is the fiber of
the family $(p_\sigma,q_\sigma,r_\sigma)_{\sigma\text{ real}}$
(`PR-72`); an elementwise evenness condition is the value-module
formulation evaluated (`PR-45`, `DEF-39`). Defining the special case
first presents an accident as the notion and forces every later
generalization to be a rewrite (`DEF-38`). Identify the parametrized
construction first; specialize later, at the point the special case is
used.

**Banned:** defining "unimodular" ($b^{\sharp}$ an isomorphism) with no
$I$-modular notion in sight, when the theory of
$I$-modularity — $I$ an ideal or invertible module — is what the later
chapters use; a "signature" defined at a single real place when $R$
has a family of real embeddings.

**Preferred:** "for an invertible $R$-module (ideal) $I$, $b$ is
$I$-modular if $b^{\sharp}\colon M\to\operatorname{Hom}_R(M,I)$ is an
isomorphism; *unimodular* is the case $I=R$" (`DEF-38`,
`DEF-39`); "$\operatorname{sig}_\sigma(L):=\operatorname{sig}(
L\otimes_R\mathbb R\xrightarrow{\sigma}-)$ for each real place
$\sigma\colon R\to\mathbb R$, with
$\operatorname{sig}(L):=(p_\sigma,q_\sigma,r_\sigma)_{\sigma}$ the
family" (`PR-72`).

The same mechanism names the special case of a standard decomposition as
if it were the construction. The idempotents $\tfrac12(\id\pm I)$ of an
involution are the primitive central idempotents of $\bQ[G]$ for
$G=\bZ/2$; a definition that displays only the involution's pair has
stated the case and withheld the theory it belongs to (`DEF-49`).

Observed also in `dzackgarza/research`,
`research/lattice-theory/invariant-and-coinvariant-lattices.md`
(annotated review proposal over `9cfdecf73d`), the proposition on the
complementary idempotents.

**Banned:** "$e_+\definedas\tfrac12(\id_V+I),\qquad
e_-\definedas\tfrac12(\id_V-I)$ on $V=L_\bQ$, and" as the only
decomposition named.

**Preferred:** "the primitive central idempotents $e_\chi$ of the group
algebra $\bQ[G]$ [@Ser77, §2.6]; for $G=\generators{g}\cong\bZ/2$ they
are $e_\pm=\tfrac12(1\pm g)$".

## `TERM-19`: Standard locutions for standard statements

`TERM-16` governs terms and symbols; this rule governs the sentence.
For a statement that every text in the field makes — a lattice is a
finitely generated projective module with a form; the nondegenerate
objects form a full subcategory; a universal property holds; an
invariant is additive over a sum; a form has a signature; a group acts
through an injective homomorphism — the field has a sentence, and the
document uses it. A paraphrase that keeps the content and changes the
locution signals prose written from outside the field and often
changes the content: a nominalized adjective ("the hyperbolic
signature") turns a property of forms into an object with no referent;
a counting phrase ("exactly one") where the standard word is "unique";
a property attached to a derived noun ("whose underlying module is
finitely generated projective") where the standard sentence attaches
it to the object; a coined verb ("cut out by") for the standard "the
full subcategory on"; "the $P$-morphisms form a subcategory of
$\mathcal C$ with the same objects", where "wide subcategory" is the
term and "form a subcategory" is read as a statement about objects
(`PR-15`); "a faithful action" for an injective homomorphism
$G\injects\Orth(L)$, when the action is the homomorphism. The test:
find the sentence a standard reference uses for the statement, and
compare it clause by clause (`PR-50`, `PR-76`).

Observed in `dzackgarza/research` (working tree over `57c8eb1cb0`):
`research/lattice-theory/Lattices-and-Discriminant-Forms.md`,
definition "Lattices";
`research/category-theory/framework/Bilinear-and-Quadratic-Forms.md`,
definitions "Tensor product of forms" and "The determinant", and the
convention under "Signatures at real places";
`research/lattice-theory/Isometries-and-Arithmetic-Invariants.md`,
definition "Primitive embeddings";
`research/lattice-theory/invariant-and-coinvariant-lattices.md`
(working tree over `9be9b833a6`), definition "Invariant and
coinvariant lattices".

**Banned:** "whose underlying $R$-module is finitely generated
projective"; "cut out by nondegeneracy"; "There is exactly one
bilinear map"; "the rank adds and the determinant multiplies" (also
`PR-74`); "and the hyperbolic signature"; "Hence the primitive
embeddings form a subcategory of $\mathbf{Lat}_R$ with the same
objects."; "a faithful action".

**Preferred:** "where $L$ is a finitely generated projective
$R$-module"; "the full subcategory on the nondegenerate lattices";
"There is a unique bilinear map … such that …"; "The rank is additive
and the determinant multiplicative over orthogonal sums:
$\operatorname{rk}(M\perp N)=\operatorname{rk}M+\operatorname{rk}N$,
$\det(M\perp N)=\det M\cdot\det N$"; "A hyperbolic form of rank $2n$
has signature $(n,n)$"; "the wide subcategory of $\mathbf{Lat}_R$
whose morphisms are the primitive embeddings"; "an injective
homomorphism $\rho\colon G\injects\Orth(L)$".

The same test applies to a construction the field writes as a symbol
and to notation the document has established. A construction is written
as its symbol, never narrated as the process that produces it, and
established notation is used without a sentence announcing that it is
being used.

Observed in `dzackgarza/research`,
`research/category-theory/framework/Bilinear-and-Quadratic-Forms.md`
(working tree over `57c8eb1cb0`), definitions "Symmetry, alternation,
and evenness" and "Nondegenerate reduction".

**Banned:** "Let multiplication by $2$ have image factorization
$$W\xrightarrow{2}W=W\twoheadrightarrow2W\injects W.$$"; "then in
lattice-theoretic notation".

**Preferred:** "the submodule $2W\injects W$"; the established
notation used, with no announcement.

**In the literature.** [Stacks, Tag 001M](https://stacks.math.columbia.edu/tag/001M) — “the same objects as $\mathcal{C}$ but all morphisms reversed” isolates the change in passing to the opposite category. Keep the word ‘opposite’ when using the construction again (MA-4).

## `TERM-20`: A standard name with its citation is a handle into the literature

The reader is an expert who shares the literature. A standard term used
with its citation is decoded by recall, in one step, and gives the
reader who does not know it a pointer to the theory, its theorems, and
its examples. A from-first-principles definition of the same object, a
coinage, a nickname, or a prose description is decoded by a full parse;
the reader who knows the theory must also verify that the local version
agrees with the standard one, and the reader who does not is given
nothing to look up. These two costs are the one mechanism behind
`NOT-4`, `TERM-16`, `SEC-19`, `DEF-45`, `XREF-7`, and `DEF-46`: a
coinage severs the handle; a re-derivation duplicates it; a nickname for
an internal result replaces the one-step label with a search; a family
of components written out in place of the compact object the field
built from them replaces the standard notation with its expansion. The
test for any noun, symbol, or sentence is whether the literature already
has one and whether the reader can follow a citation from it into that
literature. When it does, the standard form is used with its citation at
first occurrence and the document's own definition is written as an
instance of it. When it does not, the coinage is defined once
(`DEF-26`) and the definition says that the term is the document's own.

"The literature already has one" is a statement about the object, not
about the word. A definition of the author whose defining data differ
from the standard definition is not a re-derivation of the standard
object, even when it reuses the standard word. The standard notion is
then cited as the case that the author's definition recovers, and the
author's definition stays (`DEF-51`).

Observed in `dzackgarza/research` (working tree over `57c8eb1cb0`):
`research/lattice-theory/discriminant-forms-and-genus.md`, the
definition of the mass of a genus;
`research/lattice-theory/lattice-theory.md`, convention "Integral
lattice specialization";
`research/category-theory/framework/Bilinear-and-Quadratic-Forms.md`,
definition "Form categories". The discriminant length defined beside
its own gloss is the same defect (`DEF-45`).

**Banned:** "For a finite groupoid $\mathcal G$ whose automorphism
groups are finite, define" followed by the weighted sum over
isomorphism classes; "Thus an unqualified lattice is an object of
$$\mathbf{Lat}_{\bZ},$$"; "Define the variable-value category
$\mathbf{BilMod}_R$ to have triples $(M,W,b)$".

**Preferred:** "the groupoid cardinality
$\cardinality{\mathcal G}=\sum_{[x]\in\pi_0\mathcal G}1/\cardinality{\Aut(x)}$
[Baez–Dolan, *From Finite Sets to Feynman Diagrams*, 2001]" and the
mass as its instance; "Throughout, *lattice* means an object of
$\mathbf{Lat}_{\bZ}$"; "the category $\mathbf{BilMod}_R$ of bilinear
modules over $R$, fibered over $R\text{-}\mathbf{Mod}$ by the value
module" (`DEF-42`).

The same mechanism produces a bold label for a condition that is a
displayed inequality, a bold name for a subgroup that is a pullback, and
an adjective for a matrix that has a standard name. Each has an
established local form: the condition is the displayed condition, the
subgroup is its formula, and the matrix is the diagonal matrix $D$ of
the symmetrization. A name is given only when the document owns the
object and later blocks cite it by that name (`DEF-26`).

Observed also in `dzackgarza/research` at `9cfdecf73d`:
`research/lattice-theory/Coxeter-Systems-and-Lattices.md`, definition
"Hyperbolic Coxeter systems" and proposition "The canonical form and the
Cartan matrix";
`research/lattice-theory/automorphism-lifting-through-a-gluing.md`,
corollary "The liftable subgroup".

**Banned:** "**The signature condition.** The form $b$ is hyperbolic,
equivalently of Lorentzian signature, when its signature is
$(1,n-1,0)$"; "Define the **liftable subgroup** $\Gamma_h$ by the
pullback"; "the diagonal symmetrizer has unequal entries".

**Preferred:** "$b$ has signature $(1,n-1,0)$";
"$\Gamma_h\definedas(\rho_M|_\Gamma)^{-1}\qty{\operatorname{Stab}_{\Orth(A_M)}(h)}$"
unnamed, or named with the name marked as the document's own (`DEF-26`);
"$D=\operatorname{diag}(d_j)$ has unequal entries".
