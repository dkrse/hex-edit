XXX segment
assume cs:XXX
org 0100h
.386
start:


jmp F5Otvor ;MAIN

;Data pre prevod:
;-----------------------------------------------------------------------------
;
	Tabulka   db 	'0123456789ABCDEF'    ;hexa tabulka
	Hexcislo  db 	8 dup('0')            ;po prevode do retazca
;-----------------------------------------------------------------------------

;Data pre program:
;-----------------------------------------------------------------------------
;
      Buffer1   db  2 dup(0)
;-----------------------------------------------------------------------------

;Data pre VRAM a pohyb kurzora:
;-------------------------data pre zapis video ram---------------------------
;

	XXX1          	db     0
	MRiadok         db     0
	PosunX          dd     2


	ATR_0         equ    13h;100b          	;atribut hornej a dolnej listy
	ATR_1         equ    1110110b          	;vypis offsetu
	ATR_2         equ    110000b        	;vypis hexa cisel 16 x 20
	ATR_3         equ    1110000b        	;vypis subora
	ATR_4         equ    10111b       	;okraje a zarovnania
	ATR_5         equ    10111b         	;vypis praveho okraja. hornej listy
	ATR_6         equ    1110000b           ;horna dolna staticka lista
	ATR_7         equ    1110100b           ;dolna dynamicka lista
	ATR_8         equ    0111b              ;dolna lista
	ATR_9         equ    0111b              ;
	ATR_10        equ    1101110b              ;kurzor

	RC            equ    20            	;pocet cyklov

	PvRiadku        db     0
	DICiel       	dd     480;160            ;zaciatok vram offsetu
	BXCiel          dd     480;160
	OffRiadku       dd     0
	OffKurzora      dd     0
	M0              db     '  OFFSET  00 01 02 03 04 05 06 07 08 09 0A 0B 0C 0D 0E 0F  0123456789ABCDEF DEC   ' ;80
	M1              db     'Offset:'
	M2              db     'Strana:'
	M3              db     'Dlzka suboru:'
	M4              db     'Bytov'
	M5              db     '0102030405060708091011121314151617181920'
	M6              db     '  F2 - Uloz  F3 - Hladaj  F4 - Skok na offset F5 - Z/P  F10 - Koniec              ' ;80

	StrP            dd    0   ;pocet stran
	StrA            dd    1   ;aktualna starna
	StrZ            dw    0   ;zvysok v poslednej strane
	StrD            dw    0   ;doplnenie do strany

	PohybX          dw    0   ;x ova koordinanta kurzora
	PohybY          dw    6   ;y ova koordinanta kurzora

	H_Offset        dd    320000   ;hladany offset
	H_Strana        dd    0   ;
	H_Zvysok        dd    0   ;

	S_Stlpec        dw    1   ;skok stlpec
	S_Riadok        dw    5   ;

	X2_uloz       db    'Ulozit ako',0
	X3_hladaj     db    'Hladaj retazec',0
	X4_skok       db    'Skok na offset',0
	X5_otvor      db    'Otvor subor',0

	VystupRet     db    32 dup(0)

	info          db    'Programovy HEXA editor, verzia 1.0',0,'Written by Kristian Sestak, (C) 2002',0
	note          db    'Dany subor, adresar alebo cesta neexistuje','$'
	ZapisT        db    0 ;zapis = 0 klavesnica pismena cisla,1 = cisla


;----------------------------------------------------------------------------

;Data pre subor a alokovanu pamat:
;-----------------------------------------------------------------------------
;
	Buffer2 db  512 dup(0)
	SUBOR db  32 dup(0)     ;meno suboru


     HandleSuboru  dw     0        ;handle suboru
     DlzkaS        dd     0
     DlzkaSP       dd     0         ;pomocna dlzka

     EBXX  	   dd  	  0         ;pocet dwordov subora
     EBXX2         dd     0
;-----------------------------------------------------------------------------

;Data pre alokovanu pamat, XMS
;-----------------------------------------------------------------------------
;
     HandleXMS  dw  0
     struktura 	dd  0
		dw  0
		dd  0
		dw  0
		dd  0

     adresa 	dd  0      ;Adresa zaciatku XMS
;----------------------------------------------------------------------------
;\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\\
;Funkcie a procedury programu:
;DlzkaSuboru
;ZmazRAM
;OtvorSubor
;DoplnPamat
;DealokujXMS
;AlokujXMS
;ZapisXMS
;CitajXMS
;Skok
;Zarad


