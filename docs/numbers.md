# Echo benchmarks

## Two plain operands with a long second word

At `fd5bb5d`, two 4,096-byte words separated by a space triggered a second exec. The example now flushes the block containing the space, writes all remaining complete blocks of the second word together, then writes its tail and the newline. For words of 4,097 and 16,389 bytes, GNU echo 9.7 issued writes of 4,096, 4,096, 12,288 and 8 bytes. If the first write failed, GNU discarded the first word's remaining byte and started the next block with the space. If the second or third failed, only the newline remained pending.

With fallback blocked, 125 operand pairs passed 25 comparisons each on Linux x86-64. Of those 3,125 comparisons, 2,000 had a second word of at least 4,096 bytes. Retained bytes, status, diagnostics and traced writes to both streams matched GNU, including partial writes, alternating errors, nonblocking and broken pipes, file limits and full devices. Another 420 single-word comparisons and 200 controls passed. The stdout block size, terminal, descriptor, option, override and environment guards still apply.

Two trials rotated 14 cases and four binaries in opposite orders on one core. Each used 20 warmup rounds and 336 measured rounds of fresh processes named `echo` with `LC_ALL=C` and output to `/dev/null`. Cells give median wall / child CPU time in µs. The duplicate was byte-identical to `fd5bb5d`. Lengths below exclude the separating space and newline.

| Operand lengths | Trial | fd5bb5d | Duplicate | Updated | GNU |
|---|---:|---:|---:|---:|---:|
| 4096 + 4096 | 1 | 1061.5 / 917.5 | 1053.5 / 915.5 | 379.7 / 290 | 738.1 / 636 |
| 4096 + 4096 | 2 | 1018.5 / 886 | 1014.2 / 890 | 368.7 / 286 | 724.3 / 624 |
| 12288 + 12288 | 1 | 1142 / 993.5 | 1142.3 / 991 | 482.3 / 385 | 766 / 661 |
| 12288 + 12288 | 2 | 1102.1 / 969 | 1093.3 / 967 | 466.6 / 377 | 748.5 / 646 |
| 4097 + 16389 | 1 | 1129.1 / 970 | 1105.1 / 969.5 | 439.9 / 346 | 760.1 / 655.5 |
| 4097 + 16389 | 2 | 1071.7 / 950.5 | 1092.6 / 959 | 424.1 / 336 | 747.5 / 645 |
| 0 + 8192 | 1 | 1032.5 / 906 | 1047 / 907.5 | 362.4 / 274 | 740.7 / 637 |
| 0 + 8192 | 2 | 1014.7 / 889 | 1021 / 902.5 | 349.1 / 267.5 | 732.6 / 632 |

Previously native splits of 4,095, 4,096 and 8,192 bytes including the space improved in trial 1 and slowed by 0.9%, 0.4% and 1.4% in trial 2. Short plain, disabled and single `-n` controls also moved in both directions, slowing by at most 0.9%. Plain single words slowed by 2.0% at 4,096 in trial 1 and 2.2% at 8,192 in trial 2. Overrides stayed within 1% of baseline. Disabled and override calls still took 1,011–1,049 µs. Identical baseline copies differed by up to 5.3%.

Median RSS over 15 snapshots blocked on a full pipe fell from 1,424 to 276 KiB for two 4,096-byte words and from 1,480 to 324 KiB for two 12,288-byte words. GNU used 1,448 and 1,464 KiB. Earlier native splits stayed at 244, 248 and 276 KiB. Snapshots exclude earlier peaks. The example grew from 207,184 to 207,696 bytes. Rebuild with `kit/build.sh ./echo example becho.main`. The shared kit is unchanged.

## Two plain operands with a short second word

At `58c35ff`, two plain operands totaling 4,096 bytes including the space triggered a second exec. Revision `fd5bb5d` handled two plain operands with a second word shorter than 4,096 bytes under the same stdout and environment checks as one long word. After the first word's full blocks, the rest of the first word, space and second word can fill at most one more block. Longer second words still handed over before output at that revision.

The failure cases that motivated `b4e4efc` depend on which operation fills or flushes the buffer. A failed first word leaves the space and second word pending. If the second word triggers a failed flush, GNU echo 9.7 still attempts the newline. If the newline itself triggers that failure, GNU drops it. GNU also writes the diagnostic in separate pieces, so an error on stderr can leave later pieces intact.

All 1,962 comparisons across 109 pairs matched GNU on retained bytes, exit status, diagnostics and stdout and stderr writes. Traces blocked fallback in 1,062 native cases and verified handover in 900 others. Cases included empty and unequal operands, ordinary and size-limited files, full devices, broken and nonblocking pipes, failures on writes 1–3 and alternating write errors. Another 420 single-word cases and 135 dispatch and descriptor controls passed.

Two trials rotated 14 cases and four executables in opposite orders on one Linux x86-64 core. Each used 20 warmup rounds and 336 measured rounds of fresh processes named `echo`, with `LC_ALL=C` and output to `/dev/null`. Cells give median wall / child CPU time in µs. The duplicate was byte-identical to `58c35ff`. Lengths include the space and exclude the newline. The first word held half the total, rounded down.

| Bytes | Trial | 58c35ff | Duplicate | Updated | GNU |
|---|---:|---:|---:|---:|---:|
| 4095 | 1 | 341.9 / 258.5 | 337.8 / 254 | 336.1 / 254 | 742.1 / 637.5 |
| 4095 | 2 | 319.2 / 243 | 333.6 / 253 | 323.2 / 245 | 720.3 / 615 |
| 4096 | 1 | 1005.2 / 888 | 1016.3 / 883.5 | 362.5 / 275 | 731.2 / 627.5 |
| 4096 | 2 | 969 / 858 | 988 / 863 | 348.8 / 265 | 720.5 / 619 |
| 4097 | 1 | 1003.6 / 878.5 | 1000.2 / 880 | 360.6 / 273.5 | 738 / 633 |
| 4097 | 2 | 976.8 / 858 | 983.2 / 864.5 | 349.3 / 266 | 730.3 / 623.5 |
| 8192 | 1 | 1033.8 / 902 | 1032.9 / 900 | 380.9 / 293.5 | 736.7 / 633.5 |
| 8192 | 2 | 1006.9 / 883 | 1011.3 / 889 | 374.9 / 292.5 | 727.3 / 626 |
| 8193 | 1 | 1022.6 / 893 | 1034.9 / 898 | 1040.1 / 904.5 | 732.6 / 633 |
| 8193 | 2 | 1004.1 / 878.5 | 1002.6 / 882.5 | 997 / 883.5 | 715.1 / 618 |

At 4,096 bytes, a three-byte second word took 339–358 µs and a trailing empty word took 338–353 µs. The 8,193-byte split still handed over, moving by +1.7% and −0.7%. Override calls moved by +1.4% and −0.1%, disabled by −0.8% and +0.2%. Short plain and single `-n` calls improved in both trials. Plain single words of 4,096 and 8,192 bytes improved in trial 1 and slowed by 2.4% and 1.2% in trial 2. The 4,095-byte split slowed by 1.3% in trial 2. Identical copies differed by up to 4.5%.

Median RSS over 15 snapshots blocked on a full pipe fell from 1,468 to 248 KiB at 4,096 bytes and from 1,452 to 276 KiB at 8,192. GNU used 1,444 and 1,456 KiB. These snapshots exclude earlier peaks. The binary grew from 206,736 to 207,184 bytes. Rebuild with `kit/build.sh ./echo example becho.main`. The shared kit is unchanged.

## Moving argument buffers into the shared kit

With `BLOOD_TOOLS_OFF=1`, two 160-round checks of `echo hello world` gave 974.9 and 955.2 µs at `6e013b6` versus 961.5 and 980.6 µs at `c18495d`. The difference changed direction. Direct GNU echo 9.7 took 713.9 and 727.4 µs. Disabled calls still need a second exec.

Blood 0.0.23 emitted a buffer copy and drop for each owned nonempty argument in `words()`. Moving the fresh value into the vector removed those operations. The handover code still packs the argument list once. For a 65,536-byte operand, traces before the second exec went from eight mappings and one unmap to seven mappings and no unmaps. Median minor faults across both executables fell from 159–160 to 143 for large inputs. Short calls and 512 arguments retained the same median fault counts.

Two trials rotated 11 cases and four binaries on one Linux x86-64 core in opposite orders. Each used 20 warmup rounds and 352 measured rounds of fresh processes named `echo`, with `LC_ALL=C` and output to `/dev/null`. Cells give median wall / child CPU time in µs. The duplicate was byte-identical to `6e013b6`. The first five cases in each trial were disabled. The 512 arguments repeated `hello`, an empty word, `x` and `a b`. Option groups contained 65,536 letters after the dash, all `n` except for an initial `z` in the invalid group, followed by the operand `ok`.

| Case | Trial | 6e013b6 | Duplicate | Move | GNU |
|---|---:|---:|---:|---:|---:|
| Disabled hello world | 1 | 971.8 / 851 | 974.6 / 850.5 | 986.8 / 856 | 726.2 / 621.5 |
| Disabled hello world | 2 | 952.2 / 828.5 | 959.4 / 835 | 945.1 / 831 | 723.4 / 610 |
| 512 arguments | 1 | 1431.8 / 1260 | 1432.7 / 1263 | 1419.9 / 1237.5 | 872.4 / 745 |
| 512 arguments | 2 | 1393 / 1234.5 | 1435.1 / 1243 | 1376.8 / 1203.5 | 856.3 / 730 |
| Valid group | 1 | 1555.4 / 1363.5 | 1495 / 1324.5 | 1479.8 / 1284.5 | 925.9 / 797.5 |
| Valid group | 2 | 1449.5 / 1284 | 1451.2 / 1290 | 1399.1 / 1236 | 907 / 786 |
| Invalid group | 1 | 1390.9 / 1223 | 1377.6 / 1218.5 | 1339.8 / 1170 | 834.2 / 709 |
| Invalid group | 2 | 1357 / 1191.5 | 1345.7 / 1194 | 1298.9 / 1147.5 | 813.2 / 693 |
| One 65,536-byte word | 1 | 1375.7 / 1217.5 | 1382.4 / 1214 | 1333.9 / 1174 | 825.2 / 704.5 |
| One 65,536-byte word | 2 | 1369.3 / 1203 | 1390.7 / 1237 | 1324.2 / 1161.5 | 812.4 / 697 |

Large disabled inputs improved by 3.0–4.9% against the primary baseline. The 512-argument case improved by 0.8–1.2%. Disabled short calls moved by +1.5% and −0.7%, with CPU up 5 and 2.5 µs. Identical copies differed by up to 4.3%. These results show no consistent short-call speedup.

