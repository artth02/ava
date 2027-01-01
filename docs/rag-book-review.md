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
| 1 | Evaluate retrieval apart from generation: precision@k, recall@k, MRR (6) | `lore_question_corpus.json` checks final reply text only; the real-corpus run has no embedder, so the passage path (`_retrievePassages`) is unmeasured | Tells a wrong entity from a wrong passage from a wrong template |
| 2 | Promote real failures into the golden set (6) | Cases added by hand; `ConsoleLog` is a 500-entry memory buffer | Every live miss becomes a regression case |
| 3 | Log each interaction: question, retrieved context, answer, outcome (6) | `LoreReply` holds stages, "Understood as", `usedFacts`; nothing stored | Opt-in local miss log; rollup report in `tool/` |
| 4 | Human feedback, one tap (3, 6) | None | Cheapest accuracy signal; feeds #3 |
| 5 | Evaluation gate in CI, no-regression thresholds, versioned benchmark (6, 10) | `eval_lore` / `lore_bench` are manual | Retrieval hit rate and p95 cannot regress silently |
| 6 | Hybrid search: vector + lexical (BM25), fused by RRF or weighted score (3) | Vector only for passages; no FTS5/BM25 anywhere | SQLite FTS5 needs no new dependency; fixes named-thing-not-in-top-5 |
| 7 | Rerank chain: relevance, then diversity (MMR), then custom rules (3) | Fixed floor 0.35, +0.15 boost for resolved refs, `passageAnswers` title check | Replaces one hand-tuned cutoff with something measured by #1 |
| 8 | Metadata pre-filtering before vector search (2, 3) | `identifyShip` filters by kind; `boostRefs` | Filter by kind from the question frame: less noise |
| 9 | Chunk enrichment: attach known structured facts to a hit chunk (9) | Passage and candidate facts are separate | No-LLM, low-risk, data already here |
| 10 | Keep chunks inside the embedder's token window (2) | Measured (`chunk_token_check.dart`): only prose is cut, see Status | Over-long input is silently truncated |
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
  - Fix, not built: in the corpus build, cut a long article into pieces of at most the
    window, each keeping the title, and let retrieval give one passage per title. It
    re-embeds the prose and makes the corpus larger; decide on the `deep` score after it.
- Next: wait for the question log; #6, #8, #9 and #12 only where it or the metrics show a
  failure; #10's fix if the split is judged worth the bigger corpus.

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
  source: sanitise at ingest first (3).
- Judge "faithful but wrong" (stale or bad data) separately from "unfaithful" (pipeline
  fault) when reading the miss log (6).
- Do not adopt a graph, a reranker model or an agent without numbers from #1 showing the
  failures need it (6, 9, 10).