;----------------------------Otvory subor------------------------------------
;vstup: bx - handle
;
;----------------------------------------------------------------------------
DlzkaSuboru proc near
     pusha
     mov ax,   	4202h
     mov bx,    word ptr[HandleSuboru]
     xor cx,	cx
     xor dx,	dx
     int 21h

     mov word ptr[DlzkaS],dx     ;dlzka je cx
     shl dword ptr[DlzkaS],16    ;nasobenie cx * 2na 16(65536)
     add word ptr[DlzkaS],ax     ;dlzka je v premennej DlzkaS

     xor eax,eax
     xor edx,edx

     mov eax,dword ptr[DlzkaS]
     mov ebx,320
     div ebx	 		;najprv delenie 16*23
     mov dword ptr[StrP],eax
     mov word ptr[StrZ],dx
     cmp edx,0			 ;potom zistenie zvysku, ak je nenulovy
     je k0
k1:
   inc dword ptr[StrP]
k0:
     popa
     retn
DlzkaSuboru  endp

;----------------------------Otvory subor------------------------------------
;vstup: dx - offset ASCII mena suboru
;
;----------------------------------------------------------------------------
OtvorSubor proc near
	pusha
	mov	ah,03Dh		; otvory subor
	mov	dx,offset SUBOR ; DS:DX
	xor	cx,cx           ;  suboru
	int	21h		; v AX je file handle

	jc xxx                  ;ak subor neexistuje

	mov bx,ax
	mov word ptr [HandleSuboru],bx

	call    DlzkaSuboru
	mov eax,  dword ptr[DlzkaS]
	mov dword ptr[DlzkaSP],eax         ;dlzka suboru do pomocneho

	mov ah,		042h
	mov bx,         word ptr[HandleSuboru]
	xor al,         al
	xor cx,		cx
	xor dx,		dx
	int 		21h



cyklus01:

	mov 	ah,03fh         ; citanie zo suboru
	mov	dx,offset Buffer2           ; DS:DX
	mov	cx,512		; citanie 2 bytov
	int	21h             ; handle je v bx
	cmp ax,0
	je  koniec

	push ax bx cx dx

	mov eax,       512
	mov ebx,        dword ptr[EBXX]
	mov dx,         offset Buffer2
	mov cx,         word ptr[HandleXMS]
	call ZapisXMS
	pop dx cx bx ax
	add dword ptr[EBXX], 512
	jmp cyklus01

koniec:
	call DoplnPamat
	popa
	retn

OtvorSubor endp
;----------------------------------------------------------------------------

;-------------------------------DoplnPamat-----------------------------------
DoplnPamat proc near
pusha
	mov eax,dword ptr[DlzkaS]
	mov dword ptr[DlzkaSP],eax
	xor eax,eax

	mov byte ptr[Buffer2],0
	mov byte ptr[Buffer2+1],0

	mov ax,word ptr[StrZ]
	mov cx,320
	sub cx,ax               ;v cx je pocet doplneni



				;doplni sa dvojnasobne mnozstvo
Dxx:	push cx
	mov eax,        2
	mov ebx,        dword ptr[DlzkaSP]
	mov dx,         offset Buffer2
	mov cx,         word ptr[HandleXMS]
	call ZapisXMS
	add dword ptr[DlzkaSP],2
	pop cx
	loop  Dxx

popa
retn
DoplnPamat endp
;----------------------------------------------------------------------------
;---------------------------------------------------------------------------
;vstup:  cx - handle
;vystup: ax=0 OK, ax=1 Chyba
;---------------------------------------------------------------------------
DealokujXMS proc near
	mov dx,cx
	mov ah,0ah
	call dword ptr[adresa]
	cmp ax,1
	je L01
	mov ax,1
	jmp L01end
L01:    xor ax,ax
L01end:
	retn
DealokujXMS endp
;---------------------------------------------------------------------------


;---------------------------------------------------------------------------
;vstup:  ax - pocet KB
;vystup: ax=0 OK, ax=1 Chyba
;        cx=handle
;---------------------------------------------------------------------------
AlokujXMS proc near
	mov ax,4300h
	int 2fh
	cmp al,80h
	jnz L000chyba
	mov ax,4310h
	int 2fh
	mov word ptr[adresa],bx
	mov word ptr[adresa+2],es
	mov ah,09h
	mov dx,ax
	call dword ptr[adresa]
	mov cx,dx
	xor ax,ax
	jmp L000end
L000chyba: mov ax,1
L000end:
	retn
