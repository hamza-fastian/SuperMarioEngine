; FILE PURPOSE: Sprite drawing and low-level graphics routines for game characters and objects.

; ----------------------------------------------------------------------
; draw_all_enemies
; Purpose  : Draw every active enemy / shell that is on screen (camera applied).
; Inputs   : enemies table, camera_x
; Outputs  : pixels in frame buffer
; Registers changed: AX, CX, SI, DI, BX, flags
; ----------------------------------------------------------------------
draw_all_enemies:
    mov di, enemies
    mov cx, MAX_ENEMIES
.loop:
    cmp byte [di + 0], EN_NONE
    jne .active
    jmp near .next
.active:
    mov ax, [di + 2]
    sub ax, [camera_x]
    cmp ax, -16
    jge .chk_r
    jmp near .next
.chk_r:
    cmp ax, 320
    jl .pos_ok
    jmp near .next
.pos_ok:
    mov [draw_x], ax
    mov ax, [di + 5]
    mov [draw_y], ax

    mov byte [flip_x], 0
    cmp byte [di + 14], 0
    jle .dir_set
    mov byte [flip_x], 1
.dir_set:
    cmp byte [di + 0], EN_GOOMBA
    jne .koopa

    cmp byte [di + 1], ES_FLAT
    je .g_flat
    test byte [di + 13], 04h
    jnz .g_walk2
    mov si, spr_goomba_0
    jmp .draw_e
.g_walk2:
    mov si, spr_goomba_1
    jmp .draw_e
.g_flat:
    mov si, spr_goomba_flat
    mov byte [flip_x], 0
    jmp .draw_e

.koopa:
    mov al, [di + 1]
    cmp al, ES_SHELL_IDLE
    je .k_shell
    cmp al, ES_SHELL_MOVE
    je .k_shell_spin
    test byte [di + 13], 04h
    jnz .k_walk2
    mov si, spr_koopa_0
    jmp .draw_e
.k_walk2:
    mov si, spr_koopa_1
    jmp .draw_e
.k_shell_spin:
    test byte [di + 13], 02h
    jnz .k_shell_alt
.k_shell:
    mov si, spr_koopa_shell
    mov byte [flip_x], 0
    jmp .draw_e
.k_shell_alt:
    mov si, spr_koopa_shell2
    mov byte [flip_x], 0

.draw_e:
    push cx
    push di
    mov bx, 16
    call blit_sprite_clipped
    pop di
    pop cx

.next:
    add di, ENEMY_STRUCT_SZ
    dec cx
    jz .done
    jmp near .loop
.done:
    ret

;----------------------------------------
; ----------------------------------------------------------------------
; draw_mario_sprite
; Purpose  : Draw Mario (form, pose, mirroring, blinking while invulnerable).
; Inputs   : player_*, power_state, invuln_timer
; Outputs  : pixels in frame buffer
; Registers changed: AX, BX, SI, flags
; ----------------------------------------------------------------------
draw_mario_sprite:
    cmp byte [invuln_timer], 0
    je .visible
    test byte [invuln_timer], 02h
    jz .visible
    ret

.visible:
    mov ax, [player_x]
    sub ax, [camera_x]
    mov [draw_x], ax
    mov ax, [player_y]
    mov [draw_y], ax

    mov byte [flip_x], 0
    cmp byte [facing_dir], 0
    jge .dir_ok
    mov byte [flip_x], 1
.dir_ok:
    cmp byte [game_state], ST_DYING
    je .small_die

    cmp byte [power_state], 1
    je .super_mario

    mov al, [mario_anim]
    cmp al, 0
    je .sm_stand
    cmp al, 1
    je .sm_walk1
    cmp al, 2
    je .sm_walk2
    cmp al, 3
    je .sm_walk1
    mov si, spr_mario_s_jump
    jmp .blit_sm
.sm_stand:
    mov si, spr_mario_s_stand
    jmp .blit_sm
.sm_walk1:
    mov si, spr_mario_s_walk1
    jmp .blit_sm
.sm_walk2:
    mov si, spr_mario_s_walk2
    jmp .blit_sm
.small_die:
    mov si, spr_mario_s_die
    mov byte [flip_x], 0
.blit_sm:
    mov bx, 16
    call blit_sprite_clipped
    ret
.super_mario:
    mov al, [mario_anim]
    cmp al, 0
    je .bg_stand
    cmp al, 1
    je .bg_walk1
    cmp al, 2
    je .bg_walk2
    cmp al, 3
    je .bg_walk1
    mov si, spr_mario_b_jump
    jmp .blit_bg
