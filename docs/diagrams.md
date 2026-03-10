# Diagrams

## Program Flow

```mermaid
flowchart TD
    START[Program Start] --> F5[F5Otvor: Show splash screen]
    F5 --> INFO[Display program info]
    INFO --> OKNO[Draw dialog box]
    OKNO --> INPUT[CitajRet: Read filename]
    INPUT -->|Escape| EXIT[Exit to DOS]
    INPUT -->|Enter| COPY[Prekopy: Copy filename]
    COPY --> MAIN[MAIN: Allocate 1MB XMS]
    MAIN --> OPEN[OtvorSubor: Read file into XMS]
    OPEN -->|File not found| ERR[Display error, wait for key]
    ERR --> EXIT
    OPEN -->|Success| VMODE[Set video mode 80x25]
    VMODE --> MENU[Menu: Draw full UI frame]
    MENU --> RENDER[Render 20 rows from XMS]
    RENDER --> LOOP[klaves: Wait for keypress]

    LOOP -->|Arrow keys| MOVE[Move cursor, update highlight]
    LOOP -->|PgUp/PgDn| PAGE[Change page, full redraw]
    LOOP -->|Home/End| JUMP[Jump to first/last page]
    LOOP -->|Printable char| WRITE[Zapis: Write byte to XMS]
    LOOP -->|F2| SAVE[UlozSubor: Save file]
    LOOP -->|F5| F5
    LOOP -->|F10| CLOSE[Deallocate XMS, close file]

    MOVE --> LOOP
    PAGE --> RENDER
    JUMP --> RENDER
    WRITE --> MOVE
    SAVE --> LOOP
    CLOSE --> EXIT
```

## Memory Architecture

```mermaid
flowchart LR
    subgraph CONV["Conventional Memory (64 KB segment)"]
        CODE[Program Code + Data]
        BUF1[Buffer1: 2 bytes<br/>Single byte read/write]
        BUF2[Buffer2: 512 bytes<br/>File I/O chunk buffer]
        SUBOR[SUBOR: 32 bytes<br/>Filename]
        VRET[VystupRet: 32 bytes<br/>User input buffer]
    end

    subgraph XMS["XMS Extended Memory (1 MB)"]
        FILE[Complete file contents<br/>+ zero-padded to page boundary]
    end

    subgraph VRAM["Video RAM (B800h)"]
        SCREEN[80x25 character+attribute pairs<br/>4000 bytes]
    end

    BUF2 -->|ZapisXMS<br/>512 bytes| FILE
    FILE -->|CitajXMS<br/>2 bytes| BUF1
    BUF1 -->|ZapisXMS<br/>2 bytes| FILE
    FILE -->|CitajXMS<br/>512 bytes| BUF2
    CODE -->|Direct word writes| SCREEN
```

## Screen Layout

```mermaid
block-beta
    columns 4

    ROW0["Row 0: Function Key Bar<br/>F2-Uloz F3-Hladaj F4-Skok F5-Z/P F10-Koniec"]:4
    ROW1["Row 1: Column Headers<br/>OFFSET 00 01 02 ... 0F  0123456789ABCDEF DEC"]:4
    ROW2["Row 2: ═══ Separator ═══"]:4

    OFFSET["Offset<br/>Column<br/>(8 hex digits)<br/>20 rows"]:1
    HEX["Hex Panel<br/>(16 × 'XX ')<br/>20 rows"]:2
    ASCII["ASCII Panel<br/>(16 chars)<br/>20 rows"]:1

    ROW23["Row 23: ═══ Separator ═══"]:4
    ROW24A["Offset: XXXXXXXX"]:1
    ROW24B["Page: XXXXXXXX / Total"]:1
    ROW24C["File Size: XXXXXXXX Bytes"]:2
```

## File I/O Flow

```mermaid
sequenceDiagram
    participant USER as User
    participant PROG as Program
    participant DOS as DOS (INT 21h)
    participant XMS as XMS Memory

    USER->>PROG: Enter filename
    PROG->>DOS: Open file (AH=3Dh)
    DOS-->>PROG: File handle
    PROG->>DOS: Seek to EOF (AH=42h/02)
    DOS-->>PROG: File size
    PROG->>DOS: Seek to start (AH=42h/00)

    loop Every 512 bytes
        PROG->>DOS: Read 512 bytes (AH=3Fh)
        DOS-->>PROG: Buffer2 filled
        PROG->>XMS: ZapisXMS(Buffer2 → XMS offset)
    end

    PROG->>XMS: DoplnPamat: Zero-pad last page

    Note over PROG: Editor active - reads from XMS to display

    USER->>PROG: F2 Save
    PROG->>DOS: Close old file (AH=3Eh)
    PROG->>DOS: Create new file (AH=5Bh)

    loop Every 512 bytes
        PROG->>XMS: CitajXMS(XMS offset → Buffer2)
        PROG->>DOS: Write 512 bytes (AH=40h)
    end
```

