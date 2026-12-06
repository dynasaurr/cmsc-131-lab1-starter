;
; encode.asm - build a 20-byte IPv4 header from the field struct.
;
; This is your starting point. It assembles and links as-is, so the build
; works before you write any code. Right now it writes nothing, so the
; twenty bytes driver.c saves are whatever the buffer held. Your job is to
; replace that with the construction described below.
;
; The contract, from driver.c:
;
;       unsigned char *hdr        [ebp+12]
;       struct ipv4_fields *in    [ebp+8]
;
; driver.c documents the struct layout:
;
;   +0 version   +4 ihl    +8 dscp   +12 ecn   +16 total_length
;   +20 identification    +24 flags  +28 fragment_offset
;   +32 ttl      +36 protocol       +40 checksum
;   +44 src[0..3]                   +48 dst[0..3]
;
; You write twenty bytes into hdr. Every multi-byte field goes out
; big-endian: the high byte first. The fragment offset's top five bits share
; byte 6 with the three flag bits. Its bottom eight bits are byte 7.
;
; The checksum is your job too. Bytes 10-11 must read as zero while the
; checksum is computed. Write them as zero, call ip_checksum over the
; finished header, and store its result into the field. The struct's
; checksum member is read on the decode path only. Don't copy it here.
;
; Do not clobber ebx, esi, edi, or ebp. C assumes they survive your call.
; Return in eax (driver.c ignores it here, so returning 0 is fine).
;

; Windows C puts a leading underscore on every exported name. Linux C does
; not. The Makefile passes -d ELF_TYPE on Linux. This block then respells
; the names below to match. asm_io.inc does the same for _asm_main in the
; bootcamp blocks. Leave this block alone.
%ifdef ELF_TYPE
  %define _ip_checksum ip_checksum
  %define _encode_header encode_header
  section .note.GNU-stack noalloc noexec nowrite progbits
%endif

extern _ip_checksum

segment .text
        global  _encode_header
_encode_header:
        enter   0,0
        pusha

        mov     esi, [ebp+8]            ; esi = the field struct
        mov     edi, [ebp+12]           ; edi = the 20-byte header

        ; ---- byte 0: version in the high nibble, IHL in the low ----
        mov     eax, [esi + 0]
        and     eax, 0x0F               ; version fits four bits
        shl     eax, 4                  ; to bits 7-4
        mov     ebx, [esi + 4]
        and     ebx, 0x0F               ; ihl fits four bits
        or      eax, ebx                ; bits 3-0
        mov     [edi + 0], al

        ; ---- byte 1: DSCP in the top six bits, ECN in the low two ----
        mov     eax, [esi + 8]
        and     eax, 0x3F               ; dscp fits six bits
        shl     eax, 2                  ; to bits 7-2
        mov     ebx, [esi + 12]
        and     ebx, 0x03               ; ecn fits two bits
        or      eax, ebx                ; bits 1-0
        mov     [edi + 1], al

        ; ---- bytes 2-3: total length, big-endian ----
        mov     eax, [esi + 16]
        and     eax, 0xFFFF             ; sixteen bits
        mov     [edi + 2], ah           ; high byte first
        mov     [edi + 3], al

        ; ---- bytes 4-5: identification, big-endian ----
        mov     eax, [esi + 20]
        and     eax, 0xFFFF
        mov     [edi + 4], ah
        mov     [edi + 5], al

        ; ---- bytes 6-7: flags in the top three bits, fragment offset
        ;      in the low thirteen, sharing byte 6 ----
        mov     eax, [esi + 24]
        and     eax, 0x07               ; flags fits three bits
        shl     eax, 13                 ; to bits 15-13
        mov     ebx, [esi + 28]
        and     ebx, 0x1FFF             ; offset fits thirteen bits
        or      eax, ebx                ; bits 12-0
        mov     [edi + 6], ah           ; flags plus the offset's top five
        mov     [edi + 7], al           ; the offset's bottom eight

        ; ---- byte 8: TTL, byte 9: protocol ----
        mov     eax, [esi + 32]
        and     eax, 0xFF
        mov     [edi + 8], al
        mov     eax, [esi + 36]
        and     eax, 0xFF
        mov     [edi + 9], al

        ; ---- bytes 10-11: zero while the checksum is computed ----
        mov     word [edi + 10], 0

        ; ---- bytes 12-15: source, bytes 16-19: destination ----
        ; Octets are single bytes in the struct, so straight copies.
        mov     al, [esi + 44]
        mov     [edi + 12], al
        mov     al, [esi + 45]
        mov     [edi + 13], al
        mov     al, [esi + 46]
        mov     [edi + 14], al
        mov     al, [esi + 47]
        mov     [edi + 15], al

        mov     al, [esi + 48]
        mov     [edi + 16], al
        mov     al, [esi + 49]
        mov     [edi + 17], al
        mov     al, [esi + 50]
        mov     [edi + 18], al
        mov     al, [esi + 51]
        mov     [edi + 19], al

        ; ---- checksum, over the finished header ----
        ; ip_checksum preserves ebx, esi, edi, and ebp, so edi still
        ; points at the header when it returns. Its answer is in ax.
        push    dword 20                ; len
        push    edi                     ; hdr
        call    _ip_checksum
        add     esp, 8                  ; the two arguments we pushed
        mov     [edi + 10], ah          ; checksum high byte first
        mov     [edi + 11], al

        popa
        mov     eax, 0
        leave
        ret