AlokujXMS  endp
;---------------------------------------------------------------------------
;---------------------------zapis do XMS------------------------------------
;vstup: eax - pocet nacitanych bytov
;       ebx - cielovy offset,pocet bytov od zaciatku offsetu
;       dx  - offset bufferu,odkial sa bude kopirovat
;       cx  - zdrojovy handle,vrateny pri alokacii
;vystup: ax=0 OK,chyba ax=1
;----------------------------------------------------------------------------
ZapisXMS proc near
pusha
	mov dword ptr [struktura],eax
	mov word ptr [struktura+4],0          ;konvencna pamat(0)
	mov word ptr [struktura+6],dx
	mov word ptr [struktura+8],cs         ;segment
	mov word ptr [struktura+10],cx        ;handle
	mov dword ptr [struktura+12],ebx
	mov ah,0bh                            ;
	mov si,offset struktura               ;
	call dword ptr[adresa]                ;
	jc L002chyba
	xor ax,ax
	jmp L002end
L002chyba:mov ax,1
L002end:
	popa
	retn
ZapisXMS endp
;-----------------------------------endp-------------------------------------

;------------------------------citanie z XMS---------------------------------
;vstup: eax - pocet nacitanych bytov
;       ebx - zdrojovy offset,pocet bytov od zaciatku offsetu
;       dx  - offset bufferu,kde sa bude kopirovat
;       cx  - zdrojovy handle,vrateny pri alokacii
;vystup: ax=0 OK,chyba ax=1
;----------------------------------------------------------------------------
CitajXMS proc near
	pusha
	mov dword ptr [struktura],eax                ;pocet nacitanych bytov
	mov word ptr [struktura+4],cx
	mov dword ptr [struktura+6],ebx
	mov word ptr [struktura+10],0                ;handle ciela, (pamat obycajne 0)
	mov word ptr [struktura+12],dx
	mov word ptr [struktura+14],cs               ;segment zrojoveho kodu
	mov ah,0bh                                   ;
	mov si,offset struktura                      ;
	call dword ptr[adresa]                       ;
	jc L001chyba
	jmp L001ok
L001chyba: 	mov ax,1
		jmp L001end
L001ok:    	xor ax,ax
L001end:
	  popa
	  retn
CitajXMS  endp
;----------------------------------------------------------------------------

;--------------------------------VypRet---------------------------------------
;vstup: si - offset retazca
;
;----------------------------------------------------------------------------
VypRet proc near
pusha
	mov ah,1001111b
	mov di,80*18+32

L110:   mov al,byte ptr[si]
	cmp al,0
	je LKoniec
	mov word ptr es:[di],ax
	add di,2
	inc si
	jmp L110


LKoniec:

popa
retn
VypRet endp


;--------------------------------JumpOff---------------------------------------
;
;
;----------------------------------------------------------------------------
JumpOff proc near
pusha

popa
retn
JumpOff endp
;--------------------------------CitajRet---------------------------------------
;
;
;----------------------------------------------------------------------------
CitajRet proc near
pusha
     jmp Pr1
     PocetX     db    30
Pr1:

     mov byte ptr[PocetX],30
     mov ah,1110000b
     mov bx,offset VystupRet
     mov di,80*24+34
     mov cx,17

X10:    push bx
	mov ah,02
	xor bh,bh
	mov dl,cl
	mov dh,12
	int 10h


	mov ah,00h
	int 16h
	pop bx

     cmp ah,0eh
     je BackSpace

     cmp ah,04dh
     je Sdoprava


     cmp ah,04bh
     je Sdolava

      cmp al,27
     je L1Koniec

     cmp al,13
     je L2Koniec

     cmp byte ptr[PocetX],0
     je X10

     mov ah,1110000b

     mov word ptr es:[di],ax
     mov byte ptr[bx],al
     add di,2
     dec byte ptr[PocetX]
     inc bx
     inc cx
    jmp X10

BackSpace:
		 cmp byte ptr[PocetX],30
		 je X10
		 inc byte ptr[PocetX]
		 mov ah,1110000b
		 mov al,' '
		 sub di,2
		 mov word ptr es:[di],ax
		 dec cx
		 dec bx
		 mov byte ptr[bx],0
		 jmp X10

 Sdoprava:      cmp byte ptr[PocetX],0
		je X10
		dec byte ptr[PocetX]
		add di,2
		inc bx
		inc cx
		jmp X10

 Sdolava:       cmp byte ptr[PocetX],30
		je X10
		inc byte ptr[PocetX]
		sub di,2
		dec bx
		dec cx
		jmp X10

L2Koniec:
	popa
	mov ax,1
	jmp enn
L1Koniec:
	popa
	mov ax,0
enn:
retn
CitajRet endp

;-----------------------------------INFO-------------------------------------
Info proc near
pusha
	mov ah,1110b
	mov di,80*2+10
	mov si,offset info

L333:   mov al,byte ptr[si]
	cmp al,0
	je LXC
	mov word ptr es:[di],ax
	add di,2
	inc si
	jmp L333

