; nasm -f elf64 my_printf.asm && g++ -g -m64 my_printf.o test.cpp -o test -o test

extern printf
default rel
global my_printf

section .text

%macro FLUSH_BUFFER 0
    cmp     qword [rel buf_size], 0
    je      %%skip_flush
    mov     rax, 1
    mov     rdi, 1
    lea     rsi, [rel buffer]
    mov     rdx, [rel buf_size]
    syscall
    add     r15, [rel buf_size]
    mov     qword [rel buf_size], 0
%%skip_flush:
%endmacro
// nop/ nop nop
%macro BUF_PUTC 1
    push    rsi
    mov     rsi, [rel buf_size]
    cmp     rsi, BUFFER_CAP
    jae     %%flush
    lea     rdi, [rel buffer]
    add     rdi, rsi
    mov     byte [rdi], %1
    inc     qword [rel buf_size]
    jmp     %%skip_flush
%%flush:
    FLUSH_BUFFER
    lea     rdi, [rel buffer]
    mov     byte [rdi], %1
    mov     qword [rel buf_size], 1
%%skip_flush:
    pop     rsi
%endmacro

%macro BUF_PUTS 2
    mov     rcx, %2
    mov     rsi, %1
%%next_char:
    test    rcx, rcx
    jz      %%done
    movzx   r8, byte [rsi]
    BUF_PUTC r8b
    inc     rsi
    dec     rcx
    jmp     %%next_char
%%done:
%endmacro

my_printf:
    push    rbp
    mov     rbp, rsp

    ; callee-saved regs
    push    rbx
    push    r12
    push    r13
    push    r14
    push    r15

    ; integer regs (rdi, rsi, rdx, rcx, r8, r9)
    push    r9
    push    r8
    push    rcx
    push    rdx
    push    rsi
    push    rdi

    ; al (count of SSE args)
    movzx   rax, al
    push    rax

    sub     rsp, 8 * 16

    ; xmm regs
    movdqu  [rsp + 0 * 16], xmm0
    movdqu  [rsp + 1 * 16], xmm1
    movdqu  [rsp + 2 * 16], xmm2
    movdqu  [rsp + 3 * 16], xmm3
    movdqu  [rsp + 4 * 16], xmm4
    movdqu  [rsp + 5 * 16], xmm5
    movdqu  [rsp + 6 * 16], xmm6
    movdqu  [rsp + 7 * 16], xmm7

    lea     rbx, [rsp + 8 * 16 + 8]     ; rbx = ptr to saved integer args
    lea     r11, [rbp + 16]             ; r11 = ptr to stack args
    mov     r12, rdi                    ; r12 = format string
    xor     r13, r13                    ; r13 = int counter
    xor     r14, r14                    ; r14 = float counter
    xor     r15, r15                    ; r15 = total chars output
    
    mov     qword [rel buf_size], 0

parse_loop:
    mov     al, [r12]
    test    al, al
    jz      done

    cmp     al, '%'
    jne     .print_literal

    inc     r12
    mov     al, [r12]
    test    al, al
    jz      done

    mov     [rel temp_char], al

    movzx   rax, al
    sub     al, ' '
    cmp     al, 90
    ja      unknown_spec

    lea     r10, [rel spec_table]
    mov     rdx, [r10 + rax * 8]
    add     r10, rdx
    jmp     r10

.print_literal:
    BUF_PUTC al
    inc     r12
    jmp     parse_loop

unknown_spec:
    BUF_PUTC '%'
    mov     al, [rel temp_char]
    BUF_PUTC al
    inc     r12
    jmp     parse_loop


spec_d:
spec_i:
    call    get_next_int_arg
    mov     rsi, rax
    call    print_int_buffered
    inc     r12
    jmp     parse_loop

spec_u:
    call    get_next_int_arg
    mov     rsi, rax
    call    print_unsigned_buffered
    inc     r12
    jmp     parse_loop

