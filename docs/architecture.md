# Architecture

## Overview

HEX Edit is a DOS .COM program written in x86 assembly (with .386 extensions) that provides a full-screen hexadecimal file editor. It runs in real mode, uses direct video RAM writes for display, and leverages XMS (Extended Memory Specification) to handle files up to 1 MB.

The program follows a simple procedural architecture: load file into XMS, render to VRAM, process keyboard input in a loop.

## Program Structure

### Memory Model

- **Format**: .COM executable (single segment, `org 0100h`)
- **Segment**: Code, data, and stack share one 64 KB segment (`XXX segment`)
- **Extended memory**: Files are stored in XMS, accessed through a copy structure
- **Video output**: Direct writes to segment `B800h` (text mode VRAM)

### Data Section (Lines 10-114)

All data is declared inline at the top of the code segment:

| Category | Variables | Purpose |
|----------|-----------|---------|
| Conversion | `Tabulka`, `Hexcislo` | Hex lookup table "0123456789ABCDEF" and 8-char output buffer |
| Video | `DICiel`, `BXCiel`, `OffRiadku` | VRAM write pointers for hex and ASCII columns |
| Cursor | `PohybX`, `PohybY`, `OffKurzora` | Cursor position in screen coordinates and file offset |
| File | `SUBOR`, `HandleSuboru`, `DlzkaS` | Filename (32 chars), DOS file handle, file length |
| Paging | `StrP`, `StrA`, `StrZ` | Total pages, current page, remainder bytes |
| XMS | `HandleXMS`, `struktura`, `adresa` | XMS handle, EMB move structure, XMS driver entry point |
| UI strings | `M0`-`M6`, `X2`-`X5` | Static menu text, dialog titles |
| Attributes | `ATR_0`-`ATR_10` | Color attributes for different UI zones |

### Display Layout

The editor uses 80x25 text mode with this layout:

| Rows | Content |
|------|---------|
| 0 | Function key bar (F2, F3, F4, F5, F10) |
| 1 | Column header: OFFSET, 00-0F hex, ASCII, DEC |
| 2 | Separator line (double-line box chars) |
| 3-22 | Data area: 20 rows x 16 bytes each (320 bytes per page) |
| 23 | Separator line |
| 24 | Status bar: Offset, Page, File size |

Each data row contains three panels separated by box-drawing characters:
1. **Offset column** (8 hex digits) - file offset of the row
2. **Hex panel** (48 chars) - 16 bytes displayed as "XX " pairs
3. **ASCII panel** (16 chars) - raw byte values as printable characters

### Core Procedures

#### File I/O

| Procedure | Lines | Description |
|-----------|-------|-------------|
| `OtvorSubor` | 166-216 | Opens a file via DOS INT 21h/3Dh, reads it in 512-byte chunks into XMS |
| `DlzkaSuboru` | 133-160 | Seeks to EOF to determine file size, calculates page count (size / 320) |
| `UlozSubor` | 747-838 | Writes XMS contents back to disk in 512-byte chunks |
| `DoplnPamat` | 220-248 | Pads the last page with zeros to fill a complete 320-byte page |

#### XMS Memory Management

| Procedure | Lines | Description |
|-----------|-------|-------------|
| `AlokujXMS` | 274-292 | Detects XMS driver (INT 2Fh/4300h), gets entry point, allocates EMB |
| `DealokujXMS` | 254-265 | Frees the allocated EMB |
| `ZapisXMS` | 301-319 | Copies from conventional memory to XMS via EMB move structure |
| `CitajXMS` | 329-348 | Copies from XMS to conventional memory |

The XMS functions use a 16-byte move structure at `struktura`:
- Bytes 0-3: Transfer length
- Bytes 4-5: Source handle (0 = conventional memory)
- Bytes 6-9: Source offset
- Bytes 10-11: Destination handle
- Bytes 12-15: Destination offset

#### Display

| Procedure | Lines | Description |
|-----------|-------|-------------|
| `vypis` | 875-956 | Renders one row: reads 16 bytes from XMS, writes hex + ASCII to VRAM |
| `Menu` | 1006-1191 | Draws the complete UI frame: borders, headers, status bar |
| `Obnov` | 727-745 | Refreshes all 20 data rows (called after edits and page changes) |
| `KurZor` | 697-725 | Highlights the byte at cursor position with a distinct color attribute |
| `Okno` | 518-575 | Draws a centered dialog box with double-line border |
| `Info` | 484-514 | Displays program title and author on the splash screen |

#### Data Conversion

| Procedure | Lines | Description |
|-----------|-------|-------------|
| `Prevod` | 605-622 | Converts a 32-bit value in EAX to an 8-character hex string in `Hexcislo` |
| `Cistic` | 963-972 | Resets `Hexcislo` buffer to all '0' characters |
| `Prekopy` | 626-646 | Copies null-terminated string from `VystupRet` to `SUBOR` |