LXC:    mov ah,1111b
	mov di,80*4+10
	inc si


L334:   mov al,byte ptr[si]
	cmp al,0
	je edd
	mov word ptr es:[di],ax
	add di,2
	inc si
	jmp L334

edd:
popa
retn
Info endp



;--------------------------------OKNO---------------------------------------
Okno proc near
pusha

	mov ah,1000000b
	mov al,' '
	mov di,80*18+26
	mov cx,41
qqq:    mov word ptr es:[di],ax
	mov word ptr es:[di+80*2],ax
	mov word ptr es:[di+80*4],ax
	mov word ptr es:[di+80*6],ax
	mov word ptr es:[di+80*8],ax
	mov word ptr es:[di+80*10],ax
	add di,2
	loop qqq

	mov ah,1000111b
	mov al,0cdh
	mov di,80*18+28
	mov cx,38
LP1X:   mov word ptr es:[di],ax
	mov word ptr es:[di+80*10],ax
	add di,2
	loop LP1X

	mov ah,1000111b
	mov al,0bah
	mov di,80*18+28
	mov cx,5
LP2X:   mov word ptr es:[di],ax
	mov word ptr es:[di+38*2],ax
	add di,160
	loop LP2X

	mov ah,1000111b
	mov al,0c9h
	mov di,80*18+28
	mov word ptr es:[di],ax
	mov al,0bbh
	mov word ptr es:[di+38*2],ax
	mov al,0c8h
	mov word ptr es:[di+80*10],ax
	mov al,0bch
	mov word ptr es:[di+80*10+38*2],ax

	mov ah,1110000b
	mov al,' '
	mov di,80*24+34
	mov cx,32
LP3X:   mov word ptr es:[di],ax
	add di,2
	loop LP3X


popa
retn
Okno endp

;--------------------------------Zarad---------------------------------------
Zarad proc near
pusha
     xor edx,edx
     mov eax,dword ptr[H_Zvysok]
     mov ebx,16
     div ebx
     mov word ptr[S_Stlpec],ax        ;skok riadok
     mov word ptr[S_Riadok],dx        ;skok stlpec

popa
retn
Zarad endp

;--------------------------------S1---------------------------------------
;S1 proc near
;pusha
;
;
;popa
;retn
;S1 endp

;---------------------------------Prevod--------------------------------------
;vstup: si - offset retazca
;
;vystup:nic
;----------------------------------------------------------------------------
Prevod proc near
pusha
		call Cistic
		mov cx,8
cxx0:		push eax
		and eax,15
		mov ebx,eax
		mov dl,byte ptr[Tabulka+bx]
		mov ebx,ecx
		mov byte ptr[Hexcislo+bx-1],dl
		pop eax
		shr eax,4
		cmp eax,0
		je kon
		loop cxx0
kon:            popa
retn
Prevod endp



Prekopy proc near
pusha
	mov di,offset SUBOR
	mov si,offset VystupRet
	mov al,1

L222:   cmp al,0
	je L223

	mov al,byte ptr[si]
	mov byte ptr[di],al
	inc si
	inc di
	jmp L222


L223:

popa
retn
Prekopy endp


;----------------------------------------------------------------------------

OffsetKur proc near
pusha
	mov eax,dword ptr[OffKurzora]
	call Prevod
	mov di,0f10h
	mov bx,0
	mov ah,ATR_7

	mov cx,8
cxxc:   mov al,byte ptr[Hexcislo+bx]
	mov word ptr es:[di],ax
	add di,2
	inc bx
	loop cxxc


popa
retn
OffsetKur endp
;---------------------------------Strana--------------------------------------
VStrana proc near
pusha
	mov eax,dword ptr[StrA]
	call Prevod

	mov di,0f30h
	mov cx,8
	mov ah,ATR_7
	mov si,offset Hexcislo

@svx1:	mov al,byte ptr[si]
	mov word ptr es:[di],ax
	inc si
	add di,2
	loop @svx1

	;add di,2
	mov ah,ATR_6
	mov al,'/'
	mov word ptr es:[di],ax
popa
retn
VStrana endp
;-----------------------------------------------------------------------------

;---------------------------------KurZor--------------------------------------
KurZor proc near
pusha
       call Obnov

       mov ax,word ptr[PohybY]
       mov bx,80

       mul bx

       add ax,word ptr[PohybX]
       mov di,ax

       xor ebx,ebx
       mov ebx,dword ptr[OffKurzora]


       mov eax,   2                      ;2 byty
       mov dx,    offset Buffer1         ;tu sa bude kopirovat
       mov cx,    word ptr[HandleXMS]
       call CitajXMS

       mov ah, ATR_10
       mov al,byte ptr[Buffer1]
       mov word ptr es:[di+118],ax


