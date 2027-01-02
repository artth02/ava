# RAG patterns review (from "Hands-On RAG for Production", Mendelevitch and Bao, O'Reilly, 2026)

Our own notes and judgements, written in our words. The book itself is not in the repo
(it is copyrighted; buy or borrow it if you want the detail). Chapter numbers point to where
each idea is covered.

A.V.A is mostly structured lookups (SQL over `UniverseDatabase`) worded by templates, plus a
small brute-force cosine search over ~15k chunks for prose. The LLM never answers. So the
book's scale, vendor, security and multimodal chapters do not apply; its measurement and
retrieval chapters do.

## Do (in this order)

| # | Pattern (chapter) | A.V.A today | Why it pays |
|---|---|---|---|
| 1 | Evaluate retrieval apart from generation: precision@k, recall@k, MRR (6); since 1.126.1 also what the reply says, `answerContains` | `lore_question_corpus.json` checks final reply text only; the real-corpus run has no embedder, so the passage path (`_retrievePassages`) is unmeasured | Tells a wrong entity from a wrong passage from a wrong template |
| 2 | Promote real failures into the golden set (6) | Cases added by hand; `ConsoleLog` is a 500-entry memory buffer | Every live miss becomes a regression case |
| 3 | Log each interaction: question, retrieved context, answer, outcome (6) | `LoreReply` holds stages, "Understood as", `usedFacts`; nothing stored | Opt-in local miss log; rollup report in `tool/` |
| 4 | Human feedback, one tap (3, 6) | None | Cheapest accuracy signal; feeds #3 |
| 5 | Evaluation gate in CI, no-regression thresholds, versioned benchmark (6, 10) | `eval_lore` / `lore_bench` are manual | Retrieval hit rate and p95 cannot regress silently |
| 6 | Hybrid search: vector + lexical (BM25), fused by RRF or weighted score (3) | Vector only for passages; no FTS5/BM25 anywhere | SQLite FTS5 needs no new dependency; fixes named-thing-not-in-top-5 |
| 7 | Rerank chain: relevance, then diversity (MMR), then custom rules (3) | Fixed floor 0.35, +0.15 boost for resolved refs, `passageAnswers` title check | Replaces one hand-tuned cutoff with something measured by #1 |
| 8 | Metadata pre-filtering before vector search (2, 3) | `identifyShip` filters by kind; `boostRefs` | Filter by kind from the question frame: less noise |
| 9 | Chunk enrichment: attach known structured facts to a hit chunk (9) | Passage and candidate facts are separate | No-LLM, low-risk, data already here |
| 10 | Keep chunks inside the embedder's token window (2) | Done in 1.125.15: only prose was cut; long articles are now split into pieces, see Status | Over-long input is silently truncated |
| 11 | Pre-publish retrieval smoke test through the real embedder (4, 6) | `check_corpus` gate is structural | Catches a bad embedding build before users get it |
| 12 | "Did you mean" from the near-miss entity or passage (3) | `notFound` says so, no suggestion | Better dead ends |

## Status