spec_X:
    mov     byte [rel hex_case], 1
    call    get_next_int_arg
    mov     rsi, rax
    call    print_hex_buffered
    inc     r12
    jmp     parse_loop

spec_x:
    mov     byte [rel hex_case], 0
    call    get_next_int_arg
    mov     rsi, rax
    call    print_hex_buffered
    inc     r12
    jmp     parse_loop

spec_o:
    call    get_next_int_arg
    mov     rsi, rax
    call    print_oct_buffered
    inc     r12
    jmp     parse_loop

spec_b:
    call    get_next_int_arg
    mov     rsi, rax
    call    print_bin_buffered
    inc     r12
    jmp     parse_loop

spec_c:
    call    get_next_int_arg
    BUF_PUTC al
    inc     r12
    jmp     parse_loop

spec_s:
    call    get_next_int_arg
    mov     rdi, rax
    test    rdi, rdi
    jz      .null_string
    call    print_str_buffered
    inc     r12
    jmp     parse_loop

.null_string:
    lea     rsi, [rel null_str]
    mov     rcx, 6
    BUF_PUTS rsi, rcx
    inc     r12
    jmp     parse_loop

spec_p:
    call    get_next_int_arg
    test    rax, rax
    je      .null_string
    lea     rsi, [rel ox_str]
    mov     rcx, 2
    BUF_PUTS rsi, rcx
    mov     rsi, rax
    call    print_hex_buffered
    inc     r12
    jmp     parse_loop

.null_string:
    lea     rsi, [rel null_str]
    mov     rcx, 6
    BUF_PUTS rsi, rcx
    inc     r12
    jmp     parse_loop

spec_percent:
    BUF_PUTC '%'
    inc     r12
    jmp     parse_loop

spec_f:
    call    get_next_float_arg
    movq    xmm0, rax
    call    print_double_buffered
    inc     r12
    jmp     parse_loop

done:
    FLUSH_BUFFER
    
    movdqu  xmm0, [rsp + 0 * 16]
    movdqu  xmm1, [rsp + 1 * 16]
    movdqu  xmm2, [rsp + 2 * 16]
    movdqu  xmm3, [rsp + 3 * 16]
    movdqu  xmm4, [rsp + 4 * 16]
    movdqu  xmm5, [rsp + 5 * 16]
    movdqu  xmm6, [rsp + 6 * 16]
    movdqu  xmm7, [rsp + 7 * 16]

    add     rsp, 8 * 16

    pop     rax
    pop     rdi
    pop     rsi
    pop     rdx
    pop     rcx
    pop     r8
    pop     r9
    pop     r15
    pop     r14
    pop     r13
    pop     r12
    pop     rbx
    pop     rbp
    
    ; mov     rax, r15
    pop     r15
    mov     [temp_ip], r15

    call    printf wrt ..plt

    mov     r15, [temp_ip]
    push    r15

    mov rax, 0 
        
    ret

get_next_int_arg:
    cmp     r13, 5
    jae     .from_stack_int
    mov     rax, [rbx + r13 * 8 + 8]
    inc     r13
    ret
.from_stack_int:
    mov     rax, [r11]
    add     r11, 8
    inc     r13
    ret

get_next_float_arg:
    cmp     r14, 8
    jae     .from_stack_float
    shl     r14, 4
    mov     rax, [rsp + r14 + 8]
    shr     r14, 4
    inc     r14
    ret
.from_stack_float:
    mov     rax, [r11]
    add     r11, 8
    inc     r14
    ret


convert_number_decimal:
    push    rbx
    push    r12
    mov     r12, rsp
    sub     rsp, 32
    mov     rbx, rsp
    add     rbx, 31
    
    test    rax, rax
    jnz     .next_digit
    mov     byte [rbx], '0'
    dec     rbx
    jmp     .done
    
.next_digit:
    xor     rdx, rdx
    mov     rcx, 10
    div     rcx
    add     dl, '0'
    mov     [rbx], dl
    dec     rbx
    test    rax, rax
    jnz     .next_digit
    