Plain short, 4,096 and 8,192 bytes took 285–305, 334–348 and 351–358 µs. Trial 1 improved, while trial 2 slowed by 2.0%, 0.7% and 1.5% respectively. The `-n` controls took 318–322 and 332–335 µs, improving in trial 1 and slowing by 0.3% and 0.2% in trial 2. Split 4,096 still handed over at 983–1,026 µs, within 0.2% of baseline.

Median RSS across 11 snapshots blocked on a full pipe stayed at 248 / 256 KiB for plain 4,096 / 8,192 and 248 / 260 KiB with `-n`. Short native fell from 236 to 232 KiB. Disabled short rose from 1,436 to 1,452 KiB, and 512 arguments from 1,424 to 1,456 KiB. Those snapshots measured GNU after exec. Pre-exec RSS and peak memory remain unverified. The example shrank from 206,864 to 206,736 bytes.

The current example and the example source from `v0.1.0` both passed handover checks with the changed kit. Rebuild the current example directly. Vendored and tag-pinned consumers need a release containing the change and a rebuild as described in the [guide](guide.md).

## One long plain word after -n

At `c18495d`, a single 4,096-byte word after `-n` triggered a second exec. The example now uses the plain-word block writer for exactly `-n` and one operand that starts with a non-dash byte, under the same stdout and environment checks. GNU echo 9.7 writes the complete blocks together. With no pending newline, a failed block write discards the remainder and reports a generic write error. A successful block write at an exact multiple of 4,096 needs no further write. Failure while flushing a nonempty remainder includes the OS reason.

With fallback blocked, 210 comparisons each for plain and `-n` calls matched GNU on retained bytes, stdout writes, status and diagnostics. The 14 lengths ranged from 1 to 65,535 bytes. Cases included nonblocking pipes with 4,095, 4,096 and 4,097 bytes free, broken pipes, file size limits, full devices and errors injected on write 1 or 2. Another 175 controls covered split and option calls, overrides, disabled and POSIX modes, closed descriptors and terminals.

Two trials rotated 12 cases and four binaries on one Linux x86-64 core in opposite orders. Each used 20 warmup rounds and 384 measured rounds of fresh processes named `echo`, with `LC_ALL=C` and output to `/dev/null`. Cells give median wall / child CPU time in µs. The duplicate was a byte-identical baseline copy.

| Trial | Bytes after `-n` | c18495d | Duplicate | Native | GNU |
|---|---:|---:|---:|---:|---:|
| 1 | 4095 | 331.6 / 246 | 321.6 / 241 | 326.7 / 244 | 736.8 / 637 |
| 2 | 4095 | 317.3 / 242 | 336.5 / 251 | 322.3 / 243 | 730.5 / 626.5 |
| 1 | 4096 | 1037.1 / 901.5 | 1031.0 / 899.5 | 336.8 / 251 | 734.2 / 636 |
| 2 | 4096 | 999.7 / 877 | 1017.3 / 884 | 337.2 / 252 | 735.5 / 629 |
| 1 | 4097 | 1021.6 / 884 | 1017.4 / 885 | 335.2 / 253 | 738.9 / 630 |
| 2 | 4097 | 1008.6 / 882.5 | 1019.0 / 890.5 | 337.5 / 254 | 755.8 / 640 |
| 1 | 8192 | 1034.1 / 896 | 1041.5 / 904 | 349.9 / 265 | 750.6 / 639.5 |
| 2 | 8192 | 1040.6 / 912 | 1034.6 / 904.5 | 358.3 / 269 | 748.4 / 637 |
| 1 | 16385 | 1164.7 / 987 | 1118.7 / 984 | 429.7 / 333 | 747.8 / 644.5 |
| 2 | 16385 | 1122.1 / 979 | 1118.4 / 981 | 429.7 / 335.5 | 755.5 / 646.5 |

Plain 4,096 and 8,192 stayed native at 343–351 and 362–366 µs. Short `-n` and split calls moved in both directions. Disabled calls slowed by 0.6–3.2%, overrides by 0.4–1.1% and `-ne` by 0.5–0.6%. Identical baseline copies differed by up to 6.1%. Handover still took 1,021–1,065 µs against 730–745 µs for direct GNU.

Median RSS across 15 snapshots blocked on a full pipe fell from 1,452 to 248 KiB at 4,096 bytes and from 1,448 to 260 KiB at 8,192. GNU used 1,424 and 1,456 KiB. Short `-n` stayed at 232 KiB. These snapshots exclude earlier peaks. The binary grew from 206,352 to 206,864 bytes. GNU was 43,432 bytes. Rebuild with `kit/build.sh ./echo example becho.main`. The shared kit is unchanged.

## Native writes for one long plain word

On Linux x86-64 with a non-terminal stdout reporting a 4,096-byte block size, the example writes all complete blocks of one plain word together. It writes the remaining bytes and newline together next. If the first write fails, only the newline is still pending. A successful newline then leaves a generic write error. A failed final write supplies the diagnostic reason. The example never hands over after starting output. At `c18495d`, long split calls, leading options, explicit originals and uncertain buffering conditions still used the original.

The 168 comparisons described below matched GNU echo 9.7 on stdout writes, retained bytes, status and stderr with fallback blocked. Another 112 comparisons covered split arguments, `-n`, disabled and POSIX modes, overrides and closed descriptors. The incorrect one-write implementation at `d1dd91b` is excluded from the timing comparison.

Two trials rotated ten cases and four binaries on one Linux x86-64 core, reversing order in the second trial. Each used 20 warmup rounds and 400 measured rounds of fresh processes named `echo` with `LC_ALL=C` and output to `/dev/null`. Cells show median wall / child CPU time in µs. The duplicate was byte-identical to `a745bb0`.

| Trial | Bytes before newline | a745bb0 | Duplicate | Native | GNU |
|---|---:|---:|---:|---:|---:|
| 1 | 4095 | 329.2 / 248 | 323.3 / 245 | 325.2 / 248 | 707.7 / 612 |
| 2 | 4095 | 324.2 / 249 | 333.8 / 255 | 330.8 / 251.5 | 711.3 / 609 |
| 1 | 4096 | 963.2 / 847.5 | 957.6 / 846 | 336.0 / 254 | 714.1 / 614 |
| 2 | 4096 | 974.8 / 849 | 965.2 / 849 | 342.3 / 260 | 707.6 / 612 |
| 1 | 4097 | 960.1 / 844.5 | 955.9 / 845 | 338.0 / 255 | 704.3 / 610 |
| 2 | 4097 | 969.8 / 852 | 968.9 / 849.5 | 341.4 / 259 | 712.2 / 618 |
| 1 | 8192 | 987.0 / 860.5 | 986.9 / 861 | 359.5 / 275 | 712.1 / 620.5 |
| 2 | 8192 | 990.3 / 870 | 1001.0 / 875.5 | 364.1 / 280.5 | 719.6 / 617 |

Short one- and two-word controls moved in both directions. Disabled calls slowed by 0.9–1.1%, split 4,096 by 0–2.0% and `-n` 4,096 by 0.1–1.6%. Overrides moved by +1.7% and −1.7%. Identical copies differed by up to 4.0%. Handover still took 943–988 µs against 700–723 µs for direct GNU.

Median RSS across 15 snapshots while blocked on a full pipe fell from 1,452 KiB to 244 and 252 KiB at 4,096 and 8,192 bytes respectively. GNU used 1,436 and 1,460 KiB. Short native calls stayed at 232 KiB. These snapshots exclude earlier peaks. The example grew from 205,136 to 206,352 bytes. GNU was 43,432 bytes. Rebuild with `kit/build.sh ./echo example becho.main`. Other tools vendoring the shared kit are unaffected.

## Partial writes with one plain word

At `d1dd91b`, one 4,096-byte or 8,192-byte word passed the ordinary file and full-device checks but failed on a nonblocking pipe with 4,095 bytes free. GNU echo 9.7 attempted the word and newline separately. The word failed and the pipe retained a newline. The example combined both writes and left the first input byte instead. Both exited 1, with different diagnostics.

Injecting an I/O error on write 1 left a newline under GNU and no output under the example. Failing write 2 left the word without its newline under GNU, with status 1. The example issued only one write and exited 0. At `a745bb0`, the 4,096-byte budget covered single words too. A 4,095-byte word plus newline stayed native. Larger calls handed over before writing. Split protections were unchanged.

Across 12 word lengths from 1 to 12,288 bytes, the baseline differed in 27 of 168 comparisons. The change matched all 168, including retained bytes, status and stderr for ordinary and size-limited files, full devices, regular, nonblocking and broken pipes, and injected faults. Traces blocked fallback for native calls.

Two interleaved trials rotated nine cases and four executables on one Linux x86-64 core, reversing order in trial 2. Each used 20 warmup rounds and 396 measured rounds with fresh processes named `echo`, `LC_ALL=C` and output to `/dev/null`. Cells give median wall time / child CPU time in µs. The duplicate was a byte-identical baseline copy. Lengths exclude the newline.

| Trial | Case | Baseline `d1dd91b` | Duplicate | Size check | GNU echo 9.7 |
|---|---|---:|---:|---:|---:|
| 1 | One word, 4095 | 328.5 / 249.5 | 319.0 / 243 | 322.5 / 246 | 684.6 / 600 |
| 2 | One word, 4095 | 339.9 / 257.5 | 345.8 / 263 | 344.4 / 263.5 | 755.0 / 649 |
| 1 | One word, 4096 | 322.7 / 245 | 326.1 / 247 | 934.3 / 829.5 | 690.4 / 603 |
| 2 | One word, 4096 | 352.7 / 265 | 352.3 / 265 | 1029.7 / 896.5 | 743.9 / 641.5 |
| 1 | One word, 4097 | 323.8 / 246 | 326.2 / 247 | 941.3 / 831.5 | 687.7 / 604 |
| 2 | One word, 4097 | 344.3 / 261 | 347.0 / 263.5 | 1012.1 / 887.5 | 759.5 / 644 |
| 1 | One word, 8192 | 342.9 / 262 | 341.8 / 263 | 959.9 / 849 | 695.8 / 605 |
| 2 | One word, 8192 | 370.3 / 283.5 | 374.3 / 285 | 1040.3 / 911 | 760.2 / 647.5 |
| 1 | Split 4096 | 945.9 / 843 | 940.7 / 834.5 | 940.3 / 835 | 687.0 / 599 |
| 2 | Split 4096 | 1029.1 / 898 | 1049.0 / 909 | 1062.8 / 912 | 763.2 / 651 |
| 1 | `hello` | 282.9 / 207.5 | 271.2 / 201 | 276.5 / 204 | 676.2 / 591 |
| 2 | `hello` | 287.2 / 212 | 299.6 / 219 | 291.3 / 214.5 | 745.3 / 639 |
| 1 | `hello world` | 278.9 / 204.5 | 271.6 / 201 | 273.3 / 201 | 673.1 / 588.5 |
| 2 | `hello world` | 297.0 / 219 | 306.8 / 226 | 299.9 / 224 | 746.2 / 635 |
| 1 | Disabled `hello world` | 922.0 / 811 | 909.5 / 807 | 900.4 / 803 | 683.1 / 595 |
| 2 | Disabled `hello world` | 997.8 / 869 | 1013.1 / 878 | 1000.9 / 870.5 | 745.9 / 641 |
| 1 | `-ne 'x\c'` | 286.3 / 211 | 271.2 / 202 | 276.4 / 204 | 677.3 / 591 |
| 2 | `-ne 'x\c'` | 293.7 / 214.5 | 306.8 / 223 | 295.2 / 217.5 | 739.1 / 638 |

