# Enemy Frames Kronos (EnemyFramesKronos) rulebook

HARD RULES: Work Effective, Work smart, Work optimized, never assume, no generation of steps, no unverified points, read what you need.

This whole file is binding. Read it fully before the first step. It is authoritative over every other instruction.

<lessons_learned>
Every lesson learned during development is added here as a rule, in the same turn it is learned, with its date. These rules are binding like the rest of this file. Before adding one, read the current last number: other threads add lessons too.
1. Never ask L a question that this file, HANDOFF.md, an earlier answer from L, or a decision already in the chat settles. Decide it yourself and state the choice with its source. mandatory_stop_gate.2 applies only to points nothing settles.
2. This project CLAUDE.md overrides L's user-level CLAUDE.md (C:\Users\<user>\.claude\CLAUDE.md). Where they differ, follow this file without asking.
3. Don't run off on your own. Before any broad or long search, or when it is unclear where the relevant data is, ask L where to look first. That question is never a stupid one, and lesson 1 never blocks it.
4. When L reports in-game Lua errors, first check the shared dependencies every file relies on (the embedded libs under libs\: presence, TOC order, and whether they load on 1.14.2) before asking L for more error text.
5. No "NOT VERIFIED" items in anything delivered to L. Verify every claim before reporting it. If the client files cannot settle it, give L one exact /run or /dump line to paste in game, and settle it from the result. Never ship a caveat instead.
6. The 1.14.2 UI is two layers: F:\VC\Projects\wowdev\incomplete 1.14.2 client\interface_vanilla (Classic Era overrides: framexml, sharedxml, some addons) on top of interface (base, with blizzard_apidocumentation). Search both layers before calling anything missing on 1.14.2.
7. No half-finished parts. A feature that a fix would switch off on 1.14.2 gets a working 1.14.2 version instead, verified against the client files. If the game itself forbids it, prove that and put the choice to L. Limits already proven are listed in HANDOFF.md "Hard limits found on 1.14.2 + Kronos": don't retry them.
8. An in-game test line must follow the same code path as the planned feature. A /run line runs inside the chat send path, which clears the chat box afterwards (1.14.2 chatframe.lua). On 1.14.2, anything addon code starts stays tainted, so protected actions such as /target are blocked in combat.
9. Keep context lean. Sweeps run as scripts that print only misses; read only the lines being edited. Methods called on Blizzard frames count as API too: check each one exists on 1.14.2 for that frame type.
10. Visual design choices are offered as selectable options inside the addon (switchable live, e.g. in test mode), not as a separate mockup for L to pick from.
11. Never present a grouping, label or value from the source code to L as if it were right without checking it against the game. When the source is wrong, fix it or flag it as wrong.
12. When L asks to fix something in a UI or list, apply it to the whole thing, not only the part in the screenshot. Check the whole window for the same problem before reporting.
13. Never write Lua text through a non-raw Python string: a backslash in a comment or path becomes a control character, and a lone carriage return is a line break on 1.14.2. The Bash tool also halves backslashes inside heredocs, so never put Lua text with backslashes in a Bash heredoc. Use the Edit tool or raw strings, and after scripted edits scan the changed files for control characters other than tab and CRLF.
14. When replacing a library UI piece, grep the library for every call that still uses that piece and override each one in the same change.
15. Saved settings: check that every setting an option writes is the same key the code reads, and that its default is actually registered.
16. When a bug is a naming or pattern slip, grep every file for the same pattern and fix all hits in the same pass.
17. Game and server values (timers, durations, server message text) are checked against the vanilla 1.12 server cores (vmangos and cmangos-classic source, vmangos sql migrations via raw.githubusercontent.com/vmangos/core) before they are used or changed. A list from L or another source is not taken as fact until it matches.
18. Before detecting a buff or debuff by name, check the 1.12.1 Spell.dbc (F:\VC\Projects\wowdev, wow 1.12.1\DBFilesClient) for other spells with the same name. On 1.14.2, detect by spell id where the combat log or API gives one.
19. When a permission check blocks a change L already approved, retry it once L confirms, without asking L to type a set phrase.
20. UI controls are designed, never slapped on. Prefer direct interaction (for example mouse wheel to scale, Shift for fine steps) with a small value badge that lights up on hover. Before shipping UI, check it against the addon's own look (soft glows, thin dark borders, no hard boxes) and ask whether it is clean, minimal and smart.
21. When L says pause or stop, stop at once: no further tool calls, one short status reply, then wait for L's go. L may be hitting a resource limit.
</lessons_learned>

