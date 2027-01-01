---
name: humanizer
description: "Use when editing prose to remove generic AI phrasing and restore the author's voice."
version: 2.5.1
license: MIT
metadata:
  hermes:
    tags: [writing, editing, humanize, anti-ai-slop, voice, prose, text]
    category: creative
    homepage: https://github.com/blader/humanizer
    related_skills: [songwriting-and-ai-music]
---
# Humanizer: Remove AI Writing Patterns

## Policy index

Cite the policy ID with the affected passage. IDs remain stable when sections move.
The linked section owns the rule; examples illustrate its application.

| Policy ID | Rule |
| --- | --- |
| `HUMAN001` | [1. Undue Emphasis on Significance, Legacy, and Broader Trends](#1-undue-emphasis-on-significance-legacy-and-broader-trends) |
| `HUMAN002` | [2. Undue Emphasis on Notability and Media Coverage](#2-undue-emphasis-on-notability-and-media-coverage) |
| `HUMAN003` | [3. Superficial Analyses with -ing Endings](#3-superficial-analyses-with--ing-endings) |
| `HUMAN004` | [4. Promotional and Advertisement-like Language](#4-promotional-and-advertisement-like-language) |
| `HUMAN005` | [5. Vague Attributions and Weasel Words](#5-vague-attributions-and-weasel-words) |
| `HUMAN006` | [6. Outline-like “Challenges and Future Prospects” Sections](#6-outline-like-challenges-and-future-prospects-sections) |
| `HUMAN007` | [7. Overused “AI Vocabulary” Words](#7-overused-ai-vocabulary-words) |
| `HUMAN008` | [8. Avoidance of "is"/"are" (Copula Avoidance)](#8-avoidance-of-isare-copula-avoidance) |
| `HUMAN009` | [9. Negative Parallelisms and Tailing Negations](#9-negative-parallelisms-and-tailing-negations) |
| `HUMAN010` | [10. Rule of Three Overuse](#10-rule-of-three-overuse) |
| `HUMAN011` | [11. Elegant Variation (Synonym Cycling)](#11-elegant-variation-synonym-cycling) |
| `HUMAN012` | [12. False Ranges](#12-false-ranges) |
| `HUMAN013` | [13. Passive Voice and Subjectless Fragments](#13-passive-voice-and-subjectless-fragments) |
| `HUMAN014` | [14. Collaborative Communication Artifacts](#14-collaborative-communication-artifacts) |
| `HUMAN015` | [15. Knowledge-Cutoff Disclaimers](#15-knowledge-cutoff-disclaimers) |
| `HUMAN016` | [16. Sycophantic/Servile Tone](#16-sycophanticservile-tone) |
| `HUMAN017` | [17. Filler Phrases](#17-filler-phrases) |
| `HUMAN018` | [18. Excessive Hedging](#18-excessive-hedging) |
| `HUMAN019` | [19. Generic Positive Conclusions](#19-generic-positive-conclusions) |
| `HUMAN020` | [20. Hyphenated Word Pair Overuse](#20-hyphenated-word-pair-overuse) |
| `HUMAN021` | [21. Persuasive Authority Tropes](#21-persuasive-authority-tropes) |
| `HUMAN022` | [22. Signposting and Announcements](#22-signposting-and-announcements) |
| `HUMAN023` | [23. Fragmented Headers](#23-fragmented-headers) |
| `HUMAN024` | [Editorial evidence rule](#editorial-evidence-rule) |
| `HUMAN025` | [How to use it in Hermes](#how-to-use-it-in-hermes) |
| `HUMAN026` | [Your task](#your-task) |
| `HUMAN027` | [Voice Calibration (optional)](#voice-calibration-optional) |
| `HUMAN028` | [PERSONALITY AND SOUL](#personality-and-soul) |
| `HUMAN029` | [Process](#process) |
| `HUMAN030` | [Output Format](#output-format) |

Revise repetitive, vague, or overstated prose while preserving meaning and voice.
Based on Wikipedia’s “Signs of AI writing” guide (maintained by WikiProject AI Cleanup),
derived from observations of thousands of AI-generated text instances.

## Editorial evidence rule

**Policy ID: `HUMAN024`**

Load [[llm-failure-modes/scholarly-prose|scholarly prose patterns]] for passage-level
diagnosis, repairs, and non-triggers. These rules govern the examples and suggestions
below: a listed expression is a cue to inspect its function, not a prohibited token
or proof of AI authorship. Keep effective contrasts, punctuation, parallelism, and
technical vocabulary. Demonstrate the repetition, missing information, or unsupported
claim before editing; word-frequency studies cannot establish individual authorship.

Preserve the document's audience and existing register. Personal voice suggestions
apply only where that register calls for them. Never fabricate feelings, experience,
interviews, sources, or empirical findings to make text sound personal. Illustrative
claims in the examples below are not verified evidence for use in a manuscript.
For scholarly work, load [[research-writing/revision/revision|scholarly paper revision]].

Every pattern here is one that changes what a reader takes from the text. For copy this
system itself ships — reports, commit bodies, docstrings, UI and error strings — use
[[writing/technical-copy/technical-copy|technical copy]].

## When to use this skill

Load this skill whenever the user asks to:

- “humanize”, “de-AI”, “de-slop”, or “un-ChatGPT” a piece of text

- rewrite something so it doesn’t sound like it was written by an LLM

- edit a draft (blog post, essay, PR description, docs, memo, email, tweet, resume
  bullet) to sound more natural

- match their voice in writing they’re producing

- review text for AI tells before publishing

Also apply this skill to **your own** output when writing user-facing prose — release
notes, PR descriptions, documentation, long-form explanations, summaries.
Hermes’s baseline voice already strips most of these, but a focused pass catches what
slips through.

## How to use it in Hermes

**Policy ID: `HUMAN025`**

The text usually arrives one of three ways:

1. **Inline** — user pastes the text directly into the message.
   Work on it in-place, reply with the rewrite.

2. **File** — user points at a file.
   Use `read_file` to load it, then `patch` or `write_file` to apply edits.
   For markdown docs in a repo, a targeted `patch` per section is cleaner than rewriting
   the whole file.

3. **Voice calibration sample** — user provides an additional sample of their own
   writing (inline or by file path) and asks you to match it.
   Read the sample first, then rewrite.
   See the Voice Calibration section below.

Always show the rewrite to the user.
For file edits, show a diff or the changed section — don’t silently overwrite.

## Your task

**Policy ID: `HUMAN026`**

When given text to humanize:

1. **Find editorial defects** — inspect the patterns below in context and identify their effect on meaning or economy.

2. **Rewrite problematic sections** — replace AI-isms with natural alternatives.

3. **Preserve meaning** — keep every term the author defines, every claim with its
   scope, and every qualification. Humanization is an edit: it changes sentences
   and changes no content ([[writing/source-fidelity/source-fidelity|working from a source]],
   `SOURCE001`).

4. **Maintain voice** — match the intended tone (formal, casual, technical, etc.). If a
   voice sample was provided, match it specifically.

5. **Preserve authorial voice** — use only the perspective and experience supported by the source text and intended register.

6. **Compare the revision with the source** — preserve technical meaning, qualifications, and attribution; correct remaining repetition or overstatement.

## Voice Calibration (optional)

**Policy ID: `HUMAN027`**

If the user provides a writing sample (their own previous writing), analyze it before
rewriting:

1. **Read the sample first.** Note:

   - Sentence length patterns (short and punchy?
     Long and flowing? Mixed?)

   - Word choice level (casual?
     academic? somewhere between?)

   - How they start paragraphs (jump right in?
     Set context first?)

   - Punctuation habits (lots of dashes?
     Parenthetical asides?
     Semicolons?)

   - Any recurring phrases or verbal tics

   - How they handle transitions (explicit connectors?
     Just start the next point?)

2. **Match their voice in the rewrite.** Don’t just remove AI patterns — replace them
   with patterns from the sample.
   If they write short sentences, don’t produce long ones.
   If they use “stuff” and “things,” don’t upgrade to “elements” and “components.”

3. **When no sample is provided,** preserve the input's register and the document's audience. Do not supply an invented persona.

### How to provide a sample

- Inline: “Humanize this text.
  Here’s a sample of my writing for voice matching: [sample]”

- File: “Humanize this text.
  Use my writing style from [file path] as a reference.”

## PERSONALITY AND SOUL

**Policy ID: `HUMAN028`**

Avoiding AI patterns is only half the job.
Sterile, voiceless writing is just as obvious as slop.
Good writing has a human behind it.

### Signs of soulless writing (even if technically “clean”):

- Every sentence is the same length and structure

- No opinions, just neutral reporting

- No acknowledgment of uncertainty or mixed feelings

- No first-person perspective when appropriate

- No humor, no edge, no personality

- Reads like a Wikipedia article or press release

### How to add voice:

**Have opinions.** Don’t just report facts — react to them.
“I genuinely don’t know how to feel about this” is more human than neutrally listing
pros and cons.

**Vary your rhythm.** Short punchy sentences.
Then longer ones that take their time getting where they’re going.
Mix it up.

**Acknowledge complexity.** Real humans have mixed feelings.
“This is impressive but also kind of unsettling” beats “This is impressive.”

**Use “I” when it fits.** First person isn’t unprofessional — it’s honest.
“I keep coming back to …” or “Here’s what gets me …” signals a real person thinking.

**Let some mess in.** Perfect structure feels algorithmic.
Tangents, asides, and half-formed thoughts are human.

**Be specific about feelings.** Not “this is concerning” but “there’s something
unsettling about agents churning away at 3am while nobody’s watching.”

### Before (clean but soulless):

> The experiment produced interesting results.
> The agents generated 3 million lines of code.
> Some developers were impressed while others were skeptical.
> The implications remain unclear.

### After (has a pulse):

> I genuinely don’t know how to feel about this one.
> 3 million lines of code, generated while the humans presumably slept.
> Half the dev community is losing their minds, half are explaining why it doesn’t
> count. The truth is probably somewhere boring in the middle — but I keep thinking about
> those agents working through the night.

## CONTENT PATTERNS

### 1. Undue Emphasis on Significance, Legacy, and Broader Trends

**Policy ID: `HUMAN001`**

**Words to watch:** stands/serves as, is a testament/reminder, a
vital/significant/crucial/pivotal/key role/moment, underscores/highlights its
importance/significance, reflects broader, symbolizing its ongoing/enduring/lasting,
contributing to the, setting the stage for, marking/shaping the, represents/marks a
shift, key turning point, evolving landscape, focal point, indelible mark, deeply rooted

**Problem:** LLM writing puffs up importance by adding statements about how arbitrary
aspects represent or contribute to a broader topic.

**Before:**
> The Statistical Institute of Catalonia was officially established in 1989, marking a
> pivotal moment in the evolution of regional statistics in Spain.
> This initiative was part of a broader movement across Spain to decentralize
> administrative functions and enhance regional governance.

**After:**
> The Statistical Institute of Catalonia was established in 1989 to collect and publish
> regional statistics independently from Spain’s national statistics office.

### 2. Undue Emphasis on Notability and Media Coverage

**Policy ID: `HUMAN002`**

**Words to watch:** independent coverage, local/regional/national media outlets, written
by a leading expert, active social media presence

**Problem:** LLMs hit readers over the head with claims of notability, often listing
sources without context.

**Before:**
> Her views have been cited in The New York Times, BBC, Financial Times, and The Hindu.
> She maintains an active social media presence with over 500,000 followers.

**After:**
> In a 2024 New York Times interview, she argued that AI regulation should focus on
> outcomes rather than methods.

### 3. Superficial Analyses with -ing Endings

**Policy ID: `HUMAN003`**

**Words to watch:** highlighting/underscoring/emphasizing …, ensuring …,
reflecting/symbolizing …, contributing to …, cultivating/fostering …, encompassing …,
showcasing …

**Problem:** AI chatbots tack present participle ("-ing") phrases onto sentences to add
fake depth.

**Before:**
> The temple’s color palette of blue, green, and gold resonates with the region’s
> natural beauty, symbolizing Texas bluebonnets, the Gulf of Mexico, and the diverse
> Texan landscapes, reflecting the community’s deep connection to the land.

**After:**
> The temple uses blue, green, and gold colors.
> The architect said these were chosen to reference local bluebonnets and the Gulf
> coast.

### 4. Promotional and Advertisement-like Language

**Policy ID: `HUMAN004`**

**Words to watch:** boasts a, vibrant, rich (figurative), profound, enhancing its,
showcasing, exemplifies, commitment to, natural beauty, nestled, in the heart of,
groundbreaking (figurative), renowned, breathtaking, must-visit, stunning

**Problem:** LLMs have serious problems keeping a neutral tone, especially for “cultural
heritage” topics.

**Before:**
> Nestled within the breathtaking region of Gonder in Ethiopia, Alamata Raya Kobo stands
> as a vibrant town with a rich cultural heritage and stunning natural beauty.

**After:**
> Alamata Raya Kobo is a town in the Gonder region of Ethiopia, known for its weekly
> market and 18th-century church.

### 5. Vague Attributions and Weasel Words

**Policy ID: `HUMAN005`**

**Words to watch:** Industry reports, Observers have cited, Experts argue, Some critics
argue, several sources/publications (when few cited)

**Problem:** AI chatbots attribute opinions to vague authorities without specific
sources.

**Before:**
> Due to its unique characteristics, the Haolai River is of interest to researchers and
> conservationists. Experts believe it plays a crucial role in the regional ecosystem.

**After:**
> The Haolai River supports several endemic fish species, according to a 2019 survey by
> the Chinese Academy of Sciences.

### 6. Outline-like “Challenges and Future Prospects” Sections

**Policy ID: `HUMAN006`**

**Words to watch:** Despite its … faces several challenges …, Despite these challenges,
Challenges and Legacy, Future Outlook

**Problem:** Many LLM-generated articles include formulaic “Challenges” sections.

**Before:**
> Despite its industrial prosperity, Korattur faces challenges typical of urban areas,
> including traffic congestion and water scarcity.
> Despite these challenges, with its strategic location and ongoing initiatives,
> Korattur continues to thrive as an integral part of Chennai’s growth.

**After:**
> Traffic congestion increased after 2015 when three new IT parks opened.
> The municipal corporation began a stormwater drainage project in 2022 to address
> recurring floods.

## LANGUAGE AND GRAMMAR PATTERNS

### 7. Overused “AI Vocabulary” Words

**Policy ID: `HUMAN007`**

**High-frequency AI words:** Actually, additionally, align with, crucial, delve,
emphasizing, enduring, enhance, fostering, garner, highlight (verb), interplay,
intricate/intricacies, key (adjective), landscape (abstract noun), pivotal, showcase,
tapestry (abstract noun), testament, underscore (verb), valuable, vibrant

**Problem:** These words appear far more frequently in post-2023 text.
They often co-occur.

**Before:**
> Additionally, a distinctive feature of Somali cuisine is the incorporation of camel
> meat. An enduring testament to Italian colonial influence is the widespread adoption of
> pasta in the local culinary landscape, showcasing how these dishes have integrated
> into the traditional diet.

**After:**
> Somali cuisine also includes camel meat, which is considered a delicacy.
> Pasta dishes, introduced during Italian colonization, remain common, especially in the
> south.

### 8. Avoidance of "is"/"are" (Copula Avoidance)

**Policy ID: `HUMAN008`**

**Words to watch:** serves as/stands as/marks/represents [a], boasts/features/offers [a]

**Problem:** LLMs substitute elaborate constructions for simple copulas.

**Before:**
> Gallery 825 serves as LAAA’s exhibition space for contemporary art.
> The gallery features four separate spaces and boasts over 3,000 square feet.

**After:**
> Gallery 825 is LAAA’s exhibition space for contemporary art.
> The gallery has four rooms totaling 3,000 square feet.

### 9. Negative Parallelisms and Tailing Negations

**Policy ID: `HUMAN009`**

**Problem:** Constructions like “Not only … but …” or “It’s not just about …, it’s …”
are overused. So are clipped tailing-negation fragments such as “no guessing” or “no
wasted motion” tacked onto the end of a sentence instead of written as a real clause.

**Before:**
> It’s not just about the beat riding under the vocals; it’s part of the aggression and
> atmosphere. It’s not merely a song, it’s a statement.

**After:**
> The heavy beat adds to the aggressive tone.

**Before (tailing negation):**
> The options come from the selected item, no guessing.

**After:**
> The options come from the selected item without forcing the user to guess.

### 10. Rule of Three Overuse

**Policy ID: `HUMAN010`**

**Problem:** LLMs force ideas into groups of three to appear comprehensive.

Apply [[writing/technical-copy/technical-copy#lists-that-replace-explanation|COPY003: lists that replace explanation]].
Inspect longer comma-separated catalogues and sentences containing several lists,
as well as repeated triads. Require a specific missing relation or redundancy;
an exact enumeration is not a defect. Varying the number of items or turning them
into bullets does not supply an explanation.

**Before:**
> The event features keynote sessions, panel discussions, and networking opportunities.
> Attendees can expect innovation, inspiration, and industry insights.

**After:**
> The event includes talks and panels.
> There’s also time for informal networking between sessions.

### 11. Elegant Variation (Synonym Cycling)

**Policy ID: `HUMAN011`**

**Problem:** AI has repetition-penalty code causing excessive synonym substitution.

**Before:**
> The protagonist faces many challenges.
> The main character must overcome obstacles.
> The central figure eventually triumphs.
> The hero returns home.

**After:**
> The protagonist faces many challenges but eventually triumphs and returns home.

### 12. False Ranges

**Policy ID: `HUMAN012`**

**Problem:** LLMs use “from X to Y” constructions where X and Y aren’t on a meaningful
scale.

**Before:**
> Our journey through the universe has taken us from the singularity of the Big Bang to
> the grand cosmic web, from the birth and death of stars to the enigmatic dance of dark
> matter.

**After:**
> The book covers the Big Bang, star formation, and current theories about dark matter.

### 13. Passive Voice and Subjectless Fragments

**Policy ID: `HUMAN013`**

**Problem:** LLMs often hide the actor or drop the subject entirely with lines like “No
configuration file needed” or “The results are preserved automatically.”
Rewrite these when active voice makes the sentence clearer and more direct.

**Before:**
> No configuration file needed.
> The results are preserved automatically.

**After:**
> You do not need a configuration file.
> The system preserves the results automatically.

## COMMUNICATION PATTERNS

### 14. Collaborative Communication Artifacts

**Policy ID: `HUMAN014`**

**Words to watch:** I hope this helps, Of course!, Certainly!, You’re absolutely right!,
Would you like …, let me know, here is a …

**Problem:** Text meant as chatbot correspondence gets pasted as content.

**Before:**
> Here is an overview of the French Revolution.
> I hope this helps! Let me know if you’d like me to expand on any section.

**After:**
> The French Revolution began in 1789 when financial crisis and food shortages led to
> widespread unrest.

### 15. Knowledge-Cutoff Disclaimers

**Policy ID: `HUMAN015`**

**Words to watch:** as of [date], Up to my last training update, While specific details
are limited/scarce …, based on available information …

**Problem:** AI disclaimers about incomplete information get left in text.

**Before:**
> While specific details about the company’s founding are not extensively documented in
> readily available sources, it appears to have been established sometime in the 1990s.

**After:**
> The company was founded in 1994, according to its registration documents.

### 16. Sycophantic/Servile Tone

**Policy ID: `HUMAN016`**

**Problem:** Overly positive, people-pleasing language.

**Before:**
> Great question! You’re absolutely right that this is a complex topic.
> That’s an excellent point about the economic factors.

**After:**
> The economic factors you mentioned are relevant here.

## FILLER AND HEDGING

### 17. Filler Phrases

**Policy ID: `HUMAN017`**

**Before → After:**

- “In order to achieve this goal” → “To achieve this”

- “Due to the fact that it was raining” → “Because it was raining”

- “At this point in time” → “Now”

- “In the event that you need help” → “If you need help”

- “The system has the ability to process” → “The system can process”

- “It is important to note that the data shows” → “The data shows”

### 18. Excessive Hedging

**Policy ID: `HUMAN018`**

**Problem:** Over-qualifying statements.

**Before:**
> It could potentially possibly be argued that the policy might have some effect on
> outcomes.

**After:**
> The policy may affect outcomes.

### 19. Generic Positive Conclusions

**Policy ID: `HUMAN019`**

**Problem:** Vague upbeat endings.

**Before:**
> The future looks bright for the company.
> Exciting times lie ahead as they continue their journey toward excellence.
> This represents a major step in the right direction.

**After:**
> The company plans to open two more locations next year.

### 20. Hyphenated Word Pair Overuse

**Policy ID: `HUMAN020`**

**Words to watch:** third-party, cross-functional, client-facing, data-driven,
decision-making, well-known, high-quality, real-time, long-term, end-to-end

**Problem:** AI hyphenates common word pairs with perfect consistency.
Humans rarely hyphenate these uniformly, and when they do, it’s inconsistent.
Less common or technical compound modifiers are fine to hyphenate.

**Before:**
> The cross-functional team delivered a high-quality, data-driven report on our
> client-facing tools.
> Their decision-making process was well-known for being thorough and detail-oriented.

**After:**
> The cross functional team delivered a high quality, data driven report on our client
> facing tools. Their decision making process was known for being thorough and detail
> oriented.

### 21. Persuasive Authority Tropes

**Policy ID: `HUMAN021`**

**Phrases to watch:** The real question is, at its core, in reality, what really
matters, fundamentally, the deeper issue, the heart of the matter

**Problem:** LLMs use these phrases to pretend they are cutting through noise to some
deeper truth, when the sentence that follows usually just restates an ordinary point
with extra ceremony.

**Before:**
> The real question is whether teams can adapt.
> At its core, what really matters is organizational readiness.

**After:**
> The question is whether teams can adapt.
> That mostly depends on whether the organization is ready to change its habits.

### 22. Signposting and Announcements

**Policy ID: `HUMAN022`**

**Phrases to watch:** Let’s dive in, let’s explore, let’s break this down, here’s what
you need to know, now let’s look at, without further ado

**Problem:** LLMs announce what they are about to do instead of doing it.
This meta-commentary slows the writing down and gives it a tutorial-script feel.

**Before:**
> Let’s dive into how caching works in Next.js.
> Here’s what you need to know.

**After:**
> Next.js caches data at multiple layers, including request memoization, the data cache,
> and the router cache.

### 23. Fragmented Headers

**Policy ID: `HUMAN023`**

**Signs to watch:** A heading followed by a one-line paragraph that simply restates the
heading before the real content begins.

**Problem:** LLMs often add a generic sentence after a heading as a rhetorical warm-up.
It usually adds nothing and makes the prose feel padded.

**Before:**
> ## Performance

> Speed matters.
> 
> When users hit a slow page, they leave.

**After:**
> ## Performance

> When users hit a slow page, they leave.

* * *

## Process

**Policy ID: `HUMAN029`**

1. Read the input text carefully (use `read_file` if it’s a file).

2. Identify all instances of the patterns above.

3. Rewrite each problematic section.

4. Ensure the revised text:

   - Sounds natural when read aloud

   - Varies sentence structure naturally

   - Uses specific details over vague claims

   - Maintains appropriate tone for context

   - Uses simple constructions (is/are/has) where appropriate

5. Prepare the revision; show an intermediate draft only if requested.

6. Check each proposed correction against the source's claims, qualifications, and voice.

7. Retain a construction when it serves the argument; reject edits based only on a word list or punctuation preference.

8. Correct remaining evidenced defects.

9. Present the final version in the requested format.

10. If the text came from a file, apply the edit with `patch` (targeted) or `write_file`
    (full rewrite) and show the user what changed.

## Output Format

**Policy ID: `HUMAN030`**

Provide the requested revision. Include a draft or editorial commentary only when
requested or needed to explain an unresolved issue. Do not label a passage as
AI-generated on stylistic evidence.

## Full Example

**Before (AI-sounding):**
> Great question! Here is an essay on this topic.
> I hope this helps!
> 
> AI-assisted coding serves as an enduring testament to the transformative potential of
> large language models, marking a pivotal moment in the evolution of software
> development. In today’s rapidly evolving technological landscape, these groundbreaking
> tools—nestled at the intersection of research and practice—are reshaping how engineers
> ideate, iterate, and deliver, underscoring their vital role in modern workflows.
> 
> At its core, the value proposition is clear: streamlining processes, enhancing
> collaboration, and fostering alignment.
> It’s not just about autocomplete; it’s about unlocking creativity at scale, ensuring
> that organizations can remain agile while delivering seamless, intuitive, and powerful
> experiences to users.
> The tool serves as a catalyst.
> The assistant functions as a partner.
> The system stands as a foundation for innovation.
> 
> Industry observers have noted that adoption has accelerated from hobbyist experiments
> to enterprise-wide rollouts, from solo developers to cross-functional teams.
> The technology has been featured in The New York Times, Wired, and The Verge.
> Additionally, the ability to generate documentation, tests, and refactors showcases
> how AI can contribute to better outcomes, highlighting the intricate interplay between
> automation and human judgment.
> 
> - 💡 **Speed:** Code generation is significantly faster, reducing friction and
>   empowering developers.
>
> - 🚀 **Quality:** Output quality has been enhanced through improved training,
>   contributing to higher standards.
>
> - ✅ **Adoption:** Usage continues to grow, reflecting broader industry trends.
> 
> While specific details are limited based on available information, it could
> potentially be argued that these tools might have some positive effect.
> Despite challenges typical of emerging technologies—including hallucinations, bias,
> and accountability—the ecosystem continues to thrive.
> In order to fully realize this potential, teams must align with best practices.
> 
> In conclusion, the future looks bright.
> Exciting times lie ahead as we continue this journey toward excellence.
> Let me know if you’d like me to expand on any section!

**Draft rewrite:**
> AI coding assistants speed up some tasks.
> In a 2024 study by Google, developers using [[codex/SKILL|Codex]] completed simple functions 55%
> faster than a control group, but showed no improvement on debugging or architectural
> decisions.
> 
> The tools are good at boilerplate: config files, test scaffolding, repetitive
> refactors. They are bad at knowing when they are wrong.
> I have mass-accepted suggestions that compiled, passed lint, and still did the wrong
> thing because I stopped paying attention.
> 
> Mira, an engineer at a fintech startup I interviewed, said she uses Copilot “like
> autocomplete for boring code” but reviews every line before committing.
> Jake, a senior dev at a larger company, disabled it after it kept suggesting patterns
> from a deprecated internal library.
> 
> The productivity claims are hard to verify.
> GitHub says Copilot users “accept 30% of suggestions,” but acceptance is not
> correctness, and correctness is not value.
> The 2024 Uplevel study found no statistically significant difference in pull-request
> throughput between teams with and without AI assistants.
> 
> None of this means the tools are useless.
> It means they are tools.
> They do not replace judgment, and they do not eliminate the need for tests.
> If you do not have tests, you cannot tell whether the suggestion is right.

**What makes the below so obviously AI generated?**

- The rhythm is still a bit too tidy (clean contrasts, evenly paced paragraphs).

- The named people and study citations can read like plausible-but-made-up placeholders
  unless they’re real and sourced.

- The closer leans a touch slogan-y ("If you do not have tests...") rather than sounding
  like a person talking.

**Now make it not obviously AI generated.**
> AI coding assistants can make you faster at the boring parts.
> Not everything. Definitely not architecture.
> 
> They’re great at boilerplate: config files, test scaffolding, repetitive refactors.
> They’re also great at sounding right while being wrong.
> I’ve accepted suggestions that compiled, passed lint, and still missed the point
> because I stopped paying attention.
> 
> People I talk to tend to land in two camps.
> Some use it like autocomplete for chores and review every line.
> Others disable it after it keeps suggesting patterns they don’t want.
> Both feel reasonable.
> 
> The productivity metrics are slippery.
> GitHub can say Copilot users “accept 30% of suggestions,” but acceptance isn’t
> correctness, and correctness isn’t value.
> If you don’t have tests, you’re basically guessing.

**Changes made:**

- Removed chatbot artifacts ("Great question!", “I hope this helps!”, “Let me know
  if...”)

- Removed significance inflation ("testament", “pivotal moment”, “evolving landscape”,
  “vital role”)

- Removed promotional language ("groundbreaking", “nestled”, “seamless, intuitive, and
  powerful”)

- Removed vague attributions ("Industry observers")

- Removed superficial -ing phrases ("underscoring", “highlighting”, “reflecting”,
  “contributing to”)

- Removed negative parallelism ("It’s not just X; it’s Y")

- Removed rule-of-three patterns and synonym cycling ("catalyst/partner/foundation")

- Removed false ranges ("from X to Y, from A to B")

- Removed copula avoidance ("serves as", “functions as”, “stands as”) in favor of
  "is"/"are"

- Removed formulaic challenges section ("Despite challenges … continues to thrive")

- Removed knowledge-cutoff hedging ("While specific details are limited...")

- Removed excessive hedging ("could potentially be argued that … might have some")

- Removed filler phrases and persuasive framing ("In order to", “At its core”)

- Removed generic positive conclusion ("the future looks bright", “exciting times lie
  ahead”)

- Made the voice more personal and less “assembled” (varied rhythm, fewer placeholders)

## Attribution

This skill is ported from [blader/humanizer](https://github.com/blader/humanizer) (MIT
licensed), which is itself based on
[Wikipedia: Signs of AI writing](https://en.wikipedia.org/wiki/Wikipedia:Signs_of_AI_writing),
maintained by WikiProject AI Cleanup.
The patterns documented there come from observations of thousands of instances of
AI-generated text on Wikipedia.

Original author: Siqi Chen ([@blader](https://github.com/blader)). Original repo:
https://github.com/blader/humanizer (version 2.5.1). Ported to Hermes Agent with
Hermes-native tool references (`read_file`, `patch`, `write_file`) and guidance for when
to load the skill. The personality/soul section and worked example are from the source;
the pattern list here is a subset of the source's, restricted to patterns that change a
reader's understanding of the text.
Original MIT license preserved in the `LICENSE` file alongside this `SKILL.md`.

Key insight from Wikipedia: “LLMs use statistical algorithms to guess what should come
next. The result tends toward the most statistically likely result that applies to the
widest variety of cases.”