Single 4,096, 4,097 and 8,192-byte words took 2.80–2.94× the previous wall time. All controls improved against the primary baseline in trial 1. In trial 2 the 4,095-byte word, split call, short word, two words, disabled and combined options slowed by 1.3%, 3.3%, 1.4%, 1.0%, 0.3% and 0.5% respectively. Identical baselines differed by up to 5.3%.

Median RSS in KiB across 15 blocked-write snapshots for 4,096 / 8,192 bytes rose from 244 / 252 to 1,440 / 1,476 after handover. GNU used 1,464 / 1,456 directly. The short word stayed at 232 KiB. Snapshots exclude earlier peaks. The example shrank from 205,200 to 205,136 bytes. GNU was 43,432 bytes. BusyBox was unavailable. Rebuild with `kit/build.sh ./echo example becho.main`. The shared kit is unchanged.

## Literal double-dash words

GNU echo 9.7 prints `--` and treats the remaining words as operands. Only a sole `--help` or `--version` requests special output. The example now handles other double-dash words within its existing input budget, applying any preceding valid flags. Standalone help and version, disabled calls, explicit originals for leading-dash calls, POSIX mode, closed streams and large split output still hand over before writing.

At `aecb734`, 120 alternating launches of `-- -n` took 1,018.3 µs at the median versus 771.4 µs for GNU. Tracing showed the baseline executing GNU and the new build writing six bytes directly. With a second exec blocked, all 255 non-NUL byte values immediately after `--` matched GNU under `-e`.

Two trials on December 29, 2026 rotated nine cases and four binaries on one Linux x86-64 core, reversing order in trial 2. Each used 20 warmup rounds and 504 measured rounds with fresh processes named `echo` writing to `/dev/null`. Cells give median wall time / child CPU time in µs. The duplicate was a byte-identical baseline copy.

| Trial | Arguments | Baseline `aecb734` | Duplicate | Native literals | GNU echo 9.7 |
|---|---|---:|---:|---:|---:|
| 1 | `-- -n` | 915.1 / 810 | 911.2 / 809 | 287.3 / 212 | 686.2 / 595.5 |
| 2 | `-- -n` | 956.6 / 843 | 970.3 / 841.5 | 293.9 / 213 | 718.9 / 620 |
| 1 | `-e -- 'a\x00b'` | 913.3 / 809 | 913.5 / 807 | 283.8 / 210 | 683.8 / 594 |
| 2 | `-e -- 'a\x00b'` | 963.8 / 853.5 | 975.2 / 854.5 | 295.2 / 216 | 715.6 / 622 |
| 1 | `hello world` | 282.8 / 209 | 277.2 / 205 | 275.8 / 205.5 | 681.8 / 595 |
| 2 | `hello world` | 283.2 / 210 | 291.4 / 211 | 286.1 / 211 | 720.2 / 627.5 |
| 1 | `-ne 'x\c'` | 280.9 / 207 | 271.3 / 204 | 277.2 / 206 | 681.5 / 597 |
| 2 | `-ne 'x\c'` | 283.1 / 210 | 290.7 / 213 | 290.7 / 216 | 720.5 / 626 |
| 1 | `-enZ 'x\c'` | 280.2 / 206 | 271.4 / 202 | 273.8 / 204 | 681.2 / 594 |
| 2 | `-enZ 'x\c'` | 287.5 / 213.5 | 303.5 / 224.5 | 291.6 / 217 | 716.2 / 616.5 |
| 1 | Disabled `-- -n` | 924.4 / 816 | 916.3 / 809 | 925.9 / 820 | 687.8 / 598.5 |
| 2 | Disabled `-- -n` | 963.8 / 844.5 | 967.6 / 840 | 961.0 / 843.5 | 718.9 / 619 |
| 1 | `--version` | 942.9 / 830.5 | 932.5 / 827.5 | 930.7 / 824 | 702.6 / 610 |
| 2 | `--version` | 987.8 / 863 | 977.6 / 859 | 981.3 / 858 | 743.6 / 640 |
| 1 | Split 4,096 bytes | 953.5 / 845 | 946.6 / 837 | 950.8 / 843 | 695.3 / 603 |
| 2 | Split 4,096 bytes | 1008.7 / 876.5 | 1005.7 / 878 | 998.9 / 882 | 736.7 / 631 |
| 1 | Override to GNU, `-- -n` | 920.9 / 812 | 913.2 / 809 | 925.4 / 816.5 | 685.9 / 597 |
| 2 | Override to GNU, `-- -n` | 973.1 / 847 | 972.8 / 849 | 977.1 / 854 | 718.2 / 620 |

Against the primary baseline, override calls slowed by 0.5% and 0.4%. Disabled calls slowed by 0.2% in trial 1. Plain, combined and malformed calls slowed by 1.0%, 2.7% and 1.4% in trial 2. These last four improved in the other trial. Identical baselines differed by up to 5.6%. All handover controls remained slower than direct GNU.

For `-- -n`, median RSS across 15 snapshots blocked on a full pipe was 232 KiB, versus 1,440 and 1,444 KiB after handover for the baseline copies and 1,444 KiB for GNU. These snapshots do not measure peak memory. The example grew from 205,072 to 205,200 bytes. GNU was 43,432 bytes. BusyBox was unavailable. Rebuild with `kit/build.sh ./echo example becho.main`. The shared kit is unchanged.

## Why large split calls still use GNU echo

With 2,048 bytes, a space and 2,047 bytes, GNU echo 9.7 wrote 4,096 bytes then a newline. The native path in `f43ef47` wrote 4,097 bytes together. On a nonblocking pipe with 4,095 bytes free, GNU's first write failed atomically. The native path emitted one byte before failing. Both exited 1. With a file size limit of 4,095 bytes both wrote the same prefix, but only the native path appended the OS reason to the diagnostic.

With a 4,096-byte first word and a 4,095-byte second word, GNU wrote 4,096 bytes twice and then the newline. Injecting an I/O error on write 1 left the separator, second word and newline (4,097 bytes). Failing write 2 left just the first word (4,096 bytes). Both exited 1. The older native path emitted nothing for the first fault and succeeded with all 8,193 bytes for the second because it issued only one write. Even at the same total length, a trailing empty word changed GNU's full-device diagnostic.

Matching this behavior requires the original's buffering and error handling before any output. Changing the error text cannot recover the correct bytes, and handing over after a partial write could duplicate output. The example keeps the pre-write handover from `b4e4efc`. The regression checks inject both faults and compare status, surviving output and stderr with GNU.

On December 29, 2026, two interleaved trials rotated nine cases and four executables on one Linux x86-64 core, reversing order in trial 2. Each used 20 warmup and 360 measured rounds, fresh processes named `echo`, `LC_ALL=C` and output to `/dev/null`. Cells show median wall time / child CPU time in µs. The duplicate was byte-identical to `b4e4efc`. Lengths include separators and exclude the newline.

| Trial | Case | Native `f43ef47` | Current `b4e4efc` | Duplicate | GNU echo 9.7 |
|---|---|---:|---:|---:|---:|
| 1 | Split 4096 | 357.8 / 273 | 984.8 / 870 | 999.2 / 873 | 717.9 / 623 |
| 2 | Split 4096 | 355.4 / 270 | 1005.8 / 886 | 1016.4 / 880 | 741.3 / 629 |
| 1 | Split 8192 | 384.1 / 294 | 1027.3 / 905 | 1013.1 / 901 | 731.2 / 631 |
| 2 | Split 8192 | 384.8 / 299 | 1025.7 / 902.5 | 1050.2 / 905 | 747.8 / 640 |
| 1 | Trailing empty, 4096 | 343.0 / 261 | 983.8 / 864.5 | 978.9 / 862 | 719.8 / 621.5 |
| 2 | Trailing empty, 4096 | 337.1 / 254 | 995.1 / 872 | 1001.4 / 873.5 | 729.5 / 631 |
| 1 | Override to GNU, split 4096 | 362.1 / 274 | 1008.4 / 878 | 1003.3 / 879 | 724.0 / 624.5 |
| 2 | Override to GNU, split 4096 | 359.5 / 273 | 1011.0 / 877.5 | 1028.2 / 893 | 739.7 / 631.5 |
| 1 | Split 4095 | 325.8 / 245 | 336.1 / 253 | 324.7 / 246 | 714.7 / 626 |
| 2 | Split 4095 | 333.1 / 251 | 335.9 / 255.5 | 345.9 / 259 | 730.2 / 628 |
| 1 | Single 4096 | 334.2 / 254 | 344.7 / 262 | 333.9 / 255 | 717.9 / 624 |
| 2 | Single 4096 | 333.0 / 251 | 335.3 / 255 | 347.3 / 263 | 738.2 / 637 |
| 1 | `hello world` | 287.9 / 211 | 301.0 / 220 | 286.9 / 213 | 712.8 / 616 |
| 2 | `hello world` | 294.0 / 215 | 290.8 / 217 | 300.3 / 221 | 727.6 / 625.5 |
| 1 | Disabled `hello world` | 956.8 / 841.5 | 961.3 / 839 | 957.4 / 839 | 712.8 / 614.5 |
| 2 | Disabled `hello world` | 972.7 / 850.5 | 969.9 / 848 | 989.4 / 859.5 | 732.4 / 632 |
| 1 | `-ne 'x\c'` | 292.9 / 216 | 300.4 / 220 | 290.5 / 215 | 713.6 / 619 |
| 2 | `-ne 'x\c'` | 292.3 / 215 | 289.0 / 213 | 299.7 / 219 | 717.1 / 622.5 |