.done:
    mov     rsi, rbx
    mov     rdx, rsp
    add     rdx, 32
    sub     rdx, rbx
    
    mov     rsp, r12
    pop     r12
    pop     rbx
    ret


convert_number_power2:
    push    rbx
    push    r12
    push    r13
    
    mov     r12, rsp
    sub     rsp, 64
    mov     rbx, rsp
    add     rbx, 63

    test    rax, rax
    jnz     .next_digit
    dec     rbx
    mov     byte [rbx], '0'
    jmp     .done
    
.next_digit:
    mov     rdx, rax
    mov     r13, 1                  ; and rdx, (1 << rcx) - 1
    shl     r13, cl
    dec     r13
    and     rdx, r13
    
    cmp     cl, 4
    je     .use_hex_chars
    add     dl, '0'    
    jmp     .store_digit
    
.use_hex_chars:
    mov     dl, [r10 + rdx]
    
.store_digit:
    mov     [rbx], dl
    dec     rbx
    
    shr     rax, cl
    test    rax, rax
    jnz     .next_digit
    
.done:
    mov     rsi, rbx
    mov     rdx, r12
    sub     rdx, rbx
    mov     rsp, r12
    pop     r13
    pop     r12
    pop     rbx
    ret


print_unsigned_buffered:
    mov     rax, rsi
    call    convert_number_decimal
    BUF_PUTS rsi, rdx
    ret

print_hex_buffered:
    mov     rax, rsi
    mov     cl, 4
    cmp     byte [rel hex_case], 0
    je      .use_lower
    lea     r10, [rel hex_chars_upper]
    jmp     .call_convert
.use_lower:
    lea     r10, [rel hex_chars_lower]
.call_convert:
    call    convert_number_power2
    BUF_PUTS rsi, rdx
    ret

print_oct_buffered:
    mov     rax, rsi
    mov     cl, 3
    call    convert_number_power2
    BUF_PUTS rsi, rdx
    ret

print_bin_buffered:
    mov     rax, rsi
    mov     cl, 1
    call    convert_number_power2
    BUF_PUTS rsi, rdx
    ret

print_int_buffered:
    mov     eax, esi 
    test    eax, eax
    jns     .positive
    push    rax
    BUF_PUTC '-'
    pop     rax
    neg     eax
.positive:
    call    convert_number_decimal
    BUF_PUTS rsi, rdx
    ret


print_double_buffered:
    push    rbx
    push    rcx
    push    r8
    push    r12
    push    r13
    push    r14
    push    r15
    
    sub     rsp, 16
    movsd   [rsp], xmm0 

    mov     rax, [rsp]
    mov     rcx, rax
    
    shr     rcx, 52
    and     rcx, 0x7FF
    
    mov     rdx, rax
    mov     r8, 0xFFFFFFFFFFFFF
    and     rdx, r8

    cmp     rcx, 0x7FF
    jne     .normal_number
    
    test    rdx, rdx
    jnz     .is_nan   
    
.is_inf:
    test    rax, rax
    jns     .inf_positive
    BUF_PUTC '-'
.inf_positive:
    lea     rsi, [rel inf_str]
    mov     rcx, 4
    BUF_PUTS rsi, rcx
    jmp     .done
    
.is_nan:
    lea     rsi, [rel nan_str]
    mov     rcx, 4
    BUF_PUTS rsi, rcx
    jmp     .done
    
.normal_number:
    test    rax, rax
    jns     .positive
    BUF_PUTC '-'
    mov     rcx, 0x8000000000000000
    xor     rax, rcx
    mov     [rsp], rax
    
