# {short title of the solved problem and chosen solution}

- Status: {proposed | accepted | deprecated | superseded by [NNNN](NNNN-other-adr.md)}
- Date: {YYYY-MM-DD when the decision was last updated}
- Deciders: {everyone involved in the decision} <!-- optional -->
- Consulted: {people whose opinions were sought; two-way comms} <!-- optional -->
- Informed: {people kept up-to-date; one-way comms} <!-- optional -->

<!-- This is a MADR 4.0 record. Keep it to ONE decision. Delete optional sections
     and HTML comments you don't need rather than leaving them empty. -->

## Context and Problem Statement

{Describe the context and problem in 2–3 sentences, or as a question to be answered.
Why is a decision needed now? What forces are in play? Link to issues, designs, or
prior ADRs if helpful.}

## Decision Drivers <!-- optional -->

- {decision driver 1, e.g. a constraint, requirement, or concern}
- {decision driver 2, e.g. security boundary must live close to the data}
- {decision driver 3, e.g. fits the existing stack / hosting model}

## Considered Options

- {option 1 — title}
- {option 2 — title}
- {option 3 — title}

## Decision Outcome

Chosen option: "{option N — title}", because {justification — e.g. it is the only
option that meets driver X, or it is the best trade-off across the drivers}.

### Consequences

- Good, because {positive consequence, e.g. one place to reason about authz}.
- Bad, because {negative consequence or cost we are accepting, e.g. policies must be
  written and tested for every table}.
- Neutral, because {follow-on effect that is neither clearly good nor bad}.

### Confirmation <!-- optional -->

{How will we confirm the decision is implemented and upheld? e.g. a review checklist,
an integration test that asserts cross-tenant reads fail, a CI policy check, an arch
review.}

## Pros and Cons of the Options

### {option 1 — title}

{optional one-line description or link to more detail}

- Good, because {argument a}
- Good, because {argument b}
- Neutral, because {argument c}
- Bad, because {argument d}

### {option 2 — title}

{optional one-line description or link to more detail}

- Good, because {argument a}
- Neutral, because {argument b}
- Bad, because {argument c}

### {option 3 — title}

{optional one-line description or link to more detail}

- Good, because {argument a}
- Bad, because {argument b}

## More Information <!-- optional -->

{Anything else relevant: links to related ADRs (and which supersede which), external
references, the agreement itself, where/when to revisit this decision, or how it
connects to other decisions in this repo.}