The split cases still cost 2.75–2.83× and 2.67× the old native wall time respectively. Trailing empty and override calls cost 2.87–2.95× and 2.79–2.81×. Single 4,096 and split 4,095 slowed by 0.7–3.2%. Plain, disabled and combined controls moved in both directions. Identical copies differed by up to 4.7%.

Median RSS in KiB across 15 blocked-write snapshots for split 4,096 / 8,192 was 244 / 252 for the earlier native path, 1,460 / 1,472 after handover, 1,440 / 1,444 for the duplicate and 1,448 / 1,428 for GNU. Native plain stayed at 232 KiB. Snapshots exclude earlier peaks. The binaries remained 205,008 and 205,072 bytes respectively, versus 43,432 bytes for GNU. BusyBox was unavailable.

## Plain words and write errors

At `f43ef47`, split plain operands totaling 4,096 or 8,192 bytes including spaces, before the newline, could produce the wrong diagnostic on `/dev/full`. With `argv[0]` set to `echo` and `LC_ALL=C`, both programs exited 1. GNU echo 9.7 printed `echo: write error` while the example added `: No space left on device`. At 4,096 bytes the split case failed during a GNU buffer flush. With one word of the same length, GNU also attempted a separate newline write and reported the OS error. Ordinary files and pipes matched.

At `b4e4efc`, the example applied the 4,096-byte budget to multiple plain words, including spaces and the newline. Larger multiword calls handed over before writing, even when the destination would accept the output. Single plain words still stayed native at that revision. The tests compared files, pipes, full devices and broken pipes across 11 lengths and five operand layouts. Traces blocked a second exec for native cases and checked that handover preceded any write for the others.

Two trials on December 29, 2026 rotated 11 cases and four executables on one Linux x86-64 core, reversing order in trial 2. Each used 20 warmup rounds and 396 measured rounds with fresh processes named `echo` writing to `/dev/null`. Cells give median wall time / child CPU time in µs. The duplicate was a byte-identical baseline copy. Lengths exclude the newline.

| Trial | Case | Baseline `f43ef47` | Duplicate | Size check | GNU echo 9.7 |
|---|---|---:|---:|---:|---:|
| 1 | `hello world` | 312.4 / 226 | 293.8 / 215 | 297.4 / 219 | 735.6 / 644 |
| 2 | `hello world` | 288.8 / 213 | 297.9 / 217 | 291.8 / 215 | 734.0 / 632.5 |
| 1 | Disabled `hello world` | 993.4 / 874.5 | 993.6 / 872.5 | 995.0 / 873 | 740.8 / 642 |
| 2 | Disabled `hello world` | 973.4 / 857 | 989.0 / 869.5 | 996.7 / 862 | 724.1 / 634 |
| 1 | One word, 4095 | 356.1 / 267 | 344.6 / 259.5 | 345.6 / 264 | 742.2 / 643.5 |
| 2 | One word, 4095 | 329.1 / 251 | 340.7 / 256.5 | 329.9 / 254 | 732.6 / 637 |
| 1 | One word, 4096 | 353.1 / 264 | 341.5 / 260 | 346.5 / 263 | 740.0 / 640.5 |
| 2 | One word, 4096 | 334.0 / 252 | 340.5 / 259 | 334.7 / 256 | 741.2 / 638 |
| 1 | One word, 8192 | 370.0 / 282 | 355.5 / 272 | 366.6 / 281 | 754.9 / 659 |
| 2 | One word, 8192 | 345.9 / 269.5 | 359.4 / 274 | 351.1 / 269 | 737.5 / 641 |
| 1 | Split, 4095 | 346.7 / 257 | 332.4 / 252.5 | 337.0 / 255 | 748.0 / 644 |
| 2 | Split, 4095 | 332.6 / 248 | 336.9 / 254 | 330.7 / 251 | 732.9 / 635 |
| 1 | Split, 4096 | 365.9 / 278 | 367.7 / 279 | 1041.4 / 915.5 | 738.3 / 640 |
| 2 | Split, 4096 | 357.9 / 271 | 356.3 / 272 | 1014.4 / 889.5 | 737.7 / 635 |
| 1 | Split, 8192 | 395.0 / 303 | 402.8 / 306 | 1055.0 / 935.5 | 760.6 / 652 |
| 2 | Split, 8192 | 381.6 / 295 | 380.4 / 295 | 1025.7 / 909.5 | 738.2 / 638.5 |
| 1 | `-ne 'x\c'` | 301.3 / 218.5 | 289.2 / 214 | 300.7 / 221.5 | 749.7 / 646 |
| 2 | `-ne 'x\c'` | 284.6 / 210 | 297.7 / 218 | 289.9 / 215 | 720.5 / 628.5 |
| 1 | 128 copies of `word` | 437.3 / 346 | 438.2 / 345.5 | 436.4 / 348 | 784.8 / 679 |
| 2 | 128 copies of `word` | 423.7 / 335 | 438.7 / 345 | 430.3 / 342 | 761.4 / 654 |
| 1 | `-- -n` | 1009.7 / 884.5 | 1002.4 / 879.5 | 1013.3 / 880 | 739.9 / 639 |
| 2 | `-- -n` | 969.2 / 853 | 975.2 / 852.5 | 970.7 / 857 | 734.2 / 637.5 |

The correctness fix cost 2.83–2.85× the previous wall time for split 4,096-byte calls and 2.67–2.69× for split 8,192-byte calls. Native plain moved by −4.8% and +1.0% against the primary baseline, while its duplicate moved by −6.0% and +3.2%. Disabled plain slowed by 0.2% and 2.4%, with its duplicate up 0.02% and 1.6%. These trials do not establish a stable short-call change. Double dash slowed by 0.4% and 0.2%. Single words, `-ne` and 128 words improved in trial 1 and slowed by 0.2–1.9% in trial 2.

Median RSS across 15 snapshots blocked on a full pipe rose from 244 to 1,424 KiB for split 4,096-byte output after handover. Direct GNU used 1,452 KiB. Native plain stayed at 232 KiB and one 4,096-byte word stayed at 244 KiB. Disabled plain went from 1,420 to 1,448 KiB after handover. These snapshots do not measure peak memory. The example grew from 205,008 to 205,072 bytes. GNU was 43,432 bytes. BusyBox was unavailable. Rebuild with `kit/build.sh ./echo example becho.main`. The shared kit is unchanged.

## Disabled calls

With `BLOOD_TOOLS_OFF=1`, the example now hands the original arguments to GNU echo immediately after collecting them. This skips option parsing and the operand size check. At `8a65e41` and in the new build, tracing `-enZ 'x\c'` showed one exec of the original before any write. The required second executable still costs time. The short call showed **no measurable speedup**.

In 120 alternating launches per case, disabled `-enZ 'x\c'` took 901.9 µs versus 676.1 µs for GNU. A single option containing 65,536 copies of `n` took 1,460.9 µs versus 864.1 µs for GNU. An equal-length group invalid at its first letter took 1,308.5 µs versus 786.2 µs. This suggested that a long scan might be measurable.

Two preliminary trials guarded the option loop with the disabled flag. Against the primary baseline, disabled short calls slowed by 1.2% and 1.1%, while the long group improved by 6.0% and 3.4%. In two shuffled 400-round checks with duplicate builds, short-call medians ranged from 940.0 to 944.9 µs for the baseline and 940.3 to 952.5 µs for the guarded loop. The immediate return below was smaller and avoids testing the flag in the loop.

The final comparison on December 29, 2026 rotated 11 cases and five executables on one Linux x86-64 core, reversing order in trial 2. Each trial used 20 warmup rounds and 352 measured rounds with fresh processes named `echo` writing to `/dev/null`. Cells give median wall time / child CPU time in µs. The duplicate was a byte-identical baseline copy. The long group and 512 separate `-n` options each preceded `end`. The 512 operands were copies of `x` after `-n`.

| Trial | Case | Baseline `8a65e41` | Duplicate | Guarded loop | Immediate return | GNU echo 9.7 |
|---|---|---:|---:|---:|---:|---:|
| 1 | Disabled `-enZ 'x\c'` | 967.8 / 845.5 | 966.1 / 846.5 | 961.5 / 851 | 967.6 / 847.5 | 727.7 / 620 |
| 2 | Disabled `-enZ 'x\c'` | 950.6 / 836 | 950.1 / 835 | 954.2 / 839 | 950.9 / 835.5 | 714.4 / 615 |
| 1 | Disabled `hello world` | 977.2 / 849 | 972.3 / 855.5 | 963.0 / 851.5 | 989.1 / 852 | 727.4 / 628 |
| 2 | Disabled `hello world` | 962.1 / 843 | 969.1 / 845 | 958.5 / 847.5 | 954.9 / 839.5 | 717.8 / 615 |
| 1 | Disabled long group | 1618.8 / 1409 | 1556.8 / 1374.5 | 1499.7 / 1322.5 | 1515.0 / 1339.5 | 941.1 / 794.5 |
| 2 | Disabled long group | 1506.6 / 1343 | 1511.2 / 1346 | 1503.9 / 1330.5 | 1474.2 / 1302 | 916.0 / 789.5 |
| 1 | Disabled 512 options | 1504.4 / 1307 | 1495.8 / 1303 | 1503.6 / 1300 | 1482.2 / 1301 | 877.4 / 739 |
| 2 | Disabled 512 options | 1441.7 / 1282.5 | 1463.9 / 1280 | 1429.5 / 1273.5 | 1435.3 / 1278 | 852.8 / 731.5 |
| 1 | Disabled 512 operands | 1472.4 / 1304 | 1485.2 / 1296 | 1470.6 / 1306 | 1468.6 / 1296.5 | 878.3 / 742.5 |
| 2 | Disabled 512 operands | 1452.2 / 1279 | 1432.7 / 1282 | 1450.6 / 1280 | 1468.9 / 1280 | 864.1 / 735 |
| 1 | `hello world` | 313.0 / 232 | 300.0 / 221 | 302.8 / 222 | 311.5 / 230 | 718.7 / 625.5 |
| 2 | `hello world` | 282.6 / 210 | 285.9 / 211 | 282.3 / 210 | 288.5 / 214 | 708.1 / 615 |
| 1 | `-enZ 'x\c'` | 294.0 / 216 | 290.9 / 214 | 301.2 / 219 | 296.0 / 216.5 | 716.5 / 628 |
| 2 | `-enZ 'x\c'` | 283.7 / 210 | 291.2 / 213 | 288.7 / 211.5 | 288.2 / 213 | 711.7 / 617.5 |
| 1 | `-e -n -E 'x\c'` | 293.3 / 216.5 | 296.5 / 217 | 298.3 / 219 | 296.7 / 218 | 715.6 / 623 |
| 2 | `-e -n -E 'x\c'` | 283.1 / 212 | 295.4 / 218 | 297.8 / 220 | 291.7 / 217 | 701.2 / 612 |
| 1 | `-- -n` | 984.2 / 862 | 980.8 / 855 | 976.1 / 854 | 978.3 / 858 | 728.3 / 626.5 |
| 2 | `-- -n` | 941.8 / 831.5 | 947.4 / 833 | 946.6 / 834.5 | 949.2 / 831.5 | 710.4 / 612 |
| 1 | Override `-enZ 'x\c'` | 990.7 / 862 | 980.4 / 853.5 | 974.4 / 854 | 987.6 / 860.5 | 729.2 / 626.5 |
| 2 | Override `-enZ 'x\c'` | 965.6 / 843 | 957.7 / 846.5 | 944.8 / 837 | 954.5 / 841.5 | 714.8 / 617 |
| 1 | POSIX `-enZ 'x\c'` | 969.9 / 858.5 | 989.7 / 861.5 | 967.7 / 851.5 | 973.1 / 853 | 731.2 / 626 |
| 2 | POSIX `-enZ 'x\c'` | 951.6 / 836.5 | 944.0 / 836 | 959.6 / 838 | 954.6 / 837 | 713.6 / 613 |