#### User Input

| Procedure | Lines | Description |
|-----------|-------|-------------|
| `CitajRet` | 390-481 | Text input dialog: reads up to 30 characters with backspace, arrow key, Enter/Escape support |
| `VypRet` | 355-373 | Displays a string label inside a dialog box |

### Main Loop (Lines 1194-1550)

1. **Startup**: Allocate 1 MB XMS, open file, read into XMS
2. **Initial render**: Set video mode 03h (80x25 text), draw Menu, render first page
3. **Input loop** (`klaves`): Wait for keypress via INT 16h/00h, dispatch to handler
4. **Handlers**: Each key handler modifies cursor/page state, calls refresh procedures, jumps back to `klaves`

## Strengths

1. **Efficient rendering**: Direct VRAM writes bypass slow DOS/BIOS character output, giving near-instant screen updates. Each character+attribute pair is written as a single word to segment B800h.

2. **Large file support**: By using XMS, the editor handles files up to 1 MB - far beyond the 64 KB conventional memory limit of a .COM program. The 512-byte chunked I/O keeps conventional memory usage minimal.

3. **Compact binary**: As a .COM file, the entire editor compiles to under 30 KB. No runtime libraries, no OS dependencies beyond DOS and an XMS driver.

4. **Complete UI in assembly**: The program implements a full TUI with box-drawing characters, color attributes, dialog boxes, and a text input field - all without any library support.

5. **Clean procedure structure**: Despite being assembly, the code is organized into well-defined procedures with `pusha`/`popa` register preservation. Each procedure has a clear single responsibility.

6. **Practical design choices**: 320 bytes per page (16 bytes x 20 rows) makes efficient use of the 80x25 screen. The three-panel layout (offset + hex + ASCII) follows the standard convention that users expect from hex editors.

## Weaknesses

1. **No undo support**: Byte edits are written directly to XMS with no history. A single mistake requires manually finding and reverting the byte.

2. **Incomplete features**: F3 (Search) and F4 (Jump to offset) have UI shells but lack working implementations. The `SkokOff` handler has its logic commented out.

3. **Hardcoded limits**: The 1 MB XMS allocation is fixed regardless of file size. Files larger than 1 MB cannot be opened. The filename input is limited to 30 characters.

4. **No scrolling within pages**: Navigation is page-based only. There is no smooth scrolling - moving past row 22 requires a full page flip, which redraws all 20 rows.

5. **Mixed language in source**: Variable names and comments are in Slovak, which limits accessibility. Labels like `DlzkaSuboru`, `StrP`, `PvRiadku` require language knowledge to understand.

6. **Fragile VRAM offsets**: Screen positions are computed with hardcoded magic numbers (e.g., `80*18+32`, `0f10h`, `+118`). A change to the screen layout would require updating dozens of scattered constants.

7. **Limited error handling**: File I/O errors are only partially handled. XMS allocation failure returns an error code but the caller (`MAIN`) does not check it. Buffer overflows in `CitajRet` are prevented only by a counter check.

8. **No file creation**: The editor can only open existing files. There is no "New File" option.

9. **Single-byte editing only**: The editor writes printable ASCII characters directly. There is no hex input mode to enter arbitrary byte values (00-FF) via hex digits, which is a core feature expected in hex editors.

## Potential Uses and Relevance

### Educational Value

This code is an excellent teaching resource for:
- **x86 real-mode programming**: Demonstrates segment registers, DOS interrupts, BIOS calls, and the transition from 16-bit to 32-bit registers (.386)
- **XMS programming**: One of few clear examples of XMS EMB allocation and data transfer using the move structure
- **Direct VRAM programming**: Shows the B800h text mode buffer layout with character+attribute word pairs
- **DOS file I/O**: Complete examples of open, read, write, seek, and close using INT 21h
- **TUI construction**: Building a full user interface from scratch without any library

### Modernization Opportunities

The codebase could serve as a foundation for:
- **DOSBox utility**: With minor fixes (implement search/jump), it would be a fully functional hex editor for retro computing environments
- **Teaching project**: Students could implement the missing features (search, jump to offset, hex input mode, undo) as exercises
- **Port to protected mode**: The clean procedure structure makes it feasible to port to 32-bit protected mode with expanded capabilities

### Historical Context

Written in 2002, this editor represents the tail end of DOS-era development. It uses .386 instructions (32-bit registers, `pusha`/`popa`) within a real-mode DOS program - a common hybrid approach of the late DOS period. The XMS usage rather than EMS reflects the post-386 era when extended memory became standard.