.bg_stand:
    mov si, spr_mario_b_stand
    jmp .blit_bg
.bg_walk1:
    mov si, spr_mario_b_walk1
    jmp .blit_bg
.bg_walk2:
    mov si, spr_mario_b_walk2
.blit_bg:
    mov bx, 32
    call blit_sprite_clipped
    ret
;----------------------------------------------------------
; ----------------------------------------------------------------------
; blit_sprite_clipped
; Purpose  : DrawSprite: draw a 16-wide sprite with transparency (colour 0), mirroring and clipping on all edges.
; Inputs   : SI = bitmap, BX = height, draw_x, draw_y, flip_x
; Outputs  : pixels in frame buffer
; Registers changed: none (all saved), flags
; ----------------------------------------------------------------------
blit_sprite_clipped:
    push ax
    push bx
    push cx
    push dx
    push si
    push di
    push es

    mov ax, [buffer_seg]
    mov es, ax

    mov [spr_h], bx
    mov [spr_ptr], si
    mov word [spr_row_idx], 0

.row_loop:
    mov ax, [spr_row_idx]
    cmp ax, [spr_h]
    jae .done

    mov dx, [draw_y]
    add dx, ax
    cmp dx, HUD_H
    jl .next_row
    cmp dx, PLAY_BOTTOM_Y
    jge .done

    push ax
    mov ax, dx
    mov di, 320
    mul di
    mov di, ax
    pop ax

    mov bx, ax
    shl bx, 1
    shl bx, 1
    shl bx, 1
    shl bx, 1
    add bx, [spr_ptr]

    xor cx, cx
.col_loop:
    cmp cx, 16
    jae .next_row

    mov ax, [draw_x]
    add ax, cx
    cmp ax, 0
    jl .next_col
    cmp ax, SCREEN_W
    jge .next_row

    push di
    add di, ax

    mov si, cx
    cmp byte [flip_x], 1
    jne .read_px
    mov si, 15
    sub si, cx
.read_px:
    mov al, [bx + si]
    or al, al
    jz .skip_px
    mov [es:di], al
.skip_px:
    pop di
.next_col:
    inc cx
    jmp .col_loop

.next_row:
    inc word [spr_row_idx]
    jmp .row_loop

.done:
    pop es
    pop di
    pop si
    pop dx
    pop cx
    pop bx
    pop ax
    ret

;----------------------------------------------------
; ----------------------------------------------------------------------
; blit_buffer
; Purpose  : Wait for vertical retrace, then copy the frame buffer to video memory with REP MOVSW.
; Inputs   : buffer_seg
; Outputs  : screen updated
; Registers changed: AX, CX, DX, SI, DI, flags (DS, ES saved)
; ----------------------------------------------------------------------
blit_buffer:
    mov dx, 03DAh
.wait_end:
    in al, dx
    test al, 08h
    jnz .wait_end
.wait_start:
    in al, dx
    test al, 08h
    jz .wait_start

    push ds
    push es
    mov ax, [buffer_seg]
    mov ds, ax
    mov ax, 0A000h
    mov es, ax
    xor si, si
    xor di, di
    mov cx, 32000
    rep movsw
    pop es
    pop ds
    ret
;----------------------------------

; ----------------------------------------------------------------------
; fill_rect
; Purpose  : FillRect(x,y,w,h,colour): fill a rectangle of the frame buffer.
; Inputs   : pushed in order x, y, w, h, colour (callee does RET 10)
; Outputs  : pixels in frame buffer
; Registers changed: none (all saved), flags
; ----------------------------------------------------------------------
fill_rect:
    push bp
    mov bp, sp
    push ax
    push bx
    push cx
    push dx
    push di
    push es

    mov ax, [buffer_seg]
    mov es, ax
    mov ax, [bp + 10]           ; y
    mov di, 320
    mul di
    add ax, [bp + 12]           ; + x
    mov di, ax
    mov al, [bp + 4]            ; colour
    mov bx, 320
    sub bx, [bp + 8]            ; BX = bytes to skip to the next row
    mov dx, [bp + 6]            ; height
    or dx, dx
    jz .out
.rloop:
    mov cx, [bp + 8]            ; width
    rep stosb
    add di, bx
    dec dx
    jnz .rloop
.out:
    pop es
    pop di
    pop dx
    pop cx
    pop bx
    pop ax
    pop bp
    ret 10