Against the primary baseline the long group improved by 6.4% and 2.2%. The 512 separate options improved by 1.5% and 0.4%. Native malformed groups slowed by 0.7% and 1.6%, native valid groups by 1.2% and 3.0%, and POSIX by 0.3% in both trials. Disabled plain calls slowed by 1.2% in trial 1. In trial 2 disabled 512 operands, native plain and double dash slowed by 1.1%, 2.1% and 0.8%. Duplicate baselines differed by up to 4.4%, so small differences are inconclusive.

For disabled `-enZ 'x\c'`, 15 blocked-write RSS snapshots measured GNU after handover. Medians were 1,440 and 1,432 KiB for the baselines, 1,448 KiB for immediate return and 1,432 KiB for direct GNU. They exclude the wrapper's earlier memory use. The example shrank from 205,392 to 205,008 bytes. The guarded loop was 205,328 bytes and GNU was 43,432 bytes. BusyBox was unavailable. Rebuild with `kit/build.sh ./echo example becho.main`. The shared kit is unchanged.

## Invalid short option groups

The example now treats a lone `-` or a malformed single-dash group as the first operand. Earlier valid groups still apply. For example, `-e -nEZ` keeps escape decoding and the newline. The invalid group counts toward the 4,096-byte operand budget even at the start of the call. At `8a65e41`, double-dash words encountered during option scanning, explicit originals for leading-dash calls, disabled and POSIX modes still handed over before writing.

At `71292e4`, 120 alternating launches of `-enZ 'x\c'` with the same invocation name (`echo`) took 1,003.7 µs at the median versus 731.6 µs for GNU echo 9.7. Tracing showed the baseline executing GNU echo. The new build wrote the nine bytes directly. All 128 combinations of three letters from `neEZ`, with and without a preceding `-e`, matched GNU with a second exec blocked.

Two trials on December 29, 2026 rotated nine cases and four binaries on one Linux x86-64 core, reversing order in trial 2. Each used 20 warmup rounds and 504 measured rounds with fresh processes named `echo` writing to `/dev/null`. Cells show median wall time / child CPU time in µs. The duplicate was a byte-identical baseline copy.

| Trial | Arguments | Baseline `71292e4` | Duplicate | Native operands | GNU echo 9.7 |
|---|---|---:|---:|---:|---:|
| 1 | `-enZ 'x\c'` | 988.6 / 858 | 975.7 / 854 | 303.8 / 222 | 733.2 / 630.5 |
| 2 | `-enZ 'x\c'` | 927.6 / 822.5 | 937.6 / 827 | 288.7 / 212 | 704.6 / 606.5 |
| 1 | `-e -nEZ 'a\x00b'` | 977.4 / 858 | 976.0 / 860 | 303.5 / 221 | 733.2 / 632 |
| 2 | `-e -nEZ 'a\x00b'` | 930.9 / 824 | 941.4 / 831 | 289.8 / 212 | 700.9 / 609 |
| 1 | `- -n end` | 979.6 / 858.5 | 977.8 / 859 | 302.3 / 223 | 736.7 / 633.5 |
| 2 | `- -n end` | 932.6 / 825 | 942.8 / 829 | 289.7 / 212 | 708.4 / 611 |
| 1 | `hello world` | 304.3 / 225 | 291.8 / 218 | 292.2 / 216 | 726.5 / 630.5 |
| 2 | `hello world` | 278.2 / 208 | 285.5 / 210 | 280.2 / 207 | 702.2 / 613 |
| 1 | `-ne 'x\c'` | 294.9 / 216.5 | 290.1 / 216 | 293.8 / 215 | 733.7 / 634.5 |
| 2 | `-ne 'x\c'` | 280.2 / 208 | 287.4 / 212 | 281.3 / 208 | 707.7 / 608.5 |
| 1 | `-e -n 'x\c'` | 305.9 / 224 | 289.8 / 217 | 295.8 / 220 | 735.8 / 636 |
| 2 | `-e -n 'x\c'` | 281.4 / 207.5 | 288.8 / 211 | 277.1 / 206 | 701.9 / 612 |
| 1 | `-e -n -E 'x\c'` | 303.3 / 220 | 292.0 / 217 | 293.4 / 216 | 732.4 / 635 |
| 2 | `-e -n -E 'x\c'` | 281.6 / 210 | 293.0 / 216 | 282.8 / 211 | 699.1 / 607 |
| 1 | Disabled `-enZ 'x\c'` | 977.0 / 858 | 969.5 / 854 | 987.6 / 862 | 726.0 / 627 |
| 2 | Disabled `-enZ 'x\c'` | 939.4 / 828 | 944.3 / 835 | 943.2 / 827 | 701.4 / 606 |
| 1 | `-- -n` | 986.4 / 863.5 | 976.9 / 858 | 988.2 / 864.5 | 727.1 / 625 |
| 2 | `-- -n` | 939.3 / 825.5 | 931.3 / 826 | 937.2 / 826 | 702.4 / 608 |

Disabled calls slowed by 1.1% and 0.4% against the primary baseline. The double dash slowed by 0.2% in trial 1. Plain, combined and three-option calls slowed by 0.7%, 0.4% and 0.4% in trial 2. These last four controls improved in the other trial. Identical baselines differed by up to 5.3%. Disabled and double-dash calls still cost more than direct GNU.

For `-enZ 'x\c'`, median RSS across 15 snapshots blocked on a full pipe was 232 KiB, versus 1,452 and 1,448 KiB after handover for the two baseline copies and 1,444 KiB for GNU. These snapshots do not measure peaks. The example grew from 205,328 to 205,392 bytes. GNU was 43,432 bytes. BusyBox was unavailable. Rebuild with `kit/build.sh ./echo example becho.main`. The shared kit is unchanged.

## Repeated and grouped options

The example scans leading groups of `n`, `e` and `E`. Any `n` suppresses the newline and the last `e` or `E` controls decoding. The first ordinary operand ends the scan. At `71292e4`, malformed groups, long options and option calls exceeding the 4,096-byte operand budget still handed over before writing. All 120 valid groups of one through four letters matched GNU echo 9.7 with a second exec blocked.

At `2e15ded`, 120 alternating launches of `-e -n -E 'x\c'` took 897.7 µs at the median versus 675.7 µs for GNU. Tracing showed a second exec into GNU. The new build wrote the three literal bytes directly.

Two trials on December 29, 2026 rotated nine cases and four binaries on one Linux x86-64 core, reversing order in trial 2. Each used 20 warmup rounds and 504 measured rounds with fresh processes writing to `/dev/null`. Cells show median wall time / child CPU time in µs. The duplicate was a byte-identical baseline copy.

| Trial | Arguments | Baseline `2e15ded` | Duplicate | Group scan | GNU echo 9.7 |
|---|---|---:|---:|---:|---:|
| 1 | `-e -n -E 'x\c'` | 933.3 / 824 | 928.5 / 820 | 289.5 / 213 | 697.7 / 601 |
| 2 | `-e -n -E 'x\c'` | 944.9 / 835 | 958.0 / 841 | 295.9 / 216 | 721.5 / 620 |
| 1 | `-EneE -ee 'a\tb'` | 928.1 / 819 | 924.5 / 817.5 | 290.6 / 213 | 699.2 / 606 |
| 2 | `-EneE -ee 'a\tb'` | 946.0 / 837 | 973.1 / 850 | 296.5 / 215 | 711.3 / 617 |
| 1 | `hello world` | 292.8 / 216 | 279.5 / 208 | 284.1 / 209 | 696.6 / 604 |
| 2 | `hello world` | 286.8 / 210 | 291.7 / 215.5 | 284.4 / 209 | 708.2 / 616 |
| 1 | `-ne 'x\c'` | 289.5 / 211 | 281.2 / 208 | 283.8 / 208 | 696.3 / 604 |
| 2 | `-ne 'x\c'` | 282.6 / 211 | 292.7 / 216 | 286.9 / 211 | 713.6 / 619 |
| 1 | `-en a '' '\x00' end` | 289.2 / 211.5 | 283.7 / 208.5 | 284.2 / 208.5 | 698.3 / 605 |
| 2 | `-en a '' '\x00' end` | 288.6 / 214 | 299.2 / 221 | 294.1 / 216 | 715.7 / 616.5 |
| 1 | Disabled `-e -n -E 'x\c'` | 945.4 / 828.5 | 939.7 / 826 | 933.2 / 824 | 709.2 / 607.5 |
| 2 | Disabled `-e -n -E 'x\c'` | 954.9 / 840 | 961.1 / 842 | 952.1 / 838 | 709.6 / 615 |
| 1 | `-e -n 'x\c'` | 289.7 / 215 | 283.0 / 208 | 282.3 / 209 | 694.7 / 604 |
| 2 | `-e -n 'x\c'` | 282.9 / 210.5 | 295.2 / 216 | 286.1 / 211 | 710.0 / 616 |
| 1 | `-n -e 'x\c'` | 288.9 / 213 | 279.4 / 208 | 280.1 / 207 | 705.3 / 608 |
| 2 | `-n -e 'x\c'` | 287.8 / 214 | 301.6 / 223 | 287.2 / 213 | 708.8 / 613 |
| 1 | `-enZ 'x\c'` | 944.1 / 832 | 940.6 / 825 | 947.2 / 833 | 700.1 / 603 |
| 2 | `-enZ 'x\c'` | 952.2 / 838 | 954.6 / 837 | 957.7 / 843.5 | 712.7 / 617 |