- Done in 1.125.0: #1 for entities (`retrieves` in the corpus, scored in the corpus test;
  passages still unmeasured, they need the embedder), #2 (`tool/lore/turn_report.dart
  --promote`), #3 (opt-in `turns.jsonl`), #4 ("Not right" link).
- Done in 1.125.1: #1 for passages, `tool/lore/passage_eval.dart` on the real corpus and
  embedder (cases: `test/fixtures/passage_corpus.json`). **Baseline (2026-12-27, 22
  questions): recall@5 0.864, precision@5 0.563, MRR 0.795; 3 of 3 lookalike questions
  correctly get no passage.** The 3 misses are all the `passageAnswers` title-word check
  dropping a passage the vector search had, not the search itself:
  - "What is the Xi'an Empire?": the title's parenthetical alias "(SaoXy'an)" counts as
    words nobody says, so half the title is never covered. Fix: score the title without
    its parenthetical.
  - "Who is the Imperator?": one word of "United Empire of Earth Imperator". A title's
    last word could count as its short name.
  - "What was the era when humans spread to new systems?": described, not named; the check
    refuses these on purpose (see its comment). Only a better rerank (#7) could win these
    back safely.
  Precision@5 is low because a hit often brings 2-4 neighbours (the Vanduul Kingship plus
  four other Vanduul articles): a relevance cut-off relative to the top score (#7) would
  trim them.
- Done in 1.125.2: the two title-check fixes (alias in brackets and apostrophes ignored in
  `passageAnswers`; `passageShortName` for a long title's last word). Measured on the
  real corpus, 24 questions: **recall@5 0.864 → 0.955, precision@5 0.563 → 0.654, MRR
  0.795 → 0.886**; 5 of 5 lookalikes get no passage. A first version of the short-name
  rule let "What are the trials?" return "Messer Era War Crimes Trials" (similarity
  0.42, against 0.60 for the Imperator), so it needs a similarity of 0.5. One miss
  remains on purpose (the described, unnamed era question).
- Done in 1.125.3: #5 and #11. Entity retrieval was already gated: the build's quality
  gate runs the question corpus on the new halves, `retrieves` scores included. The prose
  search now has its own gate: `refresh_corpus.ps1` runs `passage_eval.dart` on every game
  build against the new halves and the real embedder, and stops (no publish, a GitHub issue,
  as for any gate stop) when recall falls under 0.90, MRR under 0.85 or a lookalike question
  gets a passage (floors in `test/fixtures/passage_corpus.json`, measured 0.955 / 0.886).
  This is also the pre-publish smoke test through the real embedder: a bad embedding build
  fails it. Raise the floors when the search improves; a case for each new miss goes in
  the fixture.
- Measured and **not adopted**, #7 (2026-12-27). Two ideas, both checked against the
  baseline above:
  - A cut-off relative to the top score would only raise precision@5 (0.654): the answer
    and its credit line read the first passage and nothing else (`ctx.passages.first` in
    the template), so dropping the neighbours changes nothing a pilot hears.
  - Reranking by how fully the question names a title (share of the title's words said,
    then how many) was built and run: MRR fell 0.886 → 0.864. "Which alien empire did
    humans have a cold war with?" put the one-word title "Humans" ahead of the right
    article (0.71 similarity). The two questions it was meant to fix ("the Kilian
    system", "the Nine Tails") resolve to real entities, whose structured answer is used,
    so their passage order never reaches the pilot. Backed out.
  - What this leaves: rank 1 matters only when a passage is the whole answer (nothing
    resolved), and there the title check plus similarity already put the right article
    first in every case but the described-not-named one. Revisit only if the question log
    shows a wrong first passage.
- #10 measured (2026-12-31, `dart run tool/lore/chunk_token_check.dart`, 6,099 chunks): the
  embedder reads 128 word pieces of `title + body` and drops the rest without a word.
  882 chunks (14.5%) go past it, but only **prose** is a real gap: 560 of 1,479 articles
  (37.9%) are over, and 29.5% of all prose text is never seen (median 114 pieces, p95 290,
  longest Siege of Tiber 1,780). Items 7.3% over (2.1% of text unseen), ships 5.8% (0.8%),
  commodities 4.4% (2.1%), places 3.3% (0.3%): nothing to fix there. Articles are stored
  whole and the title leads the text, so a question that names the article still matches,
  which is why recall and MRR look good; a question about what is *deep inside* one cannot
  match by meaning.
  - Measured with the passage eval's non-gated `deep` group (7 questions, answers past the
    window in Siege of Tiber, Hades System, the AI Research Act, the Akari-Kr.ē Treaty and
    Fall of Virgil): recall@5 0.429, MRR 0.167; 4 of 7 get no right article, and the 3 that
    do are found by a name in the question, at rank 2-3. The gate is unchanged (0.955 /
    0.886, 5/5 lookalikes). This is the baseline to beat.
  - Done in 1.125.15, the split: `splitLongProse` (`ingest/prose_split.dart`) cuts an
    article over 85 words into pieces of about 60-80 words at the ends of sentences (a
    heading stays with what follows it, a scrap at the end takes sentences from the piece
    before it), each embedded under the article's title; the first piece keeps the source
    reference, the others add `#2`, `#3`. The budget is in words because a price build has
    no vocabulary to count word pieces with (measured: 1.33 word pieces a word, 1.67 at
    p99). Retrieval searches 20, keeps the best piece of each article, or its first when
    that is within 0.03 (`onePiecePerArticle`), and then five passages, so an article's
    pieces never crowd others out and "Tell me about X" still starts at the start.
    Measured on the real corpus (2026-12-31): prose over the window 37.9% → 1.4%, prose
    text unseen 29.5% → 0.2% (2,873 prose chunks from 1,479), the corpus 6,099 → 7,493
    chunks, the online half 11.3 → 12.6 MB. Gate unchanged (recall 0.955, MRR 0.886, 5/5
    lookalikes), precision@5 0.654 → 0.686. **Deep group: recall 0.429 → 0.571, MRR 0.167 →
    0.500** (4 of 7 found, 3 of them first). The other three are not the window's doing: two
    never name the article ("the self-driving buses in Tokyo", "refuse to help people
    leave Cyrene") and nothing else in the question resolves, so `passageAnswers` drops the
    passage on purpose (it is what keeps lookalike questions from answering); the third
    ranks under five other articles. Loosening that check is #7's ground, not this one's.
  - It reaches installed apps with the next article refresh (about monthly, or
    `corpus-online.yml` by hand with articles on): the split is made where the articles
    are fetched, and a price-only build carries the last texts over unchanged, so it
    never needs the model.
- Found live 2027-01-02: "How did the Siege of Tiber end?" answered about the system Tiber. The
  article was retrieved (rank 1) but a resolved place wins over any passage. Fixed in 1.125.17:
  an article whose every title word is in the question, with the place only part of the title,
  answers instead (`articleNamedOverPlace`). Measured on the real corpus with the embedder over
  115 questions (the question corpus plus place and article cases): it fires on 5, the three
  Siege questions, "What is Hurston Dynamics?" and "Tell me about the Fall of Virgil", and on
  none of the corpus's 98; the passage gate is unchanged (0.955 / 0.886, 5/5 lookalikes).
- Done in 1.126.1 (what the pilot hears, found 2027-01-02 by reading real answers):
  - **A piece-level score.** The passage eval found the right article while the reply stopped
    before the answer. A case with `answerContains` (phrases, any one) is now scored on the
    text of the whole reply (template, no LLM), printed apart, not gated. Baseline on the real
    corpus, 9 cases: **3 of 9** held the answer.
  - **Why "how did it end?" failed.** Raw piece scores (Siege of Tiber, the two Tevarin wars,
    the Xi'an-Human Cold War): the embedder scores a question by the title's words, so the
    opening piece (0.70-0.73) beat the closing one, and for the Siege a late battle won
    (0.762). "End" adds nothing. Dropping the first-piece lead for a question asking beyond
    the title changed nothing (tried, backed out). What works is structural: an ending is
    what an article says last, so a question with an end word (`asksHowItEnded`) reads the
    closing two sentences of the best piece and the piece after it (`closingSentences`).
    **3 of 9 became 7 of 9** (the four end questions all hold the answer), 41 words on
    average (three sentences gave 52 and began on a dangling "It was…"); recall, MRR and the
    lookalike count unchanged (0.958 / 0.896 on the fixture's 24 questions, 5/5).
  - **Article markup is plain in the chat too** (`plainProse`): headings were spoken right
    since 1.125.18 but still shown as "# BACKGROUND". Done in the template, not at ingest:
    ingest would change the text of 220 chunks and re-embed them for no gain in search.
  - Still failing, on purpose recorded: "Who ordered Tiber II to be bombed?" (a resolved place
    beats a passage when the question does not name the article; it now says "Not sure I
    have exactly that", not the false "that's all I have") and "When was the Hades System
    first visited by Humans?" (traced in 1.126.2: "visited" was heard as the ship 85X Limited,
    two letters off its alias "limited"; the everyday-word guard knew "visit" but not "visited",
    so it now takes a verb's -ed and -ing forms. The reply is now "Hades is a system", still
    not the article: "Hades System" is the place plus a place noun, which by design stays the
    place).
- Next: turn on "Keep a log of questions" (it is off, so nothing collects the evidence);
  #6, #8, #9 and #12 only where the log or the metrics show a failure; a place beating a
  passage when the article is not named, or is the place plus a place noun ("Hades System"),
  is the open miss above.

## Already done (keep)

Query rewriting to the subject words; stage timing with p95; atomic, hash-named corpus
updates with rollback and rejection memory; stable entity ids and pinned game versions;
groundedness guard on any polish; tables as real grids; local-first small models.

## Skip, with reasons

- GraphRAG and a graph DB: we already have the relations as tables; GraphRAG needs an LLM to
  build and suits slow-changing text, not daily prices. Add query types for any multi-hop
  question that actually fails.
- Agentic multi-step retrieval: latency and loop risk against a voice-reply budget.
- Late interaction rerankers, vector DBs, ANN, sharding, microservices, RBAC, GDPR, HIPAA,
  PII redaction, OCR, video and audio, LLM-as-judge, response caching (turns are ~15 ms).
- Revisit caching only if #1/#5 timings show a hot spot.

## Watch-outs

- If an LLM ever answers again, wiki and article text becomes an indirect prompt-injection
  source: sanitise at ingest first (3). Markup is a separate matter: it is removed when an
  answer is shown (`plainProse`), not from the corpus.
- Judge "faithful but wrong" (stale or bad data) separately from "unfaithful" (pipeline
  fault) when reading the miss log (6).
- Do not adopt a graph, a reranker model or an agent without numbers from #1 showing the
  failures need it (6, 9, 10).
