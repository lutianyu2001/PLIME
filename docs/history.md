# History

## 2026-12-11: Standard timed twice as slow on Linux

The first timing of the Standard model on Linux gave more than twice the paper's per-key time (Ubuntu 24.04, librime
1.10.0, 2586 keys without each case's first: mean 78.48 ms against 35.26). Two things in the timing caused it, not
the plugin or the data. First, another evaluation ran 26 drivers on the CPUs that share core 6's L3 cache
(0-7 and 16-23), which the gate did not look at: core 6 then ran at 0.32-0.43 instructions a cycle. Second, the
timing fed the driver the keys alone, while the paper's gave each case its context (`keys<TAB>context` with
SENTENCE_MAKER_CONTEXT_PROPERTY=1): with the L3 group idle and no context, mean 80.95 ms; with context, 32.91 ms
(p99 57.35 against the paper's 63.21). Keys alone are slower only because the driver commits nothing: every case
then has the empty context, so the sentence maker's memo, which is dropped when the context changes, holds the
states of all earlier cases up to its limit of 4000, and each collector cycle marks that heap (with the limit at
500, keys alone run as fast as with context, 34.04 against 34.15 ms). In a frontend every commit changes the
context, so typing without context starts from an empty memo; the slowdown is not the product's. PinyinLM's E96
(69dc8c7e, in PLIME from adfe7cc) then put the memo back to its root when a composition is cleared without a commit:
keys alone 26.3 ms a key. Counting instructions (`perf stat -e instructions:u`) on 15 of the cases showed the same
work as the paper's setup throughout. Timings are now taken with each case's context, while every CPU of core 6's L3
cache is idle. The scripts and their output: `build/diag/standard-latency-2026-12-11/`
(not in Git), the memo runs in its `no-context-memo/`.

## 2026-12-11: Arch's Lua 5.5 plugin typed with the wrong context

On Arch Linux, whose librime 1.18.0 runs the plugin on Lua 5.5.1, the Standard model's p99 per-key time was 94.28 ms
against 57.33 on Ubuntu (mean 32.60 against 32.91), all of it on each case's second key, the first at a new context:
58.4 ms against 21.2. The cause is in the plugin, not in Lua's speed: Lua 5.5's utf8.offset returns two values, the
start and the end of the character, where 5.4 returned the start alone, and five calls in PinyinLM's sentence_maker.lua
(cda38c6a, lines 195, 215, 648, 697 and 912) pass it last to string.sub, which then takes the end as its own and cuts a
single character where the rest of the string was meant. The context windows, the shadow trunk's target and the memo
keys of states past the attention window came out wrong. Driving the 2586 timing keys with their contexts on Arch
(logged by SENTENCE_MAKER_LOG): on 5.5 the context the plugin used differed from 5.4's at 195 keys and the first
candidate at 76; with the five calls wrapped in parentheses, 5.5 gave 5.4's context and first candidate at every key and
the same output byte for byte. Neither the collector's parameters (a8398547, p99 94.79 ms) nor rime-ice's force_gc
(91.65 ms) had changed the tail. A librime-lua of our own built against Lua 5.4 had brought the tail down first (beside
an anchor of 35.35 ms: mean 36.19, p99 65.21, second key 23.2); with the fix, PinyinLM c08715b9 (in PLIME from 1ef5841),
Arch keeps its own plugin: mean 32.11 ms, p99 60.11, second key 20.0, beside an anchor of 35.16 ms. lua55.sh now fails
on such a call. The scripts and their output: `build/diag/arch-lua55-2026-12-11/` (not in Git); the times in its logs
were taken on a loaded machine and only compare the runs with one another.
