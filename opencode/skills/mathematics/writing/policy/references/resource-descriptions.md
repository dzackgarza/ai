# Resource descriptions (`RESOURCE-*`, `PROVENANCE-*`)

These rules apply the `STANCE-*` policies to resource pages, bibliographies, and source annotations.

## `PROVENANCE-01`: Do not claim a unique source without document evidence

**Banned:** “The one book the exam is drawn from.”

**Preferred:** “Books cited in this section” for bibliographic relations, or “Source documents” for documents verified against the collection.

A singular source claim says that one book explains the exam's questions.
That claim requires evidence for every question and excludes other books, notes, problem sheets, and examiner choices.
A prominent heading gives the claim more authority than an ordinary sentence, so an unsupported heading can misstate provenance before the reader examines any source.
Keep study recommendations, exam provenance, and authored synthesis under separate headings, and name the documents that support each claim.
A recommendation belongs only in an explicitly authored study guide with stated selection criteria.

## `RESOURCE-41` Write a mathematical research annotation

Make the short annotation intelligible on its own. Start with the objects, hypotheses and result. Cite the theorem, section or example in the version used. For a construction give its input and output. For an algorithm say what it computes or certifies. For a survey or book identify a specific construction or comparison and its chapter.

Define symbols locally. Give a map’s domain and codomain, the group and space of an action, or the range of a bound. Typeset each complete expression as a unit in MathJax. See [symbols and binding](symbols-and-binding.md) and [citations](citations.md).

