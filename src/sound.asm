; FILE PURPOSE: sound.asm - sound effects.
;
; A sound is started with sound_start and then counted down one frame at a
; time by sound_update (called once per frame from main_loop). Nothing here
; waits or spins, so the game never freezes while a sound plays and the
; length of a sound is the same on every CPU speed (it is measured in frames).

; Variables (sound_frames, sound_next_div, sound_next_frames) live in data.asm.

; ----------------------------------------------------------------------
; sound_start
; Purpose  : Program PIT channel 2 and switch the speaker on.
; Inputs   : BX = PIT divisor (1193182 / frequency), CL = length in frames
; Outputs  : sound_frames
; Registers changed: none (AX saved), flags
; ----------------------------------------------------------------------
sound_start:
    push ax
    mov word [sound_next_div], 0    ; a new sound cancels anything queued
    mov al, 0B6h                    ; channel 2, lo/hi byte, mode 3 (square wave)
    out 43h, al
    mov ax, bx
    out 42h, al
    mov al, ah
    out 42h, al
    in al, 61h
    or al, 03h                      ; gate channel 2 + speaker data on
    out 61h, al
    mov [sound_frames], cl
    pop ax
    ret

; ----------------------------------------------------------------------
; sound_update
; Purpose  : Called once per frame: count the current tone down, then start
;            the queued tone or switch the speaker off.
; Inputs   : sound_frames, sound_next_*
; Outputs  : speaker state
; Registers changed: none (AX, BX, CX saved), flags
; ----------------------------------------------------------------------
sound_update:
    cmp byte [sound_frames], 0
    je .done
    dec byte [sound_frames]
    jnz .done
    push ax
    push bx
    push cx
    mov bx, [sound_next_div]
    or bx, bx
    jz .silence
    mov cl, [sound_next_frames]
    call sound_start                ; also clears the queue
    jmp .out
.silence:
    call sound_off
.out:
    pop cx
    pop bx
    pop ax
.done:
    ret

; ----------------------------------------------------------------------
; sound_off
; Purpose  : Switch the speaker off immediately and drop any queued tone.
; Inputs   : none
; Outputs  : speaker off
; Registers changed: none (AX saved), flags
; ----------------------------------------------------------------------
sound_off:
    push ax
    in al, 61h
    and al, 0FCh
    out 61h, al
    mov byte [sound_frames], 0
    mov word [sound_next_div], 0
    pop ax
    ret

; Mario jumps (~600 Hz, 2 frames)
sound_jump:
    push bx
    push cx
    mov bx, 1989
    mov cl, 2
    call sound_start
    pop cx
    pop bx
    ret

; Coin collected (~1200 Hz, 3 frames)
sound_coin:
    push bx
    push cx
    mov bx, 994
    mov cl, 3
    call sound_start
    pop cx
    pop bx
    ret

; Enemy stomped (~300 Hz, 2 frames)
sound_stomp:
    push bx
    push cx
    mov bx, 3977
    mov cl, 2
    call sound_start
    pop cx
    pop bx
    ret

; Mario dies (~180 Hz, 6 frames)
sound_death:
    push bx
    push cx
    mov bx, 6629
    mov cl, 6
    call sound_start
    pop cx
    pop bx
    ret

; Game over: two tones (~300 Hz then ~180 Hz)
sound_gameover:
    push bx
    push cx
    mov bx, 3977
    mov cl, 5
    call sound_start
    mov word [sound_next_div], 6629
    mov byte [sound_next_frames], 8
    pop cx
    pop bx
    ret
