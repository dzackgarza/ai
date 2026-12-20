# Diagrams (`DIA-*`)

When writing figures for the shared Pandoc toolchain, follow [Standalone TikZ figures](https://github.com/dzackgarza/pandoc-config/blob/main/AUTHORING_STYLE.md#standalone-tikz-figures).


## `DIA-1`: Draw the square

Draw a universal construction as its square. Label every morphism. Mark it
cartesian or cocartesian. Name the resulting object and structure morphism in
the diagram. The prose may state the universal property after the diagram; it
never replaces the diagram.

**In the literature.** [Stacks, Tag 001U](https://stacks.math.columbia.edu/tag/001U) draws the projection square and then enlarges it by a test object $w$. The words “with $f\circ\alpha=g\circ\beta$ there is a unique $\gamma\in\operatorname{Mor}_{\mathcal C}(w,x\times_y z)$” explain the dashed arrow. The first diagram states $f\circ p=g\circ q$. The second shows exactly which arrow is forced by that compatibility.

## `DIA-2`: Every arrow is typed

Every arrow in an authored diagram is labeled with the functor, natural
transformation, or map it denotes, and its source and target are the
displayed objects. A construction defined only on cores is drawn
from the cores. An invariant on isomorphism classes is drawn as a map from
$\pi_0$. Membership of an object in a category is not drawn as a functor
between categories.

## `DIA-3`: A classifying object with its universal property

A classifying object, classifying category, or universal family is named only
together with the represented functor or its explicit universal property.

## `DIA-4`: Display an adjunction

An adjunction $F\dashv G$ is displayed with its source and target categories
and both functors, drawn with the document's one shared adjunction diagram.

## `DIA-5`: A comparison of functors is a 2-cell

A comparison between functors is a natural transformation or another
specified 2-cell. A morphism between objects is a morphism in the stated
category.

**In the literature.** [Stacks, Tag 001I](https://stacks.math.columbia.edu/tag/001I) — “for every morphism $\phi : x \to y$ of $\mathcal{A}$ the following diagram is commutative” follows the type of each component. The two paths give $G(\phi)t_x=t_yF(\phi)$. The quantifier makes one square express naturality for all arrows (DIA-2).

## `DIA-6`: Landing in a subcategory is a factorization

A theorem that a functor lands in a replete full subcategory is a proved
factorization through its inclusion. Any other landing statement names the
actual codomain.

## `DIA-7`: A diagram whenever the relation is diagrammatic

### Yes/no example: scalar extension of an exact sequence

**No:** "Since $\mathbb R$ is flat over $\mathbb Z$, extension of
scalars gives the monomorphism $\mathbb Rv\hookrightarrow
L\otimes_{\mathbb Z}\mathbb R$" as the whole base-change argument.

**Yes:** For $L=\langle e,f\rangle_{\mathbb Z}$ and $v=2e$, tensor
the top row with $\mathbb R$ to obtain the bottom row:

```latex
\begin{tikzcd}
0 \arrow[r] & \langle2e\rangle_{\mathbb Z}
  \arrow[r,hook,"i"] \arrow[d,"\eta"]
& L \arrow[r,"\pi"] \arrow[d,"\eta_L"]
& \operatorname{coker}(i) \arrow[r] \arrow[d,"\eta_{\operatorname{coker}(i)}"] & 0 \\
0 \arrow[r] & \langle2e\rangle_{\mathbb Z}\otimes_{\mathbb Z}\mathbb R
  \arrow[r,hook,"i\otimes1"]
& L\otimes_{\mathbb Z}\mathbb R \arrow[r,"\pi\otimes1"]
& \operatorname{coker}(i)\otimes_{\mathbb Z}\mathbb R \arrow[r] & 0.
\end{tikzcd}
```

Here $i$ is inclusion, $\pi$ is its cokernel morphism, and each
$\eta_M$ sends $m$ to $m\otimes1$. The rows are exact in
$\mathbb Z\text{-}\mathbf{Mod}$ and $\mathbb R\text{-}\mathbf{Mod}$,
respectively. Explicitly,
$\operatorname{coker}(i)\cong\mathbb Z/2\mathbb Z\oplus\mathbb Z$
and $\operatorname{coker}(i)\otimes_{\mathbb Z}\mathbb R\cong\mathbb R$.
The top inclusion is nonprimitive; its real extension has a complement.

**Test:** the diagram retains the cokernel and shows what tensoring
does to its torsion. Source: live Zettlr annotation
`3ea2f6b0-b5ba-4b66-9ffa-82f39b4d88ac`, quoted manuscript passage;
exactness uses [Stacks, Definition 10.39.1](https://stacks.math.columbia.edu/tag/00H9).

### Yes/no example: compatibility of gluing automorphisms

**No:** "Then $H$ is the graph of an isometry $\gamma\colon
A_M\isoto A_N(-1)$ … and $\varphi_M\perp\varphi_N$ extends to $L$
if and only if" followed only by an equation between composites.

**Yes:** With the graph gluing $H=\Gamma_\gamma$ already defined,
the induced automorphisms preserve $H$ precisely when this square commutes:

```latex
\begin{tikzcd}
A_M \arrow[r,"\gamma","\sim"'] \arrow[d,"\bar\varphi_M"']
& A_N(-1) \arrow[d,"\bar\varphi_N(-1)"] \\
A_M \arrow[r,"\gamma","\sim"'] & A_N(-1).
\end{tikzcd}
```

For $M=\langle2\rangle$ and $N=\langle-2\rangle$, send
$[e/2]$ to $[f/2]$ under $\gamma$. Both generators have quadratic
value $1/2+2\mathbb Z$ after the twist. Adjoining $(e+f)/2$ to
$M\perp N$ gives an even unimodular overlattice: in the basis
$e,(e+f)/2$ its Gram matrix is
$\begin{pmatrix}2&1\\1&0\end{pmatrix}$.

**Test:** all four corners have the same form conventions and each
vertical map acts on the displayed object. Source: live Zettlr annotation
`5d7f3751-2408-4e96-a582-44c1115b203a`, quoted manuscript passage.

When the mathematical content is a commutativity, compatibility,
factorization, comparison of embeddings, or a universal construction,
represent it by a labeled commuting diagram, not by prose and not by an
isolated equation between composites. An equation $\varphi\circ\iota_1
=\iota_2$ states that two elements of a hom-set agree; the triangle with
vertices $S$, $M_1$, $M_2$ and arrows $\iota_1$, $\iota_2$, $\varphi$
exhibits the objects and the maps, which is the mathematical type of the
relation (DIA-2). If a diagram expresses the type more faithfully than an
equation, the diagram is owed. The converse concerns a newly authored bare
declaration: write $f\colon M\to N$ inline when the sentence only introduces
that map (`PR-75`, `PR-77`). A family arrow inside a comprehension, a span,
a section, or a vertical comparison is part of a construction, even when
one component has only one arrow.

In a source transfer, retain the diagram at its defining occurrence, with
its orientation, vertices, arrow directions and types, labels, and annotations
attached to their objects or arrows. Preserve the assembled comparison as
well as its component maps. Lists of ingredients, separate diagrams elsewhere,
and pictures of related objects do not retain it. For geometric sketches,
preserve the named regions, boundaries, incidences and marked points. Compare
the rendered diagram with the source image (`SOURCE011`).

**Banned:** "An equivalence of embeddings is an isometry $\varphi\colon
M_1\isoto M_2$ with $\varphi\circ\iota_1=\iota_2$" standing alone; "the
construction is compatible with base change" with no square; a
newly authored `tikzcd` environment containing only a bare declaration
$L\to M$ where "let $f\colon L\to M$ be a morphism" says the same.

**Preferred:** the triangle or square, drawn once, referenced thereafter:

```latex
\begin{tikzcd}
& S \arrow[dl,"\iota_1"'] \arrow[dr,"\iota_2"] & \\
M_1 \arrow[rr,"\varphi"'] && M_2
\end{tikzcd}
```

The same mechanism writes a factorization in prose, writes a commuting
square as an equation, and draws a square with an unlabelled arrow. The
factorization is its triangle; the equation is its square; and every
arrow of a drawn diagram carries the name of its map.

Observed also in `dzackgarza/research` at `9cfdecf73d`:
`research/lattice-theory/basic-invariants.md`, the definition of the
divisibility;
`research/lattice-theory/automorphism-lifting-through-a-gluing.md`,
corollary "Lifting across a unimodular overlattice" and definition "The
gluing datum of a pair of primitive inclusions".

**Banned:** "Define the **divisibility** $\divisibility_L(v)\geq0$ by the image
factorization" with no triangle;
"$\bar{\varphi}_N\circ\gamma=\gamma\circ\bar{\varphi}_M$" as the whole
statement of a commuting square; the top arrow of the square
characterizing $h$ drawn as `L \arrow[r]` with no label.

**Preferred:** the triangle $L\twoheadrightarrow\divisibility_L(v)\bZ\injects\bZ$
whose composite is $b_L(v,-)$; the square with $\gamma$ horizontal and
$\bar\varphi_M$, $\bar\varphi_N$ vertical; the top arrow labelled
$j^\#$.

**In the literature.** [Stacks, Tag 0026](https://stacks.math.columbia.edu/tag/0026) — “with $\alpha \circ f = \beta \circ g$ there is a unique $\gamma \in \mathop{\mathrm{Mor}}\nolimits _{\mathcal C}(x\amalg _ y z, w)$” gives the map out of the pushout. The first square gives the cocone. The second diagram shows which triangles determine $\gamma$.

## `DIA-8`: A diagram is authored in the accepted source form, with its metadata where the renderer reads it

A diagram compiles through the figure template of pandoc-config:
`~/.pandoc/filters/tikzcd.lua` puts it into
`~/.pandoc/templates/standalone-tikz.tex`, which loads `dzg-tikz.sty`
with the TikZ libraries, the styles, and the same macro tiers that
MathJax reads. The accepted source forms are the forms that filter
reads: a raw block that starts with `\begin{tikzcd}` or
`\begin{tikzpicture}` at column 0, with a blank line before and after
it, or an `\input{...}` of a `.tikz` or `.tikzcd` file. The figure
holds only the diagram. It never loads a package, a TikZ library or a
style, and never defines a macro; a missing one goes into
pandoc-config, where every document gets it.

Every other form breaks without an error. A ```` ```tikzcd ```` fence,
with or without attributes, is an ordinary code block: the filter
compiles no fence of class `tikzcd`, so the page shows the TikZ source.
A ```` ```{.tikz} ```` fence with `%%|` options goes to the separate
Quarto `tikz` extension, which compiles it with its own preamble, so the
figure needs bespoke packages and its macros can differ from the
prose. `$$\begin{tikzcd} … \end{tikzcd}$$` parses as display *math*,
so the diagram source reaches the math renderer instead of the diagram
compiler. A figure that needs an ID, title, or cross-reference carries
them in a fenced figure div around the raw block, per the house's
syntax.

Observed in `dzackgarza/research` before `f5ce30a98f`: 24
```` ```tikzcd ```` fences that the book showed as source, and 16
```` ```{.tikz} ```` figures that each loaded packages through
`additionalPackages`.

**Banned:** ```` ```tikzcd ```` with any info string;
```` ```{.tikz} ```` with `%%| additionalPackages`; `\usepackage`,
`\usetikzlibrary`, `\tikzset` or `\newcommand` inside a figure;
`$$\begin{tikzcd} ... \end{tikzcd}$$`.

**Preferred:** the raw environment, or
`\input{diagrams/example.tikzcd}`; metadata in the house's accepted
form — `::: {#fig-square caption="…"}` around the diagram — where the
cross-reference resolver finds it (`XREF-1`).

## DIA-9: Compose the relation before annotating it

Choose the form that exposes the operation the reader wants to perform.
To take homology at a term, the reader needs to see two composable maps.
Separate entries for the incoming and outgoing maps force the reader to
match their copies of the middle term. Typesetting each entry still leaves
that work to the reader. Write the fragment once. For a cohomological
spectral sequence on page two, the fragment at bidegree $(p,q)$ is

$$
E_2^{p-2,q+1} \xrightarrow{d_2} E_2^{p,q}
              \xrightarrow{d_2} E_2^{p+2,q-1}.
$$

Keep the information. Put the bidegree on its term and a known map on
its arrow. If the middle group vanishes, write $E_2^{p,q}=0$; if the
outgoing map vanishes, label its arrow $0$. These assertions differ even
when both appear as “zero” in the data. Give a value on a generator as
an equation, for example $d_2(x)=y$. In a cropped diagram, attach the
offscreen indication to the affected endpoint. Its position in the
viewport says nothing about whether the group vanishes.

The reader’s question also determines the order of attention. If the
question is which maps meet a selected term, give the chain the main
line, place the value on a generator beside its arrow, and mark a clipped
endpoint locally. If the question is why a factor of two occurs, give
the product-rule calculation its own display and use the diagram to
locate its source and target. Both readings preserve the terms, maps,
formulas, and viewport information. Equal headings for these facts
would make the reader decide which one answers the question.

Apply the same judgment beyond diagrams. To compare ranks and determinants
across a family of lattices, align each invariant in its own column.
To explain why one determinant is a square multiple of another, put the
index formula at the point of inference and state the finite-index
hypothesis there. Read the result twice: can the reader make the intended
inference directly, and can they still recover every qualification on
which it depends? On screen, render the mathematical expressions with MathJax.