Explain how the result bears on the research problem. Preserve the full assertion when adding a consequence, analogy or question. Name any extra hypotheses and give the argument for a deduction, in the accompanying notes if necessary. A method may remain useful after the question it answered has been settled. Attribute published conjectures and check their current status. See [STANCE-22](authorial-stance.md#stance-22-follow-a-result-with-a-mathematical-question) for the distinction between a question suggested by the result and one posed by the authors.

**Example.** The [Coble surface annotation and derivation](https://github.com/dzackgarza/reading-list/blob/63a7007/src/content/reading/allcock-dolgachev-tetrahedron-coble-enriques.md) use both parts of [Allcock and Dolgachev, Theorem 5.7(2)](https://arxiv.org/pdf/1809.07819v1#page=21). Injectivity determines the kernel of the action on the curve. The image then gives an explicit ambient group for the quotient $H/(H\cap\langle\iota\rangle)$. The two lifts agree on the curve because they descend to the same automorphism. Their opposite signs on the anti-invariant lattice suggest asking which involutions admit a lift acting trivially there.

## `RESOURCE-03`: Replace blustering resource notes with dense factual annotation

**Banned:** “This volume finally makes the subject clear and saves the reader from tedious checking.”

**Preferred:** “`[Vaki25]` treats sheaf axioms, graded rings, and affine-cover arguments in more detail than `[Hart10]`.”

A resource note should identify the work, its subject, and its relation to other sources.
Narrative about confusion, praise, reader effort, book length, or how to use the book adds opinion and instructions while omitting bibliographic information.
Vague praise and claims that one text is better, clearer, or more rigorous are not evidence.
Replace each evaluative claim with a comparison that names a checkable difference, or delete it.

## `RESOURCE-05`: Replace quality judgements with evidence

**Banned:** “The clearest and most rigorous introduction to the subject.”

**Preferred:** “The text defines [term], proves [theorem], and treats [topic] in §§[locations].”

Words such as “clear”, “rigorous”, “complete”, “systematic”, and “accessible” assert a quality without stating its measure.
They make a resource annotation sound authoritative while giving the reader no fact to check.
Record contents, theorems, sections, prerequisites, or a documented source relation instead.

## `RESOURCE-07`: Keep comparisons professional and checkable

**Banned:** “This is the serious book; the other text leaves the real theory out.”

**Preferred:** “`[Shaf13]` treats [topic] in §§[locations]; `[Hart10]` treats [different topic or section] in §§[locations].”

A comparison that ranks texts or assigns motives to their authors is opinion, not bibliography.
It can denigrate a source without identifying a difference in mathematical coverage.
Compare named topics, results, notation, sections, or prerequisites, and omit status claims about books or readers.

**Banned:** “Remains the quickest reference for computations.”

**Preferred:** “Contains computations of [named invariant] in §[location].”

Superlatives require a comparison class and evidence.
Claims about speed also depend on the reader and the particular task.
Words such as “still” and “remains” can imply that a ranking has an established history without supplying one.
A resource inventory gains no mathematical information from this contest.
Describe the operation and its location; retain comparisons only when they identify a verified difference relevant to the reader's question.

## `RESOURCE-09`: Replace vague explanatory promises with named content

**Banned:** “Explains what the theory is really about.”

**Preferred:** “Discusses generic points and nonreduced schemes.”

An explanatory promise with no named object, question, or result gives the reader no way to identify the resource's scope.
If a topic list follows, the promise merely delays that information.
State the topics directly.
When the annotation describes motivation, name the mathematical question or construction being motivated.
Use the example above only when the source covers those topics.

**Banned:** “Turns combinatorial data into solutions.”

**Preferred:** “Constructs a toric variety from a fan.”

Words such as “answer”, “solution”, and “result” require an identified question or operation.
Without one, they conceal the resource's scope behind a promise of usefulness.
Name what is constructed, computed, proved, or classified, with the relevant input and hypotheses.
Use the replacement above only for a source that covers that construction.

**In the literature.** [Gritsenko, Hulek and Sankaran, abstract](https://arxiv.org/pdf/1012.4155v2#page=1) write “We also give a detailed description of quasi pull-back of automorphic Borcherds products.” An annotation can go one step further. When a mirror contains the smaller domain, the product restricts to zero. The quasi-pullback divides out the corresponding factors before restriction. That identifies when the construction is needed.

## `RESOURCE-11`: Remove implied benchmarks for comprehension

**Banned:** “A prepared student can master this section in an afternoon.”

**Preferred:** Omit the performance claim.
If prerequisites matter, name them: “The section assumes familiarity with tensor products.”

A predicted completion time becomes an implicit standard of ability.
Readers who take longer can reasonably hear it as a judgement that they are slow or inadequately prepared.
It can also dismiss sustained study of the same material in a course.
Reading pace varies with purpose, depth, exercises, and prior knowledge; elapsed time does not measure mathematical understanding.
Remove both numerical targets and substitutes such as “quickly”, “effortlessly”, or “in one sitting” when they prescribe expected performance.
Naming prerequisites communicates mathematical dependencies without ranking readers.
Verify those prerequisites against the source.

**Banned:** “Set aside a weekend for this chapter.”

**Preferred:** “The chapter covers [named topics].”

A resources page cannot assign a reader's schedule or decide how much attention a text deserves.
Such advice assumes priorities, background, and a purpose for reading that the page does not know.
State the scope and relevant locations so readers can decide how the material fits their work.
A verified page range describes the document; it does not establish a reading duration.

## `RESOURCE-15`: Describe distinctions without adversarial exam framing

**Banned:** “Explains the distinctions well enough to withstand an examiner's challenge.”

**Preferred:** “Gives the implications among [named properties] and counterexamples to their converses.”

Exam preparation does not make every mathematical description a claim about performance under interrogation.
Survival language makes the examiner an adversary and replaces the actual distinction with an imagined test of the reader.
Qualifiers such as “well enough” also imply a threshold of adequacy without stating it, and can disparage other treatments.
Name the definitions, implications, hypotheses, or counterexamples themselves.

## `RESOURCE-16`: Use direct bibliographic descriptions

**Banned:** “This volume is the home of the examples that settle the issue.”

**Preferred:** “Section [location] gives a [property A] example that is not [property B].”

Conversational location metaphors make a book the supposed home of a subject without identifying the relevant passage.
Phrases such as “is where” and “examples live” can also suggest exclusive ownership of material treated in many sources.
Use direct verbs such as “defines”, “treats”, or “contains”, and name the content.
Add a verified section reference when it helps locate the material.
Describe the example's mathematical role instead of promising that it settles an unnamed issue.

**In the literature.** [arXiv:1711.02415, PDF p. 15](https://arxiv.org/pdf/1711.02415#page=15) — “We will use the global Torelli theorem for K3 surfaces.” The next sentence gives references and Theorem 7.1 supplies the version used. In an annotation, the theorem number directs the reader to the precise statement. Establish historical priority separately (RESOURCE-40, PROVENANCE-01).

## `RESOURCE-18`: Keep literature claims within the evidence

**Banned:** “No other source supplies these intermediate steps.”

**Preferred:** “Section [location] works through [named computation], including [specific intermediate step].”

Knowing what one source contains does not establish what every other source lacks.
An unsuccessful search is evidence about that search, not proof of absence from the literature.
Describe the source's observable contents.
Claims of uniqueness or completeness require an explicitly bounded comparison and evidence covering it.
For a solution set, “complete” requires checking its coverage against an identified course assignment or problem list.

## `RESOURCE-19`: Keep reputational judgements out of resource descriptions

**Banned:** “Student-authored notes in this area are generally unreliable.”

**Preferred:** “[Author], [title]: solutions to [identified exercises], [link].”

A resource directory identifies materials and supports navigation.
Passing judgement on authors or casting doubt on their work is outside that editorial role.
Supplying evidence does not make disparaging framing appropriate for a study guide.
Such framing can damage reputations, including those of graduate students, while borrowing authority from the site's academic setting.
Describe contents and locations.
A necessary mathematical correction belongs in a precise erratum identifying the statement, version, and correction; do not turn it into a verdict on a source or its author.

**Banned:** A paragraph dismisses a class of notes as poor scholarship, followed elsewhere on the page by a list of authors of those notes.

**Preferred:** Introduce the list with its subject and scope, then give each work's author, title, coverage, and link.

A collective judgement acquires identifiable targets through the surrounding document.
Separating the judgement from the names does not remove its reputational effect.
Readers can apply it to every listed author, even when the writer never connects a particular name to the claim.
Read introductions, headings, annotations, and lists together.
Remove the disparaging framing; anonymizing the list or adding evidence does not repair its editorial purpose.

## `RESOURCE-20`: Distinguish access failures from properties of the work

**Banned:** “The abandoned notes have disappeared from the web.”

**Preferred:** Link an available copy under its author and title.
Record a failed address in an internal maintenance task when recovery work is needed.

A failed request establishes an access failure at a particular address and time.
It does not establish that the work is unavailable everywhere, abandoned, or mathematically defective.
Do not couple an access problem with a quality judgement.
Find a working source or archive location.
An unnamed report of unavailable materials gives the reader neither a resource nor a route to one.
Retain bibliographic information without a web link when it identifies a work that readers can locate through a library or another concrete access route.

## `RESOURCE-23`: Do not prescribe permitted uses of worked solutions

**Banned:** “Read these worked examples only after solving the problems yourself.”

**Preferred:** “Worked solutions to [identified problems], with [documented topic] computations in §[location].”

A resources page does not know whether the reader is checking a calculation, studying a proof, comparing methods, or reviewing a topic.
Restricting solutions to answer checking assumes a single legitimate learning method and overrides the reader's judgement.
Describe what the solutions contain and which problems they address.
Leave the choice of use to the reader.

**Banned:** “Studying finished arguments undermines independent mathematical thinking.”

**Preferred:** Omit the claim.
Annotate the resource with its mathematical contents and links to the corresponding problems.

This rhetoric invents a conflict between studying arguments and learning to construct them.
It dismisses a use of mathematical literature and presents an unsupported theory of learning as an instruction.
Invoking an oral exam does not establish that causal claim or authorize judging the reader's preparation.
Keep source descriptions about the material.
An exam's documented format can be stated on its exam information page without using it to disparage resources or police study methods.

## `RESOURCE-28`: Name applications without dismissing earlier material

**Banned:** “Only in the last part does the theory earn its keep.”

**Preferred:** “Chapter [location] applies [named theorem] to [named problem].”

A story in which earlier chapters merely accumulate machinery and later ones justify it makes a sweeping value judgement about the subject.
It supplies no specific application and can dismiss independent reasons to study the earlier material.
Name the theorem, application, and location when that relation helps the reader; omit the verdict on where the mathematics becomes worthwhile.

## `RESOURCE-30`: Replace animated metaphors with the actual relation

**Banned:** “The definitions march into the chapter with examples at their side.”

**Preferred:** “The chapter introduces the definitions through examples.”

Giving mathematical objects entrances, companions, homes, or ambitions adds a literary scene without specifying their mathematical or expository relation.
The resulting tone can resemble promotional copy rather than a reference work.
Use the verb that names the relation: a section contains examples, an author introduces a construction, a proof uses a lemma, and a theorem implies a conclusion.
Grammatical agency alone is not a defect.
These conventional verbs are precise; replacing them with passive constructions is not required.
Established mathematical terminology and a metaphor that explains an actual mathematical relation require separate judgement, not a blanket word ban.

## `RESOURCE-31`: Distinguish expository examples from historical motivation

**Banned:** “Each definition comes paired with the problem that originally inspired it.”

**Preferred:** “The text introduces [named definition] through [named example].”

A source's choice of example does not establish the historical origin of a definition.
A definite phrase such as “the original problem” also presumes a unique, identifiable origin.
Describe how the text presents the material.
Attribute a historical motivation only when a source establishes that history.
Claims about every definition or construction require coverage of that whole class; use a specific example when that is the evidence available.
Do not inflate an observed expository feature into a universal promise about the book.

## `RESOURCE-35`: Use expository modifiers with professional restraint

**Banned:** “The only satisfactory account of the argument.”

**Preferred:** “The text gives a detailed calculation of [quantity].”

Modifiers such as “short”, “long”, “detailed”, and “terse” can describe the presentation without passing judgement on an author's mathematical competence.
This vocabulary permits useful distinctions while maintaining professional respect.
Choose the modifier for a specific, observed feature; it is not a stock compliment or a ranking.
A terse proof can establish its conclusion, and additional detail does not by itself establish correctness.
Do not replace a description of exposition with a verdict on adequacy, honesty, or scholarly standing.
Omit the modifier when the named content already supplies the useful information.

## `RESOURCE-37`: Bound exam-frequency statements to recorded observations

**Banned:** “Examiners generally start with the classical material.”

**Preferred:** Report a table of observed opening-question topics, counts, and the identified exam records, institutions, and dates from which they were obtained.

A claim about exam frequency can be useful when the repository's records support it.
It cannot come from the annotator's assumed knowledge of faculty practice.
Identify the observed population, denominator, counting unit, and source records.
Distinguish recorded opening questions from questions appearing elsewhere in an exam; total topic counts cannot establish how exams begin.
Disclose incomplete records and avoid extrapolating a local sample to other examiners or institutions.
Classify questions by reading their mathematics.
Evidence about frequency does not by itself prescribe a student's priorities.

**Banned:** “Most oral questions use this topic.”

**Preferred:** “The oral-exam problems in this collection ask for the genus formula and applications of Riemann--Roch.”

Claims about what examiners usually ask are empirical claims.
An unsupported frequency claim rates one part of the guide and pressures the reader to accept the author’s priorities.
Name the collection and its observed questions, or omit the ranking.

## `RESOURCE-38`: Prefer ordinary descriptions to editorial labels

**Banned:** “An illustration-driven presentation with the ideal pedagogical mix.”

**Preferred:** “Has many examples.”

An ordinary feature rarely needs a coined label, a verdict on its instructional balance, or an imagined exam scenario.
Those additions increase the reading cost without identifying more content.
Use familiar words for the observed feature.
If a specific example matters, name it and its location instead of adding praise.
Do not replace bloated prose with a compressed label that still sounds promotional or requires interpretation.

## `RESOURCE-39`: Organize topic lists around a useful relation

**Banned:** “Geometry, a worked intersection, derived functors, and an illuminating picture.”

**Preferred:** Group source links under a named topic, with section locations and a brief description of each section's contribution.

A list of mathematical terms is not a synthesis merely because the terms are technical.
Mixing whole subjects, individual constructions, examples, and vague visual descriptions leaves the reader to reconstruct their relation.
Choose the scope and grouping for a navigational purpose.
Use a broad subject label for broad coverage, or identify precise sections for particular topics.
A list earns its length through useful selection, organization, and locations, not through the appearance of mathematical density.

## `RESOURCE-40`: Supply resource navigation as the substantive deliverable

**Banned:** An essay ranks books and sketches their personalities while leaving readers to find their contents and relevant sections.

**Preferred:** A topic index connects identified exam topics to sources, chapters, sections, exercises, and recorded questions, with working links.

The resource section should reduce bibliographic work that students would otherwise repeat.
Collect and organize available tables of contents, locate specific topics, and connect relevant source passages and problems.
Preserve source identities and locators so readers can inspect the relations.
Build a navigable hierarchy where it helps retrieval.
Make each mapping through reading the source material; a plausible topic list is not a substitute for curation.
The result should let readers spend their attention on mathematics rather than reconstructing the bibliography.

**Banned:** “There are many competing treatments, but few merit serious attention.”

**Preferred:** List identified works with author, title, citation, and access link; group them under useful subject headings and annotate their documented scope.

A resource section serves retrieval and navigation.
Readers need materials they can identify, reach, and distinguish by content.
General commentary about the literature cannot substitute for those entries.
Unsupported assessments place the writer above other authors while withholding the evidence readers would need to assess the claim.
Supply the directory, topic links, section locations, or source relations that make navigation useful.
Use a hierarchy when it helps readers locate material; do not add an introductory verdict on the field in place of the resources themselves.