popa
retn
KurZor endp
;-----------------------------------Obnov------------------------------------
Obnov proc near
pusha
	sub dword ptr[EBXX2],320
	mov word ptr[BXCiel],480;160
	mov word ptr[DICiel],480;160
	sub dword ptr[OffRiadku],16*RC


	mov cx,RC
C00009:

		call vypis
		add word ptr[DICiel],64
		add word ptr[BXCiel],128
		add dword ptr[OffRiadku],16
		loop  C00009
popa
retn
Obnov endp
;--------------------------------UlozSubor-----------------------------------
UlozSubor proc near
pusha
      jmp f1

      U_Cyklus dd 0
      U_Zvysok dd 0
      U_Pocet  dd 0
      f1:



	mov	ah,3Eh		           ; zatvorenie suboru
	mov     bx,word ptr[HandleSuboru]
	int	21h
;
;vytvory novy subor
;
	mov	ah,05bh		; vytvory subor
	mov	dx,offset SUBOR ; DS:DX
	mov 	al,1            ; ATR_0 pre zapis
	xor	cx,cx           ; ATR_0 suboru
	int	21h		; v AX je file handle

	jnc S11                 ;ak subor neexistuje

	mov	ah,03dh		; otvory subor
	mov	dx,offset SUBOR ; DS:DX
	mov 	al,1            ; ATR_0 pre zapis
	xor	cx,cx           ; ATR_0 suboru
	int	21h		; v AX je file handle

S11:

	mov word ptr [HandleSuboru],ax

       mov ah,   	42h
       mov bx,    word ptr[HandleSuboru]
       xor cx,	cx
       xor dx,	dx
       int 21h


       mov eax,dword ptr[DlzkaS]
       mov ebx,512
       xor edx,edx
       div ebx

       mov dword ptr[U_Cyklus],eax                       ; v ecx je pocet bytov
       mov dword ptr[U_Zvysok],edx


      cmp dword ptr[U_Cyklus], 0
      je NKH

L0CX:

	mov ebx,  dword ptr[U_Pocet]
	mov eax,   512                      ;512 byty
	mov dx,    offset Buffer2            ;tu sa bude kopirovat
	mov cx,    word ptr[HandleXMS]
	call CitajXMS


	mov ah,40h
	mov cx,512
	mov bx,word ptr[HandleSuboru]
	mov dx,offset Buffer2
	int 21h

	add dword ptr[U_Pocet],512
	cmp dword ptr[U_Cyklus],1
	je NKH
	dec dword ptr[U_Cyklus]
	jmp L0CX

NKH:    mov ebx,  dword ptr[U_Pocet]
	mov eax,   512                      ;512 byty
	mov dx,    offset Buffer2            ;tu sa bude kopirovat
	mov cx,    word ptr[HandleXMS]
	call CitajXMS

	mov ah,40h
	mov ecx, dword ptr[U_Zvysok]
	mov bx,word ptr[HandleSuboru]
	mov dx,offset Buffer2
	int 21h



popa
retn
UlozSubor endp
;----------------------------------------------------------------------------

;---------------------------------Zapis--------------------------------------
;v al je znak
;
;----------------------------------------------------------------------------
Zapis proc near
pusha
       push ax
       xor ebx,ebx
       mov ebx,dword ptr[OffKurzora]


       mov eax,   2                      ;2 byty
       mov dx,    offset Buffer1         ;tu sa bude kopirovat
       mov cx,    word ptr[HandleXMS]
       call CitajXMS

       pop ax
       mov byte ptr[Buffer1],al

       mov eax,   2                      ;2 byty
       mov dx,    offset Buffer1         ;tu sa bude kopirovat
       mov cx,    word ptr[HandleXMS]
       call ZapisXMS
       call Obnov

popa
retn
Zapis endp
;---------------------------------Zapis--------------------------------------
;---------------------------------vypis--------------------------------------
;vstup: si - offset retazca
;
;vystup:nic
;----------------------------------------------------------------------------
vypis proc near
	   pusha	      			  ;na zasobnik ax,bx,...

	   mov di,word ptr[DICiel]
	   mov bx,word ptr[BXCiel]
	   mov byte ptr[MRiadok],0
	   mov byte ptr[PvRiadku],15

Dalsi:          push bx
		mov eax,   2                      ;2 byty
		mov ebx,   dword ptr[EBXX2]
		mov dx,    offset Buffer1         ;tu sa bude kopirovat
		mov cx,    word ptr[HandleXMS]
		call CitajXMS

		pop bx

		mov si,offset Buffer1
		mov byte ptr[XXX1],2
		add dword ptr[EBXX2],2

		jmp bcc


