# HEX Edit

A bare-metal hexadecimal file editor written in x86 assembly for DOS. Originally created in 2002 as a .COM executable, it provides a full-screen TUI for viewing and editing binary files with direct video RAM rendering and XMS extended memory support.

## Features

- Full-screen hex editor with 16 bytes per row (20 rows visible)
- Three-panel layout: offset column, hex values, ASCII representation
- Direct video RAM (B800h) rendering for maximum performance
- XMS (Extended Memory Specification) support for files up to 1 MB
- Page-based navigation through large files
- In-place byte editing with immediate visual feedback
- Save As functionality with filename input dialog
- Color-coded UI elements with distinct attributes for each panel

## Keyboard Controls

| Key       | Action                        |
|-----------|-------------------------------|
| Arrow keys | Move cursor                  |
| Page Up   | Previous page (320 bytes)     |
| Page Down | Next page (320 bytes)         |
| Home      | Jump to beginning of file     |
| End       | Jump to end of file           |
| F2        | Save file (with rename option)|
| F3        | Search (partially implemented)|
| F4        | Jump to offset (partially implemented) |
| F5        | Open file                     |
| F10       | Exit                          |
| Printable chars | Write byte at cursor    |

## Building

Assemble with a TASM-compatible assembler targeting DOS .COM output:

```
tasm hex_edit.asm
tlink /t hex_edit.obj
```

Or with NASM (may require syntax adjustments):

```
nasm -f bin hex_edit.asm -o hex_edit.com
```

Run in DOSBox or a real DOS environment.

## Architecture

See [docs/architecture.md](docs/architecture.md) for a detailed analysis and [docs/diagrams.md](docs/diagrams.md) for visual diagrams.

## Author

**krse** (Kristian Sestak)

## License

This project is licensed under the MIT License - see the [LICENSE](LICENSE) file for details.