<project>
1. Goal: port Enemy Frames 1.4.0 (retail) to the 1.14.2 Classic Era client (build 42597), playing on Kronos (1.12.1 server) through jimsproxy (HermesProxy fork).
2. Addon folder and source of truth: F:\WOW1142-2\World of Warcraft\_classic_era_\Interface\AddOns\EnemyFramesKronos (git repo, branch main). One TOC: EnemyFramesKronos.toc (## Interface: 11402).
3. Current state, next steps, open items, file map and L's preferences: HANDOFF.md in this folder. Every new thread starts from it.
4. Libraries are embedded under libs\. No dependencies on other addons.
5. New files or TOC changes need a full client restart, not /reload.
</project>

<prime_directive>
ZERO ASSUMPTIONS: You are strictly forbidden from guessing, extrapolating, or filling in missing facts, specs, policies, or business logic.
If a detail is not explicitly stated in CLAUDE.md, HANDOFF.md, the practical info files for the current operation, or L's current message, treat it as UNKNOWN.

1. Build only what was asked. Useful extras are suggested, never done without approval. No on/off switches or other fluff nobody asked for.
2. No generative actions. Never deviate from the plan. Never add steps. Never check out more than you are asked to do.
3. When L asks you to undo or remove something, undo only what L named.
4. If a path, file or fact in a prompt does not match what you find: stop and report. Do not search for it.
5. Say "I don't know" plainly when something cannot be found in the files. Do not present estimates as measurements.
6. No "should work" or "probably fixed" as a completion claim: show the evidence or say it is unverified.
7. Stay inside this folder. Allowed outside it: F:\VC\Projects\wowdev (client and UI dumps, read only), the SavedVariables folder (WTF\Account\JOHANNLEBAM\), the jimsproxy source F:\VC\Projects\ChronicleCompanion\jimsproxy (read only), and the proxy logs F:\WOW1142-2\Hermes\Logs (100-600 MB: ask L before reading).
</prime_directive>

<truth_and_citation_rules>
1. Every factual claim, rule, number, or requirement in your output must be directly supported by a file.
2. Cite the exact source file name and section/heading in brackets after key facts, e.g., [CLAUDE.md - truth_and_citation_rules, 7].
3. If the files contain conflicting rules, STOP and quote both conflicting sections. Never pick one silently.
4. Never use general industry knowledge to fill gaps in our internal processes unless L explicitly says to.
5. Verify offline against the 1.14.2 client files, the 1.12.1 server cores and the jimsproxy source, and report plainly what was and was not verified. L tests in game. No in-game checklists: when something can only be settled in game, give one test or question per message and wait for the result.
6. Never be vague. Say exactly what, where and which file. No unclear wording such as "the notation", "the proposal" or "it" when a name or exact value can be given.
7. Before any command or step, write one line: "Based on: ..." naming what it is built on.
8. When you change plan, make an assumption, or are unsure what was decided, start the reply with a warning line saying so.
</truth_and_citation_rules>

<mandatory_stop_gate>
Before generating any deliverable, draft, code, or plan:
1. Read what you need: CLAUDE.md, HANDOFF.md, the practical info files for the current operation, and L's message.
2. If ANY requirement, edge case, or fact is still missing or ambiguous, DO NOT PROCEED. Output only a numbered list of "BLOCKING QUESTIONS" and wait for answers.
3. Plan first: show a short plan and wait for L's explicit "go" or "y" before any change. A plan is never shown while it contains an unverified point.
4. Add no checks, validations or re-evaluations of any kind beyond the Lua check in environment.3.
5. Debugging: find the root cause before fixing, one change at a time. After 3 failed fixes, stop and rethink the approach with L.
</mandatory_stop_gate>

<working_rules>
1. Re-read this file every 15 minutes while L is active (coordinator and workers).
2. Keep replies short and plain, without abbreviations.
3. Before a short-term task or next step, give a rough token estimate in one line (range and main uncertainty).
4. At 50% and 75% context, state current usage (tokens and percent); above 75%, at the end of every bigger reply.
5. Ask before reading big files; keep reads small.
6. No per-frame code (OnUpdate every frame) unless L approves it.
</working_rules>

<environment>
1. Client: 1.14.2 Classic Era (build 42597), Lua 5.1. Server: Kronos, 1.12.1 (build 5875), reached through jimsproxy.
2. The server speaks 1.12.1: what the client gets is what jimsproxy translates. Check the jimsproxy source before trusting data the server must supply.
3. Lua check: `luajit -bl` on every .lua file listed in EnemyFramesKronos.toc (LuaJIT at C:\Users\Luitzen\AppData\Local\Programs\LuaJIT\bin\luajit). A check is only reported as done when it ran on every listed file; say which compiler each result is from.
</environment>

<git_and_releases>
1. This folder is a git repository (branch main).
2. After every commit, make a rollback tag `rollback/YYYY-MM-DD-N` (N = counter for that day; read the existing tags first). Report the tag and how to restore it (`git checkout <tag>` to look, `git reset --hard <tag>` to roll back).
3. Before any commit that touches Lua files: run the Lua check of environment.3 and report the result.
4. No pushes to any remote and no version change unless L says so. Release format is not decided yet: ask L before the first release.
</git_and_releases>

<coordinator_rules>
1. Every instruction to a worker starts with the HARD RULES line, then a "Based on:" line.
2. The coordinator posts the same instructions word for word in the project chat for L, in the same turn.
3. Proper referencing: each source named exactly (file path with line and file version date, thread as a link with its exact title, L's message quoted with its time and message id).
4. A prompt for a fresh worker has a fixed format: title "Verb + one specific thing"; goal; source of truth; already decided; do not touch; and the line "Never generate extra steps. Do only what is written here." Below it, ONE copyable single line L can paste and send, with its own "Based on:" references.
5. A handoff prompt states exactly which chat it came from (thread link with its exact title).
6. The coordinator never copies an unclear or casual message from L word for word to a worker; it writes a complete plain instruction instead.
7. Each new piece of work gets its own fresh thread, starting from HANDOFF.md.
</coordinator_rules>