Malformed groups slowed by 0.3% and 0.6% against the primary baseline. In trial 2, `-ne`, `-en` and `-e -n` slowed by 1.5%, 1.9% and 1.1% respectively. All three improved in trial 1. Identical baselines differed by up to 4.8%. Disabled and malformed calls still cost more than direct GNU.

For `-e -n -E 'x\c'`, median RSS across 15 snapshots blocked on a full pipe was 232 KiB, versus 1,448 and 1,468 KiB after handover for the baseline copies and 1,448 KiB for direct GNU. These snapshots do not measure peaks. The example shrank from 205,968 to 205,328 bytes. GNU was 43,432 bytes. BusyBox was unavailable. Rebuild with `kit/build.sh ./echo example becho.main`. The shared kit is unchanged.

## Separate `-e -n` and `-n -e`

At `2e15ded`, the example handled one standalone `-e` and one standalone `-n` in either order within the short input budget. An additional leading option still handed over before writing. At `c9e604d`, 120 alternating launches per order with `'x\c'` took 960.0 and 949.5 µs at the median versus 715.5 and 710.0 µs for GNU echo 9.7. Tracing showed a second exec in both orders. Both new paths wrote one byte directly and passed with a second exec blocked.

Two trials on December 29, 2026 rotated eight cases and four binaries on one Linux x86-64 core, reversing order in trial 2. Each used 20 warmup rounds and 512 measured rounds with fresh processes writing to `/dev/null`. Each cell gives median wall time / child CPU time in µs. The duplicate was a byte-identical copy of the baseline.

| Trial | Arguments | Baseline `c9e604d` | Duplicate | Native separate options | GNU echo 9.7 |
|---|---|---:|---:|---:|---:|
| 1 | `-e -n 'x\c'` | 943.4 / 826.5 | 936.1 / 821 | 290.3 / 211 | 703.9 / 607.5 |
| 2 | `-e -n 'x\c'` | 924.8 / 819.5 | 935.4 / 818.5 | 284.9 / 209 | 693.5 / 601 |
| 1 | `-n -e 'x\c'` | 931.3 / 823 | 927.6 / 819 | 290.0 / 213 | 699.6 / 604 |
| 2 | `-n -e 'x\c'` | 933.1 / 822 | 931.9 / 828.5 | 284.2 / 209 | 689.0 / 601.5 |
| 1 | `hello world` | 293.8 / 213 | 280.7 / 208 | 280.2 / 207 | 694.8 / 604 |
| 2 | `hello world` | 273.7 / 202 | 278.3 / 205 | 274.6 / 203 | 694.5 / 605 |
| 1 | `-ne 'x\c'` | 286.8 / 210 | 278.1 / 204 | 281.9 / 207.5 | 696.1 / 607 |
| 2 | `-ne 'x\c'` | 275.7 / 204 | 279.9 / 207 | 275.6 / 205.5 | 692.2 / 605 |
| 1 | `-en a '' '\x00' end` | 284.5 / 209 | 283.4 / 208 | 280.5 / 209 | 696.7 / 605 |
| 2 | `-en a '' '\x00' end` | 281.6 / 208 | 292.2 / 215 | 283.8 / 211 | 695.1 / 597 |
| 1 | Disabled `-e -n 'x\c'` | 952.2 / 833 | 936.5 / 825 | 938.2 / 825 | 700.9 / 604 |
| 2 | Disabled `-e -n 'x\c'` | 936.6 / 819 | 930.3 / 817 | 923.4 / 812 | 700.0 / 600 |
| 1 | `-e -n -E 'x\c'` | 932.1 / 822 | 931.5 / 823.5 | 932.5 / 822.5 | 701.2 / 605 |
| 2 | `-e -n -E 'x\c'` | 933.9 / 823 | 932.0 / 821 | 931.2 / 817.5 | 692.9 / 602.5 |
| 1 | `-e 'a\tb'` | 291.2 / 215 | 284.0 / 208 | 285.3 / 210.5 | 691.9 / 604.5 |
| 2 | `-e 'a\tb'` | 276.4 / 206 | 287.2 / 211 | 279.9 / 208 | 690.5 / 601 |

Compared with the primary baseline, the extra option slowed by 0.04% in trial 1. Plain, `-en` and tab slowed by 0.3%, 0.8% and 1.3% in trial 2. Each improved in the other trial. The identical baseline copies differed by up to 4.5%. Disabled and extra-option calls still cost more than direct GNU.

For `-e -n 'x\c'`, median RSS across 15 snapshots blocked on a full pipe was 232 KiB, versus 1,444 KiB after handover for both baseline copies and 1,448 KiB for GNU. These snapshots do not measure peak memory. The example grew from 205,648 to 205,968 bytes. GNU was 43,432 bytes. BusyBox was unavailable. Rebuild with `kit/build.sh ./echo example becho.main`. The shared kit is unchanged.

## Combined `-ne` and `-en`

The short echo example decodes escapes without a final newline for either combined option. Only `\c` stops later words. At `c9e604d`, separate options such as `-e -n`, another leading option, and calls exceeding the existing 4,096-byte budget still handed over before writing. The budget includes separators and one reserved byte. Rebuild with `kit/build.sh ./echo example becho.main`. The shared kit is unchanged.

At `d7206bd`, 120 alternating launches of `-ne 'x\c'` took 915.9 µs at the median versus 697.5 µs for GNU echo 9.7. Tracing showed a second exec into GNU. The new binary wrote one byte directly. Both option orders also passed with a second exec blocked.

Two trials on December 29, 2026 rotated all cases and binaries on one Linux x86-64 core, reversing order in trial 2. Each used 20 warmup rounds and 512 measured rounds with fresh processes writing to `/dev/null`. Each cell gives median wall time / child CPU time in µs. The duplicate was a byte-identical copy of the baseline.

| Trial | Arguments | Baseline `d7206bd` | Duplicate | Native combined | GNU echo 9.7 |
|---|---|---:|---:|---:|---:|
| 1 | `-ne 'x\c'` | 947.4 / 825 | 928.4 / 821 | 286.5 / 211 | 692.2 / 602 |
| 2 | `-ne 'x\c'` | 950.4 / 829.5 | 944.7 / 827.5 | 290.7 / 212 | 705.7 / 610 |
| 1 | `-en a '' '\x00' end` | 932.6 / 819 | 935.7 / 825.5 | 290.4 / 213 | 703.0 / 606 |
| 2 | `-en a '' '\x00' end` | 951.5 / 830 | 968.9 / 843 | 290.4 / 212 | 711.1 / 614 |
| 1 | `hello world` | 289.9 / 213 | 278.8 / 208 | 284.8 / 210 | 690.1 / 606 |
| 2 | `hello world` | 277.6 / 205 | 288.6 / 209 | 282.3 / 206.5 | 708.1 / 612 |
| 1 | `-e 'a\tb'` | 286.0 / 209 | 282.7 / 209 | 282.5 / 208 | 698.0 / 609 |
| 2 | `-e 'a\tb'` | 277.9 / 206 | 288.3 / 212 | 282.1 / 208 | 707.1 / 610 |
| 1 | `-e '\q\c' end` | 290.9 / 213.5 | 279.6 / 207 | 281.6 / 210 | 696.2 / 606 |
| 2 | `-e '\q\c' end` | 282.8 / 209 | 291.9 / 214.5 | 286.0 / 211.5 | 708.0 / 608 |
| 1 | Disabled `-e 'a\101\c'` | 947.9 / 838.5 | 933.6 / 825 | 947.3 / 828 | 699.5 / 607.5 |
| 2 | Disabled `-e 'a\101\c'` | 936.8 / 825 | 952.7 / 833 | 947.7 / 826 | 705.8 / 613 |
| 1 | `-e 'a\101\c'` | 290.4 / 214.5 | 281.9 / 210 | 285.2 / 211 | 698.3 / 608 |
| 2 | `-e 'a\101\c'` | 281.7 / 208 | 295.1 / 217 | 282.2 / 209 | 710.1 / 609 |
| 1 | `-e -n 'x\c'` | 939.9 / 827.5 | 933.7 / 828 | 938.8 / 829 | 703.3 / 607 |
| 2 | `-e -n 'x\c'` | 948.5 / 829 | 939.0 / 824.5 | 952.6 / 830 | 703.9 / 608 |

All six controls improved in wall time against the primary baseline in trial 1. In trial 2 plain, tab, stop, disabled, octal and separate options slowed by 1.7%, 1.5%, 1.1%, 1.2%, 0.2% and 0.4% respectively. The identical baselines differed by up to 4.8%. Disabled and separate options still cost more than direct GNU.

For `-ne 'x\c'`, median RSS across 15 snapshots blocked on a full pipe was 232 KiB, versus 1,440 and 1,448 KiB after handover for the baseline copies and 1,476 KiB for GNU. These snapshots exclude earlier peaks. The example grew from 205,520 to 205,648 bytes. GNU was 43,432 bytes. BusyBox was unavailable.

## Octal escapes with `-e`

The short echo example now consumes up to three octal digits after an optional leading zero and emits the low byte. A lone `\0` emits NUL. With a second exec blocked, all 512 three-digit values with and without the leading zero matched GNU echo 9.7. Tracing `-e 'a\101\c'` showed one native write of `aA`. At `83d9534` the example executed GNU echo before writing.

On December 29, 2026, 120 alternating launches reproduced the loss at 968.7 µs versus 717.0 µs for GNU. Two subsequent trials rotated eight cases and four executables on one Linux x86-64 core, reversing order in the second trial. Each used 20 warmup rounds and 512 measured rounds with fresh processes writing to `/dev/null`. The duplicate was a byte-identical copy of the baseline. Each cell gives median wall time / child CPU time in µs.

