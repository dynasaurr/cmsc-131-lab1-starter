;
; decode.asm - extract every field from a 20-byte IPv4 header.
;
; This is your starting point. It assembles and links as-is, so the build
; works before you write any code. Right now it stores nothing, so renpkt
; prints the zeros driver.c put in the struct. Your job is to replace that
; with the extraction described below.
;
; The contract, from driver.c:
;
;       struct ipv4_fields *out   [ebp+12]
;       unsigned char *hdr        [ebp+8]
;
; hdr points at twenty bytes in network byte order. out points at the struct
; documented in driver.c. Its offsets are:
;
;   +0 version   +4 ihl    +8 dscp   +12 ecn   +16 total_length
;   +20 identification    +24 flags  +28 fragment_offset
;   +32 ttl      +36 protocol       +40 checksum
;   +44 src[0..3]                   +48 dst[0..3]
;
; Every int member is 4 bytes, so a plain 32-bit store fills one. The
; addresses are four single-byte stores each.
;
; Do not clobber ebx, esi, edi, or ebp. C assumes they survive your call.
; Return in eax (driver.c ignores it here, so returning 0 is fine).
;

; Windows C puts a leading underscore on every exported name. Linux C does
; not. The Makefile passes -d ELF_TYPE on Linux. This block then respells
; the names below to match. asm_io.inc does the same for _asm_main in the
; bootcamp blocks. Leave this block alone.
%ifdef ELF_TYPE
  %define _decode_header decode_header
  section .note.GNU-stack noalloc noexec nowrite progbits
%endif

; LOAD16 reg, offset : reg = big-endian 16-bit value at [esi+offset].
; Built byte by byte (a 16-bit mov would reverse the bytes). Clobbers edx.
%macro LOAD16 2
        movzx   %1, byte [esi + %2]         ; high byte
        shl     %1, 8
        movzx   edx, byte [esi + %2 + 1]    ; low byte
        or      %1, edx
%endmacro

segment .text
        global  _decode_header
_decode_header:
        enter   0,0
        pusha

        ;
        ; TODO: read the header and fill the struct.
        ;
        ; The field-by-field layout is the table in the manual. The notes
        ; that matter before you start:
        ;
        ;   * Every multi-byte field is big-endian, so load it byte by byte
        ;     and recombine. A single 16-bit load gives you the bytes
        ;     reversed.
        ;   * The fragment offset straddles a byte boundary. Its top five
        ;     bits live in byte 6 and its bottom eight in byte 7. Combine
        ;     both bytes into one word first, then shift and mask.
        ;   * The flags are the top three bits of the same word.
        ;   * Read and store the checksum field like any other field.
        ;     ip_checksum computes the VALID line separately.
        ;   * src and dst are four single-byte stores each. No shifting.
        ;
        ; Nothing here reads the file or prints. This routine only fills
        ; the struct, and driver.c does the rest.
        ;

        mov     esi, [ebp+8]            ; esi = hdr
        mov     edi, [ebp+12]           ; edi = out struct

        ; ---- byte 0: version (high nibble), IHL (low nibble) ----
        movzx   eax, byte [esi]
        mov     ebx, eax
        shr     ebx, 4                  ; top 4 bits
        mov     [edi + 0], ebx          ; version
        and     eax, 0x0F               ; low 4 bits
        mov     [edi + 4], eax          ; ihl

        ; ---- byte 1: DSCP (top 6 bits), ECN (low 2 bits) ----
        movzx   eax, byte [esi + 1]
        mov     ebx, eax
        shr     ebx, 2                  ; top 6 bits
        mov     [edi + 8], ebx          ; dscp
        and     eax, 0x03               ; low 2 bits
        mov     [edi + 12], eax         ; ecn

        ; ---- bytes 2-3: total length ----
        LOAD16  eax, 2
        mov     [edi + 16], eax

        ; ---- bytes 4-5: identification ----
        LOAD16  eax, 4
        mov     [edi + 20], eax

        ; ---- bytes 6-7: flags (top 3 bits) + fragment offset (low 13) ----
        LOAD16  eax, 6                  ; eax = the whole 16-bit word
        mov     ebx, eax
        shr     ebx, 13                 ; top 3 bits
        and     ebx, 0x07
        mov     [edi + 24], ebx         ; flags
        ; 13 bits set = 0x1FFF. Any wider would leak the MF flag in.
        and     eax, 0x1FFF
        mov     [edi + 28], eax         ; fragment_offset

        ; ---- byte 8: TTL, byte 9: protocol ----
        movzx   eax, byte [esi + 8]
        mov     [edi + 32], eax
        movzx   eax, byte [esi + 9]
        mov     [edi + 36], eax

        ; ---- bytes 10-11: stored checksum ----
        LOAD16  eax, 10
        mov     [edi + 40], eax

        ; ---- bytes 12-15: source, bytes 16-19: destination ----
        ; Octets are single bytes in the struct, so straight copies.
        mov     al, [esi + 12]
        mov     [edi + 44], al
        mov     al, [esi + 13]
        mov     [edi + 45], al
        mov     al, [esi + 14]
        mov     [edi + 46], al
        mov     al, [esi + 15]
        mov     [edi + 47], al

        mov     al, [esi + 16]
        mov     [edi + 48], al
        mov     al, [esi + 17]
        mov     [edi + 49], al
        mov     al, [esi + 18]
        mov     [edi + 50], al
        mov     al, [esi + 19]
        mov     [edi + 51], al

        popa
        mov     eax, 0
        leave
        ret