bcc:

		cmp byte ptr[XXX1],0
		je Dalsi



		dec byte ptr[XXX1]

		xor ax,ax

		mov al,byte ptr [si]
		push ax
		call Prevod
		mov al,byte ptr [Hexcislo+6]

		mov ah,ATR_2
		mov word ptr es:[di+20],ax

		add di,2
		mov al,byte ptr [Hexcislo+7]
		mov ah,ATR_2
		mov word ptr es:[di+20],ax

		pop ax
		mov ah,ATR_3
		mov word ptr es:[bx+118],ax
		call OffsetSub
		add bx,2

		add di,2

		mov al,' '
		mov ah,ATR_2
		mov word ptr es:[di+20],ax

		add di,2


		inc si

		cmp byte ptr[PvRiadku],0
		je  Koniec001
		dec byte ptr[PvRiadku]

		jmp bcc

Koniec001:
	mov word ptr[DICiel],di
	mov word ptr[BXCiel],bx

k0011:
		popa
		retn



vypis endp
;----------------------------------end vypis---------------------------------
;---------------------------------Cistic--------------------------------------
;
;
;
;----------------------------------------------------------------------------
Cistic proc near
pusha
	mov cx,8
	xor bx,bx
cxxa:	mov byte ptr[Hexcislo+bx],'0'
	inc bx
	loop cxxa
popa
retn
Cistic endp

;---------------------------------OFFSET--------------------------------------
;
;
;
;----------------------------------------------------------------------------
OffsetSub proc near
pusha


	mov eax,dword ptr[OffRiadku]
	call Prevod
	mov di,word ptr[BXCiel]
	mov bx,0
	mov ah, ATR_1

	mov cx,8
cxxb:   mov al,byte ptr[Hexcislo+bx]
	mov word ptr es:[di+2],ax
	add di,2
	inc bx
	loop cxxb

popa
retn
OffsetSub endp
;---------------------------------------------------------------------------

;---------------------------------Menu--------------------------------------
;vstup: si - offset retazca
;
;vystup:nic
;----------------------------------------------------------------------------
Menu proc near
	pusha
	xor bx,bx
	xor dx,dx
	mov ah,ATR_8
	mov al,0dbh
	mov cx,80

@cvx:   mov bx,dx
	mov word ptr es:[bx+160],ax
	mov bx,80*24*2
	add bx,dx
	mov word ptr es:[bx],ax
	add dx,2
	loop @cvx

	mov di,0f02h
	mov cx,7
	mov ah,ATR_6
	mov si,offset M1

@cvx1:	mov al,byte ptr[si]
	mov word ptr es:[di],ax
	inc si
	add di,2
	loop @cvx1

	mov di,160
	mov cx,80
	mov ah, ATR_5
	mov si,offset M0

@cvx2:	mov al,byte ptr[si]
	mov word ptr es:[di],ax
	inc si
	add di,2
	loop @cvx2

	mov di,0f22h
	mov cx,7
	mov ah,ATR_6
	mov si,offset M2

@cvx3:	mov al,byte ptr[si]
	mov word ptr es:[di],ax
	inc si
	add di,2
	loop @cvx3

	mov di,0f66h
	mov cx,13
	mov ah,ATR_6
	mov si,offset M3

@cvx4:	mov al,byte ptr[si]
	mov word ptr es:[di],ax
	inc si
	add di,2
	loop @cvx4

	mov eax, dword ptr[StrP]
	call Prevod

	mov di,0f42h
	mov cx,8
	mov ah,ATR_6
	mov si,offset Hexcislo

@cvx5:	mov al,byte ptr[si]
	mov word ptr es:[di],ax
	inc si
	add di,2
	loop @cvx5

	mov di,0
	mov cx,80
	mov ah, ATR_6
	mov si,offset M6

@cvx7:	mov al,byte ptr[si]
	mov word ptr es:[di],ax
	inc si
	add di,2
	loop @cvx7

	mov eax,dword ptr[DlzkaS]
	call Prevod
	mov di,0f82h
	mov bx,0
	mov ah,ATR_6


	mov cx,8
cxxd:   mov al,byte ptr[Hexcislo+bx]
	mov word ptr es:[di],ax
	add di,2
	inc bx
	loop cxxd

	mov ah,ATR_6
	add di,2
	xor bx,bx
	mov cx,5
cxxe:   mov al,byte ptr[M4+bx]
	mov word ptr es:[di],ax
	add di,2
	inc bx
	loop cxxe

	mov cx,20
	mov ah,ATR_5                   ; len tak
	mov si,offset M5
	mov bx,80*6