## XMS Data Transfer Structure

```mermaid
flowchart TD
    subgraph STRUCT["EMB Move Structure (16 bytes)"]
        F0["Bytes 0-3: Transfer length"]
        F1["Bytes 4-5: Source handle<br/>(0 = conventional memory)"]
        F2["Bytes 6-9: Source offset<br/>(or seg:off for conventional)"]
        F3["Bytes 10-11: Dest handle"]
        F4["Bytes 12-15: Dest offset"]
    end

    subgraph WRITE_OP["ZapisXMS: Conv → XMS"]
        W1["Length = EAX"]
        W2["Src handle = 0"]
        W3["Src offset = CS:DX"]
        W4["Dst handle = HandleXMS"]
        W5["Dst offset = EBX"]
    end

    subgraph READ_OP["CitajXMS: XMS → Conv"]
        R1["Length = EAX"]
        R2["Src handle = HandleXMS"]
        R3["Src offset = EBX"]
        R4["Dst handle = 0"]
        R5["Dst offset = CS:DX"]
    end

    STRUCT --> WRITE_OP
    STRUCT --> READ_OP
```

## Keyboard Input Dispatch

```mermaid
flowchart LR
    KEY[INT 16h<br/>Wait for key] --> CHECK{Scan code?}

    CHECK -->|48h| UP[hore: cursor up<br/>OffKurzora -= 16]
    CHECK -->|50h| DOWN[dole: cursor down<br/>OffKurzora += 16]
    CHECK -->|4Dh| RIGHT[doprava: cursor right<br/>OffKurzora += 1]
    CHECK -->|4Bh| LEFT[dolava: cursor left<br/>OffKurzora -= 1]
    CHECK -->|49h| PGUP[PgHore: page up<br/>StrA -= 1]
    CHECK -->|51h| PGDN[PgDole: page down<br/>StrA += 1]
    CHECK -->|47h| HOME[Hklaves: first page<br/>StrA = 1]
    CHECK -->|4Fh| END_[Eklaves: last page<br/>StrA = StrP]
    CHECK -->|3Bh| F1[SkokOff dialog]
    CHECK -->|3Ch| F2[F2Uloz: save]
    CHECK -->|3Dh| F3[F3Hladaj: search]
    CHECK -->|3Eh| F4[F4Skok: jump]
    CHECK -->|44h| F10[Exit program]
    CHECK -->|20h-7Ch| WR[Write byte]

    UP --> KEY
    DOWN --> KEY
    RIGHT --> KEY
    LEFT --> KEY
    PGUP --> KEY
    PGDN --> KEY
    HOME --> KEY
    END_ --> KEY
    F1 --> KEY
    F2 --> KEY
    F3 --> KEY
    F4 --> KEY
    WR --> KEY
```

## Procedure Call Graph

```mermaid
flowchart TD
    MAIN_PROC[MAIN] --> AlokujXMS
    MAIN_PROC --> OtvorSubor
    MAIN_PROC --> Menu
    MAIN_PROC --> vypis

    OtvorSubor --> DlzkaSuboru
    OtvorSubor --> ZapisXMS
    OtvorSubor --> DoplnPamat
    DoplnPamat --> ZapisXMS

    Menu --> VStrana
    Menu --> OffsetKur
    Menu --> Prevod
    VStrana --> Prevod
    OffsetKur --> Prevod

    vypis --> CitajXMS
    vypis --> Prevod
    vypis --> OffsetSub
    OffsetSub --> Prevod
    Prevod --> Cistic

    KurZor --> Obnov
    KurZor --> CitajXMS
    Obnov --> vypis

    Zapis --> CitajXMS
    Zapis --> ZapisXMS
    Zapis --> Obnov

    UlozSubor --> CitajXMS

    F5Otvor_proc[F5Otvor] --> Info
    F5Otvor_proc --> Okno
    F5Otvor_proc --> VypRet
    F5Otvor_proc --> CitajRet
    F5Otvor_proc --> Prekopy

    F2Uloz_proc[F2Uloz] --> Okno
    F2Uloz_proc --> VypRet
    F2Uloz_proc --> CitajRet
    F2Uloz_proc --> Prekopy
    F2Uloz_proc --> UlozSubor

    EXIT_PROC[Exit] --> DealokujXMS
```