.positive:
    movsd   xmm0, [rsp]
    mov     r14, 6 
    
    lea     rbx, [rel prec_round]
    movsd   xmm1, [rbx + r14 * 8]
    addsd   xmm0, xmm1
    
    cvttsd2si rax, xmm0             ; integer part
    mov     rsi, rax
    call    print_int_buffered
    
    BUF_PUTC '.'
    
    movsd   xmm0, [rsp]             ; fractional part
    xorps   xmm1, xmm1
    cvttsd2si rax, xmm0 
    cvtsi2sd xmm1, rax
    subsd   xmm0, xmm1 
    
    lea     rbx, [rel ten_pow]
    movsd   xmm1, [rbx + r14 * 8]
    mulsd   xmm0, xmm1
    cvttsd2si rax, xmm0
    
    mov     rcx, r14
    mov     rbx, 10
    mov     r12, rsp
    sub     rsp, 32
    mov     r13, rsp
    add     r13, 31
    
    test    rax, rax
    jnz     .digits_loop
    
    mov     byte [r13], '0'
    dec     r13
    dec     rcx
    jmp     .pad_zeros
    
.digits_loop:
    xor     rdx, rdx
    div     rbx
    add     dl, '0'
    mov     [r13], dl
    dec     r13
    dec     rcx
    test    rax, rax
    jnz     .digits_loop
    
.pad_zeros:
    test    rcx, rcx
    jz      .print_fraction
    mov     byte [r13], '0'
    dec     r13
    dec     rcx
    jmp     .pad_zeros
    
.print_fraction:
    inc     r13
    mov     rsi, r13
    mov     rdx, r14
    BUF_PUTS rsi, rdx
    mov     rsp, r12
    
.done:
    add     rsp, 16
    pop     r15
    pop     r14
    pop     r13
    pop     r12
    pop     r8
    pop     rcx
    pop     rbx
    ret


print_str_buffered:
    push    rbx
    push    r12
    mov     rbx, rdi
    xor     rax, rax
.next_char:
    mov     cl, [rdi]
    test    cl, cl
    jz      .done
    inc     rax
    inc     rdi
    jmp     .next_char
.done:
    test    rax, rax
    jz      .skip_buf_puts
    mov     rsi, rbx
    mov     rdx, rax
    BUF_PUTS rsi, rdx
.skip_buf_puts:
    pop     r12
    pop     rbx
    ret



section .rodata
align 8
spec_table:
    times 5 dq unknown_spec - spec_table
    dq spec_percent - spec_table
    times ('X' - '%' - 1) dq unknown_spec - spec_table
    dq spec_X - spec_table
    times ('b' - 'X' - 1) dq unknown_spec - spec_table
    dq spec_b - spec_table
    dq spec_c - spec_table
    dq spec_d - spec_table
    dq unknown_spec - spec_table
    dq spec_f - spec_table
    times ('o' - 'f' - 1) dq unknown_spec - spec_table
    dq spec_o - spec_table
    dq spec_p - spec_table
    times ('s' - 'p' - 1) dq unknown_spec - spec_table
    dq spec_s - spec_table
    times ('u' - 's' - 1) dq unknown_spec - spec_table
    dq spec_u - spec_table
    times ('x' - 'u' - 1) dq unknown_spec - spec_table
    dq spec_x - spec_table

hex_chars_lower:  db "0123456789abcdef"
hex_chars_upper:  db "0123456789ABCDEF"
null_str:   db "(null)"
ox_str:     db "0x"
inf_str     db "inf", 0
nan_str     db "nan", 0

align 8
neg_zero:       dq 0x8000000000000000

ten_pow:        dq 1.0, 10.0, 100.0, 1000.0, 10000.0
                dq 100000.0, 1000000.0, 10000000.0
                dq 100000000.0, 1000000000.0

prec_round: dq 0.5, 0.05, 0.005, 0.0005, 0.00005
                dq 0.000005, 0.0000005, 0.00000005
                dq 0.000000005, 0.0000000005



section .bss
align 16
BUFFER_CAP equ 4096
buffer:     resb BUFFER_CAP
buf_size:   resq 1
temp_char:  resb 1
temp_ip:    resq 1
hex_case:    resb 1



section .note.GNU-stack noalloc noexec nowrite progbits