cxx005: mov al,byte ptr[si]
	push ax
	mov al,0b0h
	mov word ptr es:[bx+156],ax
	pop ax
	mov word ptr es:[bx+152],ax
	inc si
	mov al,byte ptr[si]
	mov word ptr es:[bx+154],ax
	inc si
	add bx,160
	loop cxx005

	mov bx,80*4
	mov cx,80
	mov al,0cdh
	mov ah, ATR_4                     ;len tak
cxx003: mov word ptr es:[bx],ax
	mov word ptr es:[bx+80*21*2],ax
	add bx,2
	loop cxx003

	mov cx,20
	mov al,0bah
	mov ah, ATR_4
cxx004: mov word ptr es:[bx],ax
	mov word ptr es:[bx+158],ax
	mov word ptr es:[bx+18],ax
	mov word ptr es:[bx+116],ax
	mov word ptr es:[bx+150],ax
	add bx,80*2
	loop cxx004

	mov al,0c8h
	mov ah,ATR_4
	mov word ptr es:[80*2*23],ax
	mov al,0cah
	mov word ptr es:[80*2*23+18],ax
	mov word ptr es:[80*2*23+116],ax
	mov word ptr es:[80*2*23+150],ax
	mov al,0bch
	mov word ptr es:[80*23*2+158],ax
	mov al,0bbh
	mov word ptr es:[80*4+158],ax
	mov al,0c9h
	mov word ptr es:[80*4],ax
	mov al,0cbh
	mov word ptr es:[80*4+18],ax
	mov word ptr es:[80*4+116],ax
	mov word ptr es:[80*4+150],ax



	mov ah,11110b
	mov di,80*4+22
	mov si,offset SUBOR

L533:   mov al,byte ptr[si]
	cmp al,0
	je L5D
	mov word ptr es:[di],ax
	add di,2
	inc si
	jmp L533

L5D:

	call VStrana
	call OffsetKur

	popa
	retn
Menu endp
;----------------------------------------------------------------------------

 MAIN:
     mov ax,1000                  ;1Mb
     call AlokujXMS
     mov word ptr[HandleXMS],cx
     call OtvorSubor              ;zapise xms


	push 0b800h
	pop es

	mov ax,0003h
	int 10h


	call Menu


VC01:
mov cx, RC
C00002:
	call vypis
	add word ptr[DICiel],64
	add word ptr[BXCiel],128
	add dword ptr[OffRiadku],16
	loop  C00002
	jmp KONIEC



KONIEC:
	mov ah,02h
	xor bh,bh
	mov dh,3
	mov dl,10
	int 10h


klaves: call KurZor
k2:
	mov ah,0h
	int 16h
	cmp ah,048h
	je hore
	cmp ah,050h
	je dole
	cmp ah,04dh
	je doprava
	cmp ah,04bh
	je dolava
	cmp ah,051h
	je PgDole
	cmp ah,049h
	je PgHore
	cmp ah,047h
	je Hklaves
	cmp ah,04fh
	je Eklaves
	cmp al,020h
	je Write0
	cmp al,023h
	je Write0
	cmp al,024h
	je Write0
	cmp al,028h
	jns Write0
	cmp ah,044h
	je xxxx
	cmp ah,03bh
	je SkokOff

	cmp ah,03ch
	je F2Uloz

	cmp ah,03dh
	je F3Hladaj

	cmp ah,03eh
	je F4Skok



	jmp klaves

Write0:	cmp al,07dh
	js Write1
	jmp klaves

Write1: call Zapis
	jmp doprava



F2Uloz: 	call Okno
		mov si,offset X2_uloz
		call VypRet
		mov ah,1110000b
		mov di,80*24+34
		mov si,offset SUBOR

L111:   mov al,byte ptr[si]
	cmp al,0
	je L112
	mov word ptr es:[di],ax
	add di,2
	inc si
	jmp L111
L112:

		call CitajRet
		cmp ax,0
		je klaves
		call Prekopy
		call UlozSubor
		jmp klaves

F3Hladaj: 	call Okno
		mov si,offset X3_hladaj
		call VypRet
		jmp k2

F4Skok:  	call Okno
		mov si,offset X4_skok
		call VypRet
		jmp k2

F5Otvor:	push 0b800h
		pop es
		mov ax,0003h
		int 10h
		call Info
		call Okno
		mov si,offset X5_otvor
		call VypRet
		call CitajRet
		cmp ax,0
		je xx
		call Prekopy
		jmp MAIN

PgDole:	mov eax,dword ptr[StrP]
	cmp dword ptr[StrA],eax
	je  klaves

	mov word ptr[PohybX],0
	mov word ptr[PohybY],6


	inc dword ptr[StrA]
	call VStrana
	mov word ptr[BXCiel],480;160
	mov word ptr[DICiel],480;160
	mov eax,dword ptr[OffRiadku]
	mov dword ptr[OffKurzora],eax
	jmp VC01


