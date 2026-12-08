<!--no-pdf-->
# CMSC 131 Lab 1 Starter

[![lab1-checks](https://github.com/WhiteLicorice/cmsc-131-lab1-starter/actions/workflows/test.yml/badge.svg)](https://github.com/WhiteLicorice/cmsc-131-lab1-starter/actions/workflows/test.yml)

Decode, encode, and checksum 20-byte IPv4 packet headers under a C driver.
The manual is the assignment. This file is the repository's own notes.

## Layout

```text
Makefile            platform preamble and build rules
driver.c            provided: argument parsing and file I/O
cdecl.h             provided: the calling-convention macros
decode.asm          yours
encode.asm          yours
checksum.asm        yours
run_tests.sh        provided: the correctness gate
contract_test.c     provided: the second pass, in C
contract_regs.asm   provided: register discipline checks for contract_test
tests/              provided: the header fixtures, their expected output,
                    and manifest.txt, the list both passes read
LICENSE             CC BY-NC-SA 4.0, inherited from the pcasm material
```

## What to Run

On Windows, run these commands in Git Bash, the shell from Block 1. In that
shell, `make` is your alias for `mingw32-make`. On Linux, use your terminal.

```bash
make
make check
```

`make` builds `renpkt` and `contract_test`. `make check` builds both, then
runs `./run_tests.sh`, which reports each test and exits nonzero when any
of them differ.

The gate has two passes. The first decodes every header listed in
`tests/manifest.txt` and compares the output with `tests/expected/`. The
second is `contract_test`. It decodes and re-encodes every header the
manifest marks valid. It checks a checksum vector that needs the carry
folded twice. It checks that all three routines keep `ebx`, `esi`, `edi`,
and `ebp`, and return with `esp` where the call left it. A program can pass
the first pass and fail the second. That failure is the usual encoder bug.

## Reading a First Run

The assembly files ship as stubs that assemble and link as-is, so the build
works before you write any code. Right now they do nothing useful, which
makes every check fail: `7 of 7 checks differ`. That red run is the correct
starting state for a starter. The badge stays red until you implement the
routines.

## Adding a Header

Put the header in `tests/NAME.bin`. Write the output `renpkt --decode`
must print for it in `tests/expected/NAME.out`. Then add one line to
`tests/manifest.txt`:

```text
NAME valid
```

Use `invalid` for a header with a wrong checksum. A valid header joins the
round trip in `contract_test` as well as the decode pass. The gate fails
and names the file when a `.bin` is not in the manifest, and when a listed
header has no expected file.

## The Driver's Argument Checks

`renpkt --encode` refuses a value its field cannot hold, and two values the
standard forbids. `--len` takes 20 through 65535, because the total length
counts the header. It defaults to 20. `--flags` takes 0 through 3, because
the top bit of the field is reserved and must be zero. `--df` sets 2 and
`--mf` sets 1. A refused option exits with status 2 and writes no file.

## Documentation

The three sections at the end of this file are yours. Complete Design Notes
and Subsystem Ownership before the Week 1 progress report. Complete Quirks
and Issues before the Week 3 progress report. Each section says what it
needs. Leave the rest of this file as it is.

## Fixtures

The provided files are fixtures. The grader compares your fork against the
starter. An edit to `driver.c`, `Makefile`, `run_tests.sh`,
`contract_test.c`, `contract_regs.asm`, or a provided `tests/` file appears
as a diff in the open. Your own headers and manifest lines are additions,
not edits.

---

## Design Notes

Complete this section before the Week 1 progress report. The syllabus asks
for problem analysis, a solution architecture, and an estimated timeline.
Keep each part short. Update it when the plan changes.

### Problem analysis

The tool reads a binary file holding a 20-byte IPv4 base header and must
pull thirteen fields out of it, several of which do not align to byte
boundaries. Byte 0 splits into two 4-bit fields (version, IHL); byte 1
splits into a 6-bit DSCP and a 2-bit ECN; bytes 6-7 hold a 3-bit flags
field above a 13-bit fragment offset that straddles the boundary between
the two bytes. Every 16-bit field is big-endian on the wire while the CPU
is little-endian, so multi-byte values are recombined byte by byte with
shifts and masks - a single 16-bit load would hand back the bytes
reversed. It writes the same layout back out from command-line values,
and computes the one's complement header checksum: the complemented 16-bit
sum of all ten words, with end-around carries folded until the sum fits,
treating the checksum field itself as zero while encoding. The hard field
is the fragment offset. No mask applied to one byte can extract or build
it; bytes 6 and 7 must be combined into one word first.

### Solution architecture

Three routines split the work, mirroring the three subsystems:

- `decode_header` (`decode.asm`): `esi` walks the header, `edi` the field
  struct. Nibble fields are shifted and masked from one loaded byte; 16-bit
  fields go through the `LOAD16` macro, which builds the value high byte
  first (it clobbers `edx`, which is caller-saved). The straddling word is
  built once and yields both flags (top 3 bits) and fragment offset
  (mask `0x1FFF`).
- `encode_header` (`encode.asm`): `esi` walks the struct, `edi` the header.
  Each field is masked to its width, shifted into position, and stored high
  byte first for the big-endian fields. Bytes 10-11 are written as zero
  before `_ip_checksum` runs over the finished header, and the returned
  `ax` is stored back into bytes 10-11.
- `ip_checksum` (`checksum.asm`): `esi` walks the header, `ecx` counts the
  remaining bytes, `ebx` holds the 32-bit accumulator so carries survive.
  The sum is folded until it fits 16 bits, complemented, and returned in
  `ax`. The answer is kept at `[ebp-2]` across `popa`, which would
  otherwise restore over `eax`.

The struct offsets come from the table in `driver.c`: `version` +0,
`ihl` +4, `dscp` +8, `ecn` +12, `total_length` +16, `identification` +20,
`flags` +24, `fragment_offset` +28, `ttl` +32, `protocol` +36,
`checksum` +40, `src` +44 (four bytes), `dst` +48 (four bytes).

### Timeline

One line per week. Name the subsystem each week finishes and the member
who owns it.

| Week | Goal | Owner |
|---|---|---|
| 1 | Decode path (`decode.asm`): extract all thirteen fields | Nicole Ashley Dy |
| 2 | Checksum and tests (`checksum.asm`): one's complement sum with carry folds | Francis Nikolai Arceo |
| 3 | Encode path (`encode.asm`): rebuild the header and insert the checksum | Dan Guevara |
| 4 | Defense | All |

## Subsystem Ownership

Complete this section before the Week 1 progress report. The manual lists
the three subsystems. Each member owns one. In a group of four, two members
share one. The commit history must agree with this table.

| Subsystem | Owner |
|---|---|
| Decode path (`decode.asm`) | Nicole Ashley Dy |
| Encode path (`encode.asm`) | Dan Guevara |
| Checksum and tests (`checksum.asm`, `tests/`) | Francis Nikolai Arceo |

## Quirks and Issues

Complete this section before the Week 3 progress report. The syllabus asks
for documentation of quirks and issues with the complete implementation.
One entry per item. State what happens, what causes it, and what the group
did about it.

### Known issues

- None as of the latest commit: `make check` passes all seven checks, and
  every valid fixture round-trips byte for byte.

### Quirks

- `ip_checksum` must save its answer around `popa`. What happens: the
  routine's `pusha`/`popa` pair restores `eax`, which would erase the
  checksum before `ret`. What causes it: the answer lives in `ax`, a
  register `popa` rewrites. What the group did: the `enter 2,0` frame
  reserves a word, the result is stored at `[ebp-2]` before `popa`, and
  reloaded with `movzx` after it.
- `encode_header` keeps the header pointer in `edi` across its call to
  `_ip_checksum`. What happens: the checksum bytes land at the right
  offset with no pointer reload. What causes it: cdecl only permits the
  callee to destroy `eax`, `ecx`, and `edx`; `edi` is callee-saved. What
  the group did: relied on the convention and documented it in the comment
  above the call.
- The decode path never computes an expected checksum to compare. What
  happens: `--decode` sums the header as it stands, stored checksum
  included, and reports VALID when that sum is zero. What causes it:
  one's complement arithmetic makes the sum zero exactly when the header
  is intact, and the manual asks for that shortcut. What the group did:
  implemented it as specified; `bad01.bin` exercises the non-zero case.