| Trial | Arguments | Baseline `83d9534` | Duplicate | Native octal | GNU echo 9.7 |
|---|---|---:|---:|---:|---:|
| 1 | `-e 'a\101\c'` | 1007.2 / 885 | 995.0 / 884 | 310.7 / 230 | 744.8 / 642 |
| 2 | `-e 'a\101\c'` | 971.2 / 856 | 967.6 / 857.5 | 303.3 / 222 | 709.8 / 619 |
| 1 | `-e '\0\0777'` | 1005.0 / 881 | 1005.8 / 879.5 | 308.6 / 228 | 747.5 / 645 |
| 2 | `-e '\0\0777'` | 969.7 / 856 | 981.7 / 866 | 300.2 / 220 | 720.1 / 627 |
| 1 | `hello world` | 310.7 / 226 | 296.5 / 219.5 | 298.3 / 222 | 738.1 / 647 |
| 2 | `hello world` | 282.1 / 209.5 | 296.8 / 217 | 292.1 / 218 | 716.9 / 626.5 |
| 1 | `-e 'a\tb'` | 303.9 / 223 | 300.5 / 221 | 297.1 / 219.5 | 747.4 / 646.5 |
| 2 | `-e 'a\tb'` | 287.6 / 214 | 297.6 / 219 | 290.8 / 215 | 715.4 / 623 |
| 1 | `-e '\q\c' end` | 301.7 / 222 | 297.0 / 218.5 | 303.3 / 224 | 741.2 / 646.5 |
| 2 | `-e '\q\c' end` | 293.6 / 218 | 300.2 / 223 | 296.8 / 220 | 719.7 / 623 |
| 1 | Disabled `-e 'a\101\c'` | 1010.1 / 889 | 1021.2 / 885.5 | 1028.7 / 892 | 743.7 / 642 |
| 2 | Disabled `-e 'a\101\c'` | 967.9 / 850 | 963.2 / 851.5 | 970.6 / 853 | 721.9 / 626 |
| 1 | `-e 'a\x41\c'` | 312.5 / 231 | 299.8 / 223 | 306.7 / 227 | 744.2 / 642.5 |
| 2 | `-e 'a\x41\c'` | 291.2 / 216 | 302.9 / 224 | 296.8 / 220 | 719.6 / 621 |
| 1 | `-ne 'x\c'` | 1002.6 / 882 | 1008.1 / 879.5 | 1005.6 / 878 | 743.5 / 641 |
| 2 | `-ne 'x\c'` | 965.6 / 850 | 963.3 / 846 | 962.1 / 848 | 719.0 / 623 |

Compared with the primary baseline, disabled calls slowed by 1.8% and 0.3%, and the stop control by 0.5% and 1.1%. Mixed flags slowed by 0.3% in trial 1. Plain, tab and hex slowed by 3.5%, 1.1% and 1.9% in trial 2. These last four controls improved in the other trial. The identical baselines differed by up to 5.2%. Disabled and mixed calls still execute the original and cost more than direct GNU.

For `-e 'a\101\c'`, median RSS across 15 snapshots while blocked on a full pipe was 228 KiB, versus 1,468 and 1,448 KiB after handover for the two baseline copies and 1,440 KiB for direct GNU. These are snapshots, not peaks. The example shrank from 205,712 to 205,520 bytes. GNU was 43,432 bytes. BusyBox was unavailable. Rebuild with `kit/build.sh ./echo example becho.main`. The shared kit is unchanged.

## Hexadecimal escapes with `-e`

The short echo example consumes one or two hex digits after `\x` within the same operand. With no digits it preserves both characters. At `83d9534`, octal before a stop still handed over the whole call before writing. For `-e 'a\x41\c'`, the baseline executed GNU echo. The new build wrote `aA` directly in one write.

Median wall time in microseconds on December 29, 2026. Two runs on one Linux x86-64 core rotated all cases and binaries, reversing the order in the second run. Each had 20 warmup and 504 measured rounds with fresh processes writing to `/dev/null`.

| Arguments | Baseline `b48ec8e` | Native hex | GNU echo 9.7 |
|---|---:|---:|---:|
| `-e 'a\x41\c'` | 922.1 / 932.5 | 292.3 / 288.7 | 696.7 / 690.1 |
| `-e '\x00\xff'` | 928.2 / 928.2 | 292.9 / 281.3 | 686.5 / 687.2 |
| `hello world` | 288.3 / 279.4 | 282.9 / 288.2 | 690.3 / 690.2 |
| `-e 'a\tb'` | 286.7 / 278.6 | 283.4 / 284.4 | 694.2 / 685.9 |
| `-e '\q\c' end` | 283.2 / 287.9 | 281.9 / 288.5 | 693.1 / 693.4 |
| Disabled `-e 'a\x41\c'` | 942.0 / 929.9 | 938.9 / 932.2 | 691.5 / 695.6 |
| `-e 'a\101\c'` | 932.9 / 927.5 | 935.1 / 931.0 | 695.1 / 700.0 |
| `-ne 'x\c'` | 935.2 / 921.2 | 926.4 / 928.9 | 693.5 / 695.7 |

For `-e 'a\x41\c'`, median child CPU time fell from 817.5 / 823 µs to 214 / 214 µs. GNU used 603 / 603 µs. Median RSS across 15 snapshots blocked on a full pipe fell from 1,464 KiB after handover to 232 KiB. GNU used 1,444 KiB directly. These snapshots do not measure peak memory. Binary size grew from 205,200 to 205,712 bytes.

Octal handover slowed by 0.2–0.4%. Plain, tab, stop, disabled and mixed flags improved in the first run and slowed by 3.1%, 2.1%, 0.2%, 0.2% and 0.8% respectively in the second. Disabled, octal and mixed flags still cost more than direct GNU. BusyBox was unavailable. Rebuild the example with `kit/build.sh ./echo example becho.main`. The shared kit is unchanged.

## Stop output with `\c`

In short calls with a single leading `-e`, the example stops at `\c` and writes the decoded prefix without a newline. It keeps the space before a stopped operand. At `b48ec8e`, numeric escapes before the stop still required GNU echo. Those after it were ignored. The 4,096-byte input budget still counts all operands, separators and the potential newline.

For `-e '\q\c' end`, tracing showed a second exec into GNU echo at `6bdb535`. The new build wrote two bytes itself. Median wall times below are in microseconds from two interleaved 504-round runs on December 29, 2026, using the method in the next section.

| Arguments | Baseline `6bdb535` | Native stop | GNU echo 9.7 |
|---|---:|---:|---:|
| `-e '\q\c' end` | 916.8 / 931.7 | 279.7 / 285.4 | 683.9 / 690.0 |
| `-e '\c'` | 907.1 / 926.7 | 282.5 / 285.3 | 678.0 / 681.8 |
| `hello world` | 279.6 / 276.4 | 271.7 / 284.9 | 680.5 / 689.7 |
| `-e 'a\tb'` | 279.1 / 281.7 | 278.1 / 281.6 | 682.0 / 691.4 |
| `-e 'a\qb'` | 276.2 / 281.3 | 270.2 / 291.3 | 681.9 / 690.4 |
| Disabled `-e '\q\c' end` | 920.0 / 930.2 | 915.0 / 933.4 | 689.8 / 697.0 |
| `-e 'a\x41\c'` | 914.9 / 929.4 | 918.8 / 936.4 | 680.9 / 698.2 |
| `-ne 'x\c'` | 908.2 / 930.1 | 907.5 / 933.5 | 687.1 / 695.9 |

For `-e '\q\c' end`, median child CPU time fell from 811 / 820 µs to 206 / 209 µs. GNU used 592 / 598 µs. Median RSS across 15 snapshots while blocked writing to a full pipe fell from 1,440 KiB after handover to 228 KiB. Direct GNU used 1,436 KiB. These snapshots exclude earlier peaks. Both example binaries were 205,200 bytes.

Numeric handover slowed by 0.4–0.8%. Plain, unknown, disabled and mixed-flag controls improved in the first run and slowed by 3.1%, 3.6%, 0.3% and 0.4% respectively in the second. Disabled, numeric and mixed-flag calls still cost more than direct GNU. BusyBox was unavailable. Only the example changed.

## Unknown escapes and trailing backslashes

GNU echo 9.7 preserves unknown escapes and a backslash at the end of an operand. The short `-e` path now does the same. On `f4aae34`, both cases looked up the original and executed `/usr/bin/echo`. The new trace showed one write and no second exec. At `6bdb535`, octal, hex and `\c` still handed over the original arguments before any write, even after a decoded tab and an unknown escape.

Median wall time in microseconds on December 29, 2026. Each run rotated the three executables and eight cases together on one Linux x86-64 core, with 20 warmup rounds and 504 measured rounds. The second run reversed the order within each round. Each sample started a fresh process with output to `/dev/null`.

| Arguments | Baseline `f4aae34` | Native literals | GNU echo 9.7 |
|---|---:|---:|---:|
| `-e 'a\qb'` | 948.1 / 961.1 | 292.8 / 288.3 | 698.3 / 721.9 |
| `-e 'last\'` | 935.2 / 960.1 | 293.5 / 285.0 | 694.8 / 713.9 |
| `hello world` | 290.9 / 287.1 | 283.5 / 290.0 | 696.6 / 715.1 |
| `-e 'a\tb'` | 287.0 / 285.8 | 280.4 / 290.5 | 698.5 / 726.0 |
| Disabled `-e 'a\qb'` | 946.9 / 969.6 | 953.7 / 964.8 | 699.1 / 727.9 |
| `-e 'a\x41b'` | 937.5 / 969.2 | 946.2 / 968.9 | 702.2 / 723.2 |
| `-e '\q\c' end` | 937.1 / 962.6 | 944.9 / 970.0 | 705.4 / 725.9 |
| `-e` and one 8,192-byte word | 995.5 / 1,021.1 | 997.9 / 1,025.4 | 726.9 / 753.9 |

For `a\qb`, median child CPU time fell from 828 / 842 µs to 215 / 214 µs. GNU used 608 / 617 µs. Median RSS across 15 snapshots while blocked on a full pipe fell from 1,432 KiB after handover to 232 KiB. GNU used 1,448 KiB directly. The snapshots do not measure peak memory.

The binary grew from 204,240 to 205,200 bytes. The `\c` control slowed by about 0.8% and oversized calls by 0.2–0.4%. Plain, tab, disabled and hex cases moved in both directions. Only the example changed. Rebuild it with `kit/build.sh ./echo example becho.main` to pick up the change.

## Named escapes with `-e`

The echo example decodes `\a`, `\b`, `\e`, `\f`, `\n`, `\r`, `\t`, `\v` and `\\` in short calls with a single leading `-e`. It buffers the result until all operands are covered. At `f4aae34`, traces showed one native write for the tab case and no writes before handover for numeric or unknown escapes, a trailing backslash and `\c`.

Median wall time in microseconds for two interleaved runs on December 29, 2026, using the same host, build settings and 504-round method as the literal study below.