PgHore:	cmp dword ptr[StrA],1
	je  klaves


	mov word ptr[PohybX],0
	mov word ptr[PohybY],6

	dec dword ptr[StrA]
	call VStrana
	sub dword ptr[EBXX2],640	;736
	mov word ptr[BXCiel],480	;160
	mov word ptr[DICiel],480	;160
	sub dword ptr[OffRiadku],320*2
	mov eax,dword ptr[OffRiadku]
	mov dword ptr[OffKurzora],eax
	jmp VC01

Hklaves: mov dword ptr[StrA],1
	 call VStrana


	 mov word ptr[PohybX],0
	 mov word ptr[PohybY],6

	 mov word ptr[BXCiel],480	;160
	 mov word ptr[DICiel],480	;160
	 mov dword ptr[OffRiadku],0
	 mov dword ptr[OffKurzora],0
	 mov dword ptr[EBXX2],0
	 jmp VC01

SkokOff: call Okno
;	 call Zarad
;	 mov eax,dword ptr[H_Strana]
;	 mov dword ptr[StrA],eax
;	 call VStrana

;	 mov word ptr[PohybX],0
;	 mov word ptr[PohybY],6


;	 mov word ptr[BXCiel],480	;160
;	 mov word ptr[DICiel],480	;160

;	 xor eax,eax
;	 xor ebx,ebx
;	 mov eax,320
;	 mov ebx, dword ptr[H_Strana]
;	 dec ebx
;	 mul ebx
;	 mov dword ptr[EBXX2],eax
;	 mov eax,dword ptr[EBXX2]
;	 mov dword ptr[OffRiadku],eax
;	 mov dword ptr[OffKurzora],eax
;	 jmp VC01
jmp k2

S1:     ;mov cx, 1;word ptr[S_Riadok]
s0:	mov ah,03h
	int 10h
	cmp dh,22
	je klaves

	mov ah,02h
	xor bh,bh
	mov dh,3
	mov dl,10
	int 10h

;	mov eax,dword ptr[H_Offset]
;	mov dword ptr[OffKurzora],eax
;	call OffsetKur



;	mov word ptr[PohybY],2


jmp klaves




Eklaves: mov eax,dword ptr[StrP]
	 mov dword ptr[StrA],eax
	 call VStrana

	 mov word ptr[PohybX],0
	 mov word ptr[PohybY],6


	 mov word ptr[BXCiel],480	;160
	 mov word ptr[DICiel],480	;160

	 xor eax,eax
	 xor ebx,ebx
	 mov eax,320
	 mov ebx, dword ptr[StrP]
	 dec ebx
	 mul ebx
	 mov dword ptr[EBXX2],eax
	 mov eax,dword ptr[EBXX2]
	 mov dword ptr[OffRiadku],eax
	 mov dword ptr[OffKurzora],eax
	 jmp VC01


hore:   mov ah,03h
	int 10h
	cmp dh,3
	je klaves



	sub dword ptr[OffKurzora],16
	call OffsetKur

	sub word ptr[PohybY],2

	mov ah,02h
	xor bh,bh
	dec dh
	int 10h
       jmp klaves


dole:   mov ah,03h
	int 10h
	cmp dh,22
	je klaves


	add dword ptr[OffKurzora],16
	call OffsetKur

	add word ptr[PohybY],2

	mov ah,02h
	xor bh,bh
	inc dh
	int 10h

       jmp klaves


doprava:  mov ah,03h
	  int 10h
	  cmp dl,55
	  je klaves

	 inc word ptr[OffKurzora]
	 call OffsetKur

	 add word ptr[PohybX],2

	 mov ah,02h
	 xor bh,bh
	 add dl,3
	 int 10h
	 jmp klaves


dolava: mov ah,03h
	int 10h
	cmp dl,10
	je klaves

	dec word ptr[OffKurzora]
	call OffsetKur

	sub word ptr[PohybX],2

	mov ah,02h
	xor bh,bh
	sub dl,3
	int 10h
	jmp klaves

xxxx:
	mov cx,word ptr [HandleXMS]
	call DealokujXMS
	mov	ah,3Eh		           ; zatvorenie suboru
	mov     bx,word ptr[HandleSuboru]
	int	21h
	jmp xx
xxx:
		mov ax,0003h
	       int 10h
	mov ah,09h
	mov dx,offset note
	int 21h
	mov ah,0h
	int 16h
xx:
	mov ax,0003h
	int 10h

int 20h

ends
end start
