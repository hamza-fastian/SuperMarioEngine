; FILE PURPOSE: Draws the heads-up display, including score, coins, world, time, lives, and health.
; ----------------------------------------------------------------------
; draw_hud
; Purpose  : Draw the HUD strip: SCORE, COINS, WORLD, TIME, LIVES, HEALTH hearts.
; Inputs   : game data
; Outputs  : pixels
; Registers changed: AX, BX, CX, DX, SI, flags
; ----------------------------------------------------------------------
draw_hud:
    xor ax, ax
    push ax                     ; x = 0
    push ax                     ; y = 0
    mov ax, 320
    push ax                     ; width
    mov ax, 16
    push ax                     ; height
    mov ax, 31
    push ax                     ; colour
    call fill_rect

    mov dh, 0
    mov bl, 25
    mov dl, 1
    mov si, hud_lbl_score
    call print_at_color
    mov dl, 8
    mov si, hud_lbl_coins
    call print_at_color
    mov dl, 14
    mov si, hud_lbl_world
    call print_at_color
    mov dl, 20
    mov si, hud_lbl_time
    call print_at_color
    mov dl, 26
    mov si, hud_lbl_lives
    call print_at_color
    mov dl, 32
    mov si, hud_lbl_health
    call print_at_color

    mov dh, 1
    mov dl, 1
    mov bl, 8
    call draw_score_6digit

    mov dh, 1
    mov dl, 8
    mov bl, 8
    mov si, hud_val_x
    call print_at_color
    mov dh, 1
    mov dl, 9
    mov bl, 8
    xor ax, ax
    mov al, [coins]
    mov cx, 2
    call draw_uint_padded

    mov dh, 1
    mov dl, 14
    mov bl, 8
    mov si, hud_val_world
    call print_at_color

    mov ax, [game_seconds]
    cmp ax, 100
    jae .draw_time_normal
    test byte [global_frame], 08h
    jnz .skip_time_blink
    mov bl, 9
    jmp .draw_time_val
.draw_time_normal:
    mov bl, 8
.draw_time_val:
    mov dh, 1
    mov dl, 20
    mov cx, 3
    call draw_uint_padded
.skip_time_blink:

    mov dh, 1
    mov dl, 26
    mov bl, 8
    mov si, hud_val_x
    call print_at_color

    mov dh, 1
    mov dl, 27
    mov bl, 8
    xor ax, ax
    mov al, [lives]
    mov cx, 1
    cmp al, 10
    jb .draw_lives
    mov cx, 2
.draw_lives:
    call draw_uint_padded

    mov word [draw_x], 256
    mov word [draw_y], 8
    mov si, spr_heart_full
    cmp byte [game_state], ST_DYING
    jne .draw_h1
    mov si, spr_heart_empty
.draw_h1:
    call blit_8x8_hud

    mov word [draw_x], 266
    mov word [draw_y], 8
    mov si, spr_heart_empty
    cmp byte [power_state], 1
    jne .draw_h2
    mov si, spr_heart_full
.draw_h2:
    call blit_8x8_hud
    ret

; ----------------------------------------------------------------------
; blit_8x8_hud
; Purpose  : Draw an 8x8 icon (heart) into the frame buffer.
; Inputs   : SI = bitmap, draw_x, draw_y
; Outputs  : pixels
; Registers changed: none (all saved), flags
; ----------------------------------------------------------------------
blit_8x8_hud:
    push ax
    push cx
    push dx
    push si
    push di
    push es

    mov ax, [buffer_seg]
    mov es, ax

    mov ax, [draw_y]
    mov di, 320
    mul di
    add ax, [draw_x]
    mov di, ax

    mov dx, 8
.rloop:
    mov cx, 8
.cloop:
    lodsb
    or al, al
    jz .skip
    mov [es:di], al
.skip:
    inc di
    loop .cloop
    add di, 312
    dec dx
    jnz .rloop

    pop es
    pop di
    pop si
    pop dx
    pop cx
    pop ax
    ret

; ----------------------------------------------------------------------
; draw_uint_padded
; Purpose  : Print AX as a zero-padded decimal number (repeated division by 10).
; Inputs   : AX = value, CX = digits, DH = row, DL = column, BL = colour
; Outputs  : text in frame buffer
; Registers changed: none (all saved), flags
; ----------------------------------------------------------------------
draw_uint_padded:
    push ax
    push bx
    push cx
    push dx
    push si
    push di

    mov [num_row], dh
    mov [num_col], dl
    mov [num_color], bl

    mov di, num_buf
    add di, cx
    mov byte [di], 0
    dec di

    mov bx, 10
.div_loop:
    xor dx, dx
    div bx
    add dl, '0'
    mov [di], dl
    dec di
    loop .div_loop

    mov dh, [num_row]
    mov dl, [num_col]
    mov bl, [num_color]
    mov si, num_buf
    call print_at_color

    pop di
    pop si
    pop dx
    pop cx
    pop bx
    pop ax
    ret

; ----------------------------------------------------------------------
; draw_score_6digit
; Purpose  : Print the 32-bit score as 6 digits (32-bit division by 10).
; Inputs   : score_hi:score_lo, DH = row, DL = column, BL = colour
; Outputs  : text in frame buffer
; Registers changed: none (all saved), flags
; ----------------------------------------------------------------------
draw_score_6digit:
    push ax
    push bx
    push cx
    push dx
    push si
    push di

    mov [num_row], dh
    mov [num_col], dl
    mov [num_color], bl

    mov ax, [score_lo]
    mov dx, [score_hi]
    mov di, num_buf + 6
    mov byte [di], 0
    dec di
    mov cx, 6
    mov bx, 10

.div32_loop:
    push cx
    mov cx, ax
    mov ax, dx
    xor dx, dx
    div bx
    xchg ax, cx
    div bx
    add dl, '0'
    mov [di], dl
    dec di
    mov dx, cx
    pop cx
    loop .div32_loop

    mov dh, [num_row]
    mov dl, [num_col]
    mov bl, [num_color]
    mov si, num_buf
    call print_at_color

    pop di
    pop si
    pop dx
    pop cx
    pop bx
    pop ax
    ret