| Arguments | Baseline `a6f438c` | Named escapes | GNU echo 9.7 |
|---|---:|---:|---:|
| `-e 'a\tb'` | 930 / 945 | 291 / 291 | 694 / 704 |
| `hello world` | 291 / 285 | 284 / 289 | 692 / 694 |
| `-n hello` | 286 / 285 | 284 / 288 | 691 / 692 |
| `-e hello` | 290 / 287 | 283 / 294 | 690 / 697 |
| Disabled `-e 'a\tb'` | 936 / 942 | 943 / 943 | 699 / 696 |
| `-e 'a\qb'` | 927 / 933 | 932 / 944 | 701 / 702 |
| `-e` and 128 copies of `'word\n'` | 1,099 / 1,097 | 446 / 441 | 730 / 737 |
| `-e` and one 8,192-byte word | 991 / 985 | 1,010 / 1,001 | 727 / 731 |

For the tab case, median child CPU time fell from 821 / 832 µs to 214 / 214 µs. GNU used 603 / 606 µs. Median RSS at the blocked write was 228 KiB, compared with 1,464 KiB after the baseline executed GNU echo and 1,444 KiB for GNU directly. These are snapshots, not peaks. The binary grew from 202,768 to 204,240 bytes.

Oversized calls slowed by 1.7–1.9%. Disabled and unknown-escape calls slowed by up to 1.2%. Plain, `-n` and literal `-e` results moved in both directions. BusyBox was unavailable. These results apply only to the example.

## Literal operands with `-e`

Revision `a6f438c` introduced direct writes for short literal `-e` calls. A trace of `-e hello` showed one write and no second exec. That revision handed over before writing for backslashes, another leading option, explicit originals, disabled or POSIX mode, closed streams and payloads of 4,096 bytes or more.

Median wall time in microseconds for two interleaved runs on December 28, 2026. Each run used 20 warmups and 504 rounds per case, reversing the rotation direction for the second run. The machine and full LTO build settings match the newline suppression study below. The harness used Python `os.posix_spawn` and `os.wait4`, with `echo` as the process name.

| Arguments | Baseline `847d7a9` | Literal operands | GNU echo 9.7 |
|---|---:|---:|---:|
| `-e hello` | 969 / 983 | 296 / 295 | 712 / 723 |
| `hello world` | 294 / 294 | 287 / 303 | 707 / 724 |
| `-n hello` | 290 / 297 | 288 / 302 | 719 / 727 |
| Disabled `-e hello` | 963 / 964 | 971 / 971 | 713 / 729 |
| `-e 'a\tb'` | 964 / 980 | 956 / 961 | 719 / 733 |
| `-e` and 128 copies of `word` | 1,137 / 1,139 | 454 / 452 | 760 / 761 |
| `-e` and one 8,192-byte word | 1,020 / 1,041 | 1,027 / 1,043 | 748 / 758 |

For `-e hello`, median child CPU time (user plus system) fell from 836 / 850 µs to 215 / 216 µs. GNU used 617 / 624 µs. Median resident memory while blocked writing to a full pipe was 232 KiB for the new example, 1,460 KiB for the baseline after it executed GNU echo and 1,448 KiB for direct GNU echo. These are 15 snapshots per binary from Linux `smaps_rollup`, not process lifetime peaks.

The binary grew from 202,192 to 202,768 bytes. Disabled and 8,192-byte calls slowed by less than 1% in both runs. Plain and `-n` results moved in both directions. BusyBox was unavailable.

## Shared fallback argument handling

The shared `Original.run` now packs argument bytes into one buffer for `execv`. On Linux, `strace` counted 2 calls to `mprotect` before the second exec for both `-e hello` and `-e` followed by 128 copies of `word`. The baseline made 5 and 132 calls respectively. Both builds still locate the original and start it in the same process.

Median microseconds per process in two 1,000-round runs, with the second run reversing the rotation direction. The baseline was `59d1eba` (200,656 bytes). The new binary was 202,192 bytes. Both used the example, host, compiler and spawn method described below, with 20 warmups per case and `echo` as the process name.

| Arguments | Baseline | Packed arguments | GNU echo 9.7 |
|---|---:|---:|---:|
| `-e hello` | 933 / 924 | 919 / 902 | 685 / 677 |
| `hello world` with `BLOOD_TOOLS_OFF=1` | 924 / 923 | 909 / 912 | 680 / 678 |
| `-e` and 128 words | 1,770 / 1,773 | 1,076 / 1,053 | 722 / 713 |
| Native `hello world` | 283 / 275 | 276 / 281 | 675 / 685 |

The largest gain was on long argument lists. Short handovers still took about 230 µs longer than invoking GNU echo directly. The native control moved in both directions. The tests covered empty and non-UTF-8 arguments, overrides, closed streams, self-reference, missing originals and the baseline CPU gate. No second consumer was measured.

## Native newline suppression

On December 28, 2026, the example handled `echo -n hello` in about 290 µs at the median in two runs. The previous build took 949–963 µs. A trace showed that the new build checked the three standard descriptors and wrote the result directly. The previous build looked up the original and executed GNU echo.

Each cell gives the median in microseconds for run 1 / run 2. Each run interleaved all twelve cases for 1,500 rounds after 30 warmups per case. The second run reversed the order of the three binaries within each group.

| Arguments | Previous | Native `-n` build | GNU echo 9.7 |
|---|---:|---:|---:|
| `-n hello` | 949 / 963 | 290 / 290 | 697 / 705 |
| `hello world` | 286 / 284 | 280 / 287 | 693 / 708 |
| `-e hello` | 948 / 956 | 955 / 963 | 698 / 695 |
| `hello world` with `BLOOD_TOOLS_OFF=1` | 956 / 960 | 947 / 961 | 699 / 708 |

For `-n hello`, the new build's interquartile ranges were 275–316 and 273–329 µs, compared with 911–1,047 and 903–1,104 µs before. Plain and disabled calls moved in both directions. The `-e` median rose about 0.8% in both runs. Both fallback cases still pay for a second executable. BusyBox was unavailable on this host.

Both builds used `BLOOD_TOOLCHAIN=local kit/build.sh ./echo example becho.main` with Blood 0.0.23, clang 19.1.7, full LTO and static musl. The baseline was `5d81f1f` (199,824 bytes). The new build changed only the example source (Git blob `aec98262e64468af1822ab1825346e7fc98f9e3a`, binary 200,656 bytes). The runs used CPU 11 of an AMD EPYC 7B13 on Debian 13, nice 15, Python 3.13, the rotating spawn/wait method below, `LC_ALL=C` and `PATH=/usr/bin:/bin`. Output, stderr and status matched GNU echo before timing.

The example consumes consecutive leading `-n` words. It hands over before writing if another option might follow, output reaches 4,096 bytes, an original is configured, or the usual environment and descriptor checks require fallback. The size guard preserves GNU echo's write-error behavior on a full device. Rebuild the example to pick up this change. It does not change other tools that vendor the kit.

## Echo benchmark published December 26, 2026

[Commit `612553b`](https://github.com/maria-rcks/bkit/commit/612553bc90e7565343043e547c6d10d189a02dc2) published these results. The report does not identify the exact source revision tested. The [Linux startup fallback](https://github.com/maria-rcks/bkit/commit/e4944b5a90c898bfb10b28adb52fc2d95405598f) and [original lookup](https://github.com/maria-rcks/bkit/commit/e385a52cc9de40c686ee2f50ce86794ab7e58d8b) changed afterward. These measurements do not describe current `main`.

Median wall-clock time per call of the `example` `echo` tool and available equivalents on a Linux x86-64 virtual machine, in microseconds. Lower is better.

### Plain call (`echo hello world`)

| Tool | Median (µs) | IQR (µs) | vs GNU `echo` | Binary |
|---|---:|---:|---:|---|
| `bkit` (`kit/build.sh`) | 182 | 166–202 | 2.4× faster | 183 KB, static musl |
| `bkit` (`KEEP_CACHE=1`) | 229 | 212–258 | 1.9× faster | 183 KB, static musl |
| BusyBox `echo` (1.36.1) | 324 | 303–362 | 1.3× faster | 2.1 MB, static |
| GNU `echo` (coreutils 9.4) | 433 | 406–474 | 1.0× | 35 KB, dynamic glibc |
| Plain `blood build` | 472 | 446–525 | 1.1× slower | 170 KB, dynamic glibc |

### Handover and disabled calls (losses)

For both `-n` and `BLOOD_TOOLS_OFF=1`, the example started up and then ran `/usr/bin/echo` through `execv`. Both cases were slower than calling GNU `echo` or BusyBox `echo` directly.

| Case | Tool | Median (µs) | IQR (µs) | vs GNU `echo` |
|---|---|---:|---:|---:|
| `echo -n hello` | BusyBox `echo` | 346 | 324–393 | 1.3× faster |
| `echo -n hello` | GNU `echo` | 439 | 414–478 | 1.0× |
| `echo -n hello` | `bkit` handover | 589 | 556–660 | 1.3× slower (loss) |
| `BLOOD_TOOLS_OFF=1 echo hello world` | `bkit` disabled | 587 | 550–667 | 1.4× slower (loss) |

### Method

- **Host:** Linux x86-64 VM (AMD EPYC, 4 vCPU, Ubuntu 24.04, kernel 7.0.0), pinned to one core with `taskset -c 0`.
- **Tools:** Blood `0.0.22`, Ubuntu clang `18.1.3`, GNU coreutils `9.4` (`/usr/bin/echo`), BusyBox `1.36.1` (`/usr/bin/busybox echo`).
- **Builds:** `example` (`becho.main`) built with `kit/build.sh` (static musl, full LTO, no block cache, no crash reporter, baseline Blood AVX2 startup gate), `KEEP_CACHE=1 kit/build.sh`, and plain `blood build`.
- **Verification:** Before timing, every candidate was checked for exit code `0`, empty `stderr`, and exact `stdout` bytes (`b"hello world\n"` for plain calls and `b"hello"` for `-n`). `strace -f -qq -e trace=execve` confirmed `0` `/usr/bin/echo` execs for `bkit` plain calls and `1` exec for both `-n` handover and `BLOOD_TOOLS_OFF=1`.
- **Timing:** Inline `uv run --no-project python` running 30 warmup calls per case followed by 1,500 interleaved single-call rounds with rotating case order (`os.posix_spawn` + `os.waitpid`, `stdout` and `stderr` redirected to `/dev/null`, timed with `time.perf_counter_ns()`). Table values are rounded medians and interquartile ranges (25th–75th percentile).
