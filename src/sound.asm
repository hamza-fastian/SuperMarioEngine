sound_tone:
    ; BX = frequency divisor
    ; CX = duration

    push ax
    push bx
    push cx
    push dx
    push si
    push di

    ; Configure PIT channel 2
    mov al, 0B6h
    out 43h, al

    mov ax, bx
    out 42h, al
    mov al, ah
    out 42h, al

    ; Turn speaker ON
    in al, 61h
    mov dl, al
    or al, 03h
    out 61h, al

    ; Sound duration
    mov si, cx

sound_delay_outer:
    mov di, 4000

sound_delay_inner:
    dec di
    jnz sound_delay_inner

    dec si
    jnz sound_delay_outer

    ; Restore speaker state
    mov al, dl
    out 61h, al

    pop di
    pop si
    pop dx
    pop cx
    pop bx
    pop ax
    ret


; Mario jumps
sound_jump:
    mov bx, 1989
    mov cx, 8
    call sound_tone
    ret


; Coin collected
sound_coin:
    mov bx, 994
    mov cx, 12
    call sound_tone
    ret


; Enemy stomped
sound_stomp:
    mov bx, 3977
    mov cx, 10
    call sound_tone
    ret


; Mario dies
sound_death:
    mov bx, 6629
    mov cx, 20
    call sound_tone
    ret


; Game over
sound_gameover:
    mov bx, 3977
    mov cx, 15
    call sound_tone

    mov bx, 6629
    mov cx, 25
    call sound_tone
    ret