; FILE PURPOSE: timer.asm - 24 FPS timer.
; ----------------------------------------------------------------------
; install_timer
; Purpose  : Save INT 08h, program the PIT for 24 Hz and install timer_irq.
; Inputs   : none
; Outputs  : old_int08_*, timer_installed
; Registers changed: AX, BX, DX, flags (DS, ES saved)
; ----------------------------------------------------------------------
install_timer:
    push ds
    push es
    mov ax, 3508h
    int 21h
    mov [old_int08_off], bx
    mov [old_int08_seg], es

    cli
    mov al, 36h
    out 43h, al
    mov ax, PIT_DIVISOR
    out 40h, al
    mov al, ah
    out 40h, al

    push cs
    pop ds
    mov dx, timer_irq
    mov ax, 2508h
    int 21h
    mov byte [timer_installed], 1
    sti
    pop es
    pop ds
    ret

; ----------------------------------------------------------------------
; restore_timer
; Purpose  : Restore the PIT rate (18.2 Hz) and the original INT 08h vector.
; Inputs   : timer_installed
; Outputs  : none
; Registers changed: AX, DX, flags (DS saved)
; ----------------------------------------------------------------------
restore_timer:
    cmp byte [timer_installed], 0
    je .done
    push ds
    cli
    mov al, 36h
    out 43h, al
    xor al, al
    out 40h, al
    out 40h, al

    mov dx, [old_int08_off]     ; read BOTH parts while DS is still our segment
    mov ax, [old_int08_seg]
    mov ds, ax                  ; only now switch DS to the old handler segment
    mov ax, 2508h
    int 21h
    sti
    pop ds
    mov byte [timer_installed], 0
.done:
    ret

; ----------------------------------------------------------------------
; timer_irq
; Purpose  : INT 08h handler: count a game tick; chain to the BIOS handler at 18.2 Hz so the DOS clock stays right.
; Inputs   : none
; Outputs  : pit_ticks
; Registers changed: none (AX saved)
; ----------------------------------------------------------------------
timer_irq:
    push ax
    inc word [cs:pit_ticks]
    add word [cs:pit_acc], PIT_DIVISOR
    jc .chain_bios
    mov al, 20h
    out 20h, al
    pop ax
    iret
.chain_bios:
    pop ax
    jmp far [cs:old_int08_off]

; ----------------------------------------------------------------------
; wait_frame_tick
; Purpose  : Sleep (HLT) until the tick counter changes: this sets the game speed.
; Inputs   : pit_ticks
; Outputs  : global_frame incremented
; Registers changed: AX, flags
; ----------------------------------------------------------------------
wait_frame_tick:
    mov ax, [pit_ticks]
.spin:
    hlt
    cmp ax, [pit_ticks]
    je .spin
    inc word [global_frame]
    ret
