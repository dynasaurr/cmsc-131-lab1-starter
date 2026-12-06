;
; checksum.asm - the one's complement internet checksum.
;
; This is your starting point. It assembles and links as-is, so the build
; works before you write any code. Right now it always returns 0, which
; makes every header decode as VALID. The decode path sums the header as it
; stands and tests for zero, so a routine that returns 0 says "valid" for
; everything. Your job is to replace that with the sum described below.
;
; The contract, from driver.c:
;
;       int len                   [ebp+12]
;       unsigned char *hdr        [ebp+8]
;
; Sum len bytes of hdr as len/2 16-bit big-endian words into a 32-bit
; accumulator. Fold the carries until the result fits in 16 bits. Return
; the one's complement of that in ax. The manual's worked example is the
; test. Zero the checksum field, sum the sample header, and you must get
; 0x9CBC.
;
; The decode path calls this over the header as it stands, checksum field
; included. A valid header returns 0 and an invalid one does not. The
; encode path calls it over a header whose checksum field you wrote as zero.
; One routine serves both uses. You don't need to know which one called
; you.
;
; Do not clobber ebx, esi, edi, or ebp. C assumes they survive your call.
;

; Windows C puts a leading underscore on every exported name. Linux C does
; not. The Makefile passes -d ELF_TYPE on Linux. This block then respells
; the names below to match. asm_io.inc does the same for _asm_main in the
; bootcamp blocks. Leave this block alone.
%ifdef ELF_TYPE
  %define _ip_checksum ip_checksum
  section .note.GNU-stack noalloc noexec nowrite progbits
%endif

segment .text
        global  _ip_checksum
_ip_checksum:
        enter   2,0
        pusha

        ; esi walks through the header; ecx counts the remaining bytes.
        ; ebx is the 32-bit accumulator, because it can hold carry bits.
        mov     esi, [ebp+8]
        mov     ecx, [ebp+12]
        xor     ebx, ebx

sum_words:
        ; Build one 16-bit network-order word: high byte first, low byte
        ; second. This avoids a native 16-bit load reversing the bytes.
        movzx   eax, byte [esi]
        shl     eax, 8
        movzx   edx, byte [esi+1]
        or      eax, edx

        add     ebx, eax
        add     esi, 2
        sub     ecx, 2
        jnz     sum_words

        ; Fold the 32-bit sum until only 16 bits remain. Each pass moves
        ; the carry (high 16 bits) into the low 16 bits. The loop handles
        ; vectors that need more than one end-around carry.
fold_sum:
        mov     eax, ebx
        mov     edx, eax
        shr     edx, 16
        and     eax, 0xFFFF
        add     eax, edx
        mov     ebx, eax
        cmp     ebx, 0xFFFF
        ja      fold_sum

        ; One's complement the 16-bit sum. Save it in the enter frame
        ; because popa restores eax and would otherwise erase the answer.
        not     ax
        mov     [ebp-2], ax

        popa
        movzx   eax, word [ebp-2]
        leave
        ret
