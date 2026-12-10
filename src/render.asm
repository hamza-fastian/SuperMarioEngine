; FILE PURPOSE: render.asm - drawing and rendering.
; =========================================================================
; RENDER.ASM - camera, text, panels, scenery and world rendering
; (8086 only: shifts by CL, short conditional jumps)
; =========================================================================

; -------------------------------------------------------------------------
; ONE-WAY CAMERA SCROLLING
;   - camera stays at 0 until Mario reaches screen x = 160 (middle)
;   - after that camera follows Mario
;   - camera never scrolls back (only increases)
;   - camera stops at MAX_CAMERA_X (640) at the end of the level
; -------------------------------------------------------------------------
; ----------------------------------------------------------------------
; update_camera
; Purpose  : One-way scrolling camera (spec 5.3): follow Mario past screen x 160, never back, clamp at 640.
; Inputs   : player_x, camera_x
; Outputs  : camera_x
; Registers changed: AX, flags
; ----------------------------------------------------------------------
update_camera:
    mov ax, [player_x]
    sub ax, 160
    jle .done
    cmp ax, MAX_CAMERA_X
    jle .limit_ok
    mov ax, MAX_CAMERA_X
.limit_ok:
    cmp ax, [camera_x]
    jle .done
    mov [camera_x], ax
.done:
    ret

; -------------------------------------------------------------------------
; TEXT (BIOS 8x8 ROM font)
; -------------------------------------------------------------------------
; calc_text_di: DH = row, DL = column  ->  DI = row*8*320 + col*8
; ----------------------------------------------------------------------
; calc_text_di
; Purpose  : Text cell to frame-buffer offset.
; Inputs   : DH = row, DL = column
; Outputs  : DI = row*8*320 + col*8
; Registers changed: DI (AX, CX, DX saved)
; ----------------------------------------------------------------------
calc_text_di:
    push ax
    push cx
    push dx
    xor ax, ax
    mov al, dh
    mov cl, 3
    shl ax, cl
    mov di, 320
    mul di
    mov di, ax
    pop dx
    xor ax, ax
    mov al, dl
    shl ax, cl
    add di, ax
    pop cx
    pop ax
    ret

; print_core: SI = string (0 ended), DI = screen offset, BL = colour
; ----------------------------------------------------------------------
; print_core
; Purpose  : Print a 0-terminated string with the BIOS 8x8 font.
; Inputs   : SI = string, DI = offset, BL = colour
; Outputs  : pixels
; Registers changed: AX, CX, SI, DI, flags (DS, ES, BX saved)
; ----------------------------------------------------------------------
print_core:
    push ds
    push es
    push bx
    mov ax, [buffer_seg]
    mov es, ax
.char:
    lodsb
    or al, al
    jz .end
    push si
    push di
    xor ah, ah
    mov cl, 3
    shl ax, cl
    mov si, [font_off]
    add si, ax
    mov ax, [font_seg]
    mov ds, ax
    mov cx, 8
.row:
    lodsb
    mov ah, al
    push cx
    mov cx, 8
.px:
    shl ah, 1
    jnc .skip
    mov [es:di], bl
.skip:
    inc di
    loop .px
    pop cx
    add di, 312
    loop .row
    push cs
    pop ds
    pop di
    pop si
    add di, 8
    jmp .char
.end:
    pop bx
    pop es
    pop ds
    ret

; print_at_color: DH = row, DL = col, BL = colour, SI = string
; ----------------------------------------------------------------------
; print_at_color
; Purpose  : Print a string at a text cell.
; Inputs   : DH = row, DL = column, BL = colour, SI = string
; Outputs  : pixels
; Registers changed: none (all saved)
; ----------------------------------------------------------------------
print_at_color:
    push ax
    push cx
    push dx
    push si
    push di
    call calc_text_di
    call print_core
    pop di
    pop si
    pop dx
    pop cx
    pop ax
    ret

; print_shadowed: same as print_at_color, with a black drop shadow
; ----------------------------------------------------------------------
; print_shadowed
; Purpose  : Print a string with a black drop shadow.
; Inputs   : DH = row, DL = column, BL = colour, SI = string
; Outputs  : pixels
; Registers changed: none (all saved)
; ----------------------------------------------------------------------
print_shadowed:
    push ax
    push cx
    push dx
    push si
    push di
    push bx
    call calc_text_di
    push di
    push si
    add di, 321
    mov bl, 31
    call print_core
    pop si
    pop di
    pop bx
    call print_core
    pop di
    pop si
    pop dx
    pop cx
    pop ax
    ret

; -------------------------------------------------------------------------
; PANEL: AX = x, BX = y, CX = width, DX = height (gold frame, navy fill)
; -------------------------------------------------------------------------
; ----------------------------------------------------------------------
; draw_framed_panel
; Purpose  : Gold/navy framed panel built from three FillRect calls.
; Inputs   : AX = x, BX = y, CX = width, DX = height
; Outputs  : pixels
; Registers changed: none (all saved)
; ----------------------------------------------------------------------
draw_framed_panel:
    push ax
    push bx
    push cx
    push dx
    push si
    push di
    mov si, ax                  ; SI = x
    mov di, bx                  ; DI = y   (CX = width, DX = height)

    push si                     ; gold frame
    push di
    push cx
    push dx
    mov ax, 17
    push ax
    call fill_rect

    mov ax, si                  ; dark border
    add ax, 2
    push ax
    mov ax, di
    add ax, 2
    push ax
    mov ax, cx
    sub ax, 4
    push ax
    mov ax, dx
    sub ax, 4
    push ax
    mov ax, 4
    push ax
    call fill_rect

    mov ax, si                  ; navy fill
    add ax, 3
    push ax
    mov ax, di
    add ax, 3
    push ax
    mov ax, cx
    sub ax, 6
    push ax
    mov ax, dx
    sub ax, 6
    push ax
    mov ax, 33
    push ax
    call fill_rect

    pop di
    pop si
    pop dx
    pop cx
    pop bx
    pop ax
    ret

; -------------------------------------------------------------------------
; SCENERY
; -------------------------------------------------------------------------
; draw_cloud_cluster: draw_x / draw_y = top-left (3 tiles wide)
; ----------------------------------------------------------------------
; draw_cloud_cluster
; Purpose  : Draw a three-tile cloud.
; Inputs   : draw_x, draw_y
; Outputs  : pixels
; Registers changed: none (AX, BX, SI saved)
; ----------------------------------------------------------------------
draw_cloud_cluster:
    push ax
    push bx
    push si
    mov ax, [draw_x]
    push ax
    mov bx, 16
    mov byte [flip_x], 0
    mov si, spr_cloud_l
    call blit_sprite_clipped
    add word [draw_x], 16
    mov si, spr_cloud_m
    call blit_sprite_clipped
    add word [draw_x], 16
    mov si, spr_cloud_r
    call blit_sprite_clipped
    pop ax
    mov [draw_x], ax
    pop si
    pop bx
    pop ax
    ret

; draw_scenic_hill: draw_x = left edge, sits on the ground (title screen)
; ----------------------------------------------------------------------
; draw_scenic_hill
; Purpose  : Draw the title-screen hill.
; Inputs   : draw_x
; Outputs  : pixels
; Registers changed: none (AX, BX, SI saved)
; ----------------------------------------------------------------------
draw_scenic_hill:
    push ax
    push bx
    push si
    mov ax, [draw_x]
    push ax
    mov bx, 16
    mov byte [flip_x], 0
    mov word [draw_y], 128
    mov si, spr_hill_tl
    call blit_sprite_clipped
    add word [draw_x], 16
    mov si, spr_hill_tr
    call blit_sprite_clipped
    mov word [draw_y], 144
    mov si, spr_hill_br
    call blit_sprite_clipped
    sub word [draw_x], 16
    mov si, spr_hill_bl
    call blit_sprite_clipped
    pop ax
    mov [draw_x], ax
    pop si
    pop bx
    pop ax
    ret

; ----------------------------------------------------------------------
; draw_clouds
; Purpose  : Draw the visible clouds (camera applied).
; Inputs   : camera_x
; Outputs  : pixels
; Registers changed: AX, CX, DI, flags
; ----------------------------------------------------------------------
draw_clouds:
    mov di, cloud_positions
    mov cx, 6
.loop:
    mov ax, [di]
    sub ax, [camera_x]
    cmp ax, -48
    jle .next
    cmp ax, 320
    jge .next
    mov [draw_x], ax
    mov ax, [di + 2]
    mov [draw_y], ax
    call draw_cloud_cluster
.next:
    add di, 4
    loop .loop
    ret

; ----------------------------------------------------------------------
; draw_bushes
; Purpose  : Draw the visible bushes (camera applied).
; Inputs   : camera_x
; Outputs  : pixels
; Registers changed: AX, BX, CX, SI, DI, flags
; ----------------------------------------------------------------------
draw_bushes:
    mov di, bush_positions
    mov cx, 5
.loop:
    mov ax, [di]
    sub ax, [camera_x]
    cmp ax, -32
    jle .next
    cmp ax, 320
    jge .next
    mov [draw_x], ax
    mov word [draw_y], 147
    mov bx, 16
    mov byte [flip_x], 0
    mov si, spr_bush_l
    call blit_sprite_clipped
    add word [draw_x], 16
    mov si, spr_bush_r
    call blit_sprite_clipped
.next:
    add di, 2
    loop .loop
    ret

; -------------------------------------------------------------------------
; LEVEL TILES (only the columns that are on screen)
; -------------------------------------------------------------------------
; ----------------------------------------------------------------------
; draw_tiles
; Purpose  : Draw the 20 visible columns plus one partial column starting at camera_x/16.
; Inputs   : camera_x, work_level_map
; Outputs  : pixels
; Registers changed: AX, BX, CX, DX, SI, flags
; ----------------------------------------------------------------------
draw_tiles:
    mov ax, [camera_x]
    mov cl, 4
    shr ax, cl
    mov [vis_col_start], ax
    add ax, 20
    cmp ax, MAP_COLS - 1
    jle .end_ok
    mov ax, MAP_COLS - 1
.end_ok:
    mov [vis_col_end], ax
    mov word [cur_row], 1
.row_loop:
    mov ax, [vis_col_start]
    mov [cur_col], ax
.col_loop:
    call draw_one_tile
    inc word [cur_col]
    mov ax, [cur_col]
    cmp ax, [vis_col_end]
    jle .col_loop
    inc word [cur_row]
    cmp word [cur_row], MAP_ROWS
    jl .row_loop
    ret

; ----------------------------------------------------------------------
; draw_one_tile
; Purpose  : Draw a single map tile (animated for ? blocks and coins).
; Inputs   : cur_row, cur_col
; Outputs  : pixels
; Registers changed: AX, BX, CX, DX, SI, flags
; ----------------------------------------------------------------------
draw_one_tile:
    mov ax, [cur_row]
    mov bx, MAP_COLS
    mul bx
    add ax, [cur_col]
    mov bx, ax
    mov al, [work_level_map + bx]
    or al, al
    jz .none
    mov dl, al
    xor ah, ah
    mov bx, ax
    shl bx, 1
    mov si, [tile_sprite_table + bx]
    cmp dl, T_QBLOCK_COIN
    je .anim
    cmp dl, T_QBLOCK_MUSH
    je .anim
    cmp dl, T_COIN
    jne .place
.anim:
    mov ax, [global_frame]
    mov cl, 3
    shr ax, cl
    and ax, 3
    cmp ax, 3
    jne .frame_ok
    mov ax, 1
.frame_ok:
    mov cl, 8
    shl ax, cl
    add si, ax
.place:
    mov ax, [cur_col]
    mov cl, 4
    shl ax, cl
    sub ax, [camera_x]
    mov [draw_x], ax
    mov ax, [cur_row]
    shl ax, cl
    mov [draw_y], ax
    mov bx, 16
    mov byte [flip_x], 0
    call blit_sprite_clipped
.none:
    ret

; -------------------------------------------------------------------------
; FLAG + CASTLE (castle = world x 928..959)
; -------------------------------------------------------------------------
; ----------------------------------------------------------------------
; draw_flag_castle
; Purpose  : Draw the castle and the sliding flag.
; Inputs   : camera_x, flag_y
; Outputs  : pixels
; Registers changed: AX, BX, SI, flags
; ----------------------------------------------------------------------
draw_flag_castle:
    mov bx, 16
    mov byte [flip_x], 0

    mov ax, 928
    sub ax, [camera_x]
    mov [draw_x], ax
    mov word [draw_y], 112
    mov si, spr_battlement
    call blit_sprite_clipped
    add word [draw_x], 16
    call blit_sprite_clipped
    mov word [draw_y], 128
    mov si, spr_brick
    call blit_sprite_clipped
    sub word [draw_x], 16
    call blit_sprite_clipped
    mov word [draw_y], 144
    call blit_sprite_clipped
    add word [draw_x], 16
    call blit_sprite_clipped
    sub word [draw_x], 8
    mov si, spr_castle_door
    call blit_sprite_clipped

    mov ax, FLAGPOLE_X - 9
    sub ax, [camera_x]
    mov [draw_x], ax
    mov ax, [flag_y]
    mov [draw_y], ax
    mov si, spr_flag
    call blit_sprite_clipped
    ret

; -------------------------------------------------------------------------
; MUSHROOM, COIN POP-UP, BRICK DEBRIS
; -------------------------------------------------------------------------
; ----------------------------------------------------------------------
; draw_mushroom_obj
; Purpose  : Draw the mushroom when active and on screen.
; Inputs   : mush_*
; Outputs  : pixels
; Registers changed: AX, BX, SI, flags
; ----------------------------------------------------------------------
draw_mushroom_obj:
    cmp byte [mush_active], 0
    je .done
    mov ax, [mush_x]
    sub ax, [camera_x]
    cmp ax, -16
    jle .done
    cmp ax, 320
    jge .done
    mov [draw_x], ax
    mov ax, [mush_y]
    mov [draw_y], ax
    mov bx, 16
    mov byte [flip_x], 0
    mov si, spr_mushroom
    call blit_sprite_clipped
.done:
    ret

; ----------------------------------------------------------------------
; draw_popup_coin
; Purpose  : Draw the coin that pops out of a ? block.
; Inputs   : popup_coin_*
; Outputs  : pixels
; Registers changed: AX, BX, SI, flags
; ----------------------------------------------------------------------
draw_popup_coin:
    cmp byte [popup_coin_timer], 0
    je .done
    mov ax, [popup_coin_x]
    sub ax, [camera_x]
    mov [draw_x], ax
    mov ax, [popup_coin_y]
    mov [draw_y], ax
    mov bx, 16
    mov byte [flip_x], 0
    mov si, spr_coin_1
    call blit_sprite_clipped
.done:
    ret

; ----------------------------------------------------------------------
; draw_particles
; Purpose  : Draw brick-debris particles with FillRect.
; Inputs   : particles
; Outputs  : pixels
; Registers changed: AX, BX, SI, flags
; ----------------------------------------------------------------------
draw_particles:
    mov si, particles
    mov word [cur_col], MAX_PARTICLES
.p_loop:
    cmp byte [si], 0
    je .p_next
    mov ax, [si + 2]
    sub ax, [camera_x]
    cmp ax, 0
    jl .p_next
    cmp ax, 312
    jg .p_next
    mov bx, [si + 4]
    cmp bx, 16
    jl .p_next
    cmp bx, 184
    jg .p_next
    push ax                     ; x
    push bx                     ; y
    mov ax, 8
    push ax                     ; width
    push ax                     ; height
    mov ax, 22
    push ax                     ; colour
    call fill_rect
.p_next:
    add si, PARTICLE_SZ
    dec word [cur_col]
    jnz .p_loop
    ret

; -------------------------------------------------------------------------
; WHOLE WORLD (everything except HUD) - used by play, pause and win screens
; -------------------------------------------------------------------------
; ----------------------------------------------------------------------
; render_world_scene
; Purpose  : Clear the frame buffer (REP STOSW) and draw background, tiles, items, enemies and Mario.
; Inputs   : game data
; Outputs  : frame buffer
; Registers changed: AX, BX, CX, DX, SI, DI, ES, flags
; ----------------------------------------------------------------------
render_world_scene:
    mov ax, [buffer_seg]
    mov es, ax
    xor di, di
    mov ax, 2020h
    mov cx, (192 * 320) / 2
    rep stosw
    mov ax, 1F1Fh
    mov cx, (8 * 320) / 2
    rep stosw

    call draw_clouds
    call draw_bushes
    call draw_mushroom_obj
    call draw_tiles
    call draw_flag_castle
    call draw_popup_coin
    call draw_particles
    call draw_all_enemies
    call draw_mario_sprite

    push ds
    pop es
    ret

; ----------------------------------------------------------------------
; render_play_frame
; Purpose  : Draw one full gameplay frame and copy it to the screen.
; Inputs   : game data
; Outputs  : screen
; Registers changed: AX, BX, CX, DX, SI, DI, ES, flags
; ----------------------------------------------------------------------
render_play_frame:
    call render_world_scene
    call draw_hud
    call blit_buffer
    ret

; ----------------------------------------------------------------------
; render_lifelost_screen
; Purpose  : LIFE LOST screen: world name, Mario icon and lives left.
; Inputs   : lives
; Outputs  : screen
; Registers changed: AX, BX, CX, DX, SI, DI, flags
; ----------------------------------------------------------------------
render_lifelost_screen:
    mov ax, [buffer_seg]
    mov es, ax
    xor di, di
    mov ax, 1F1Fh
    mov cx, 32000
    rep stosw
    push ds
    pop es

    call draw_hud

    mov dh, 11
    mov dl, 16
    mov bl, 8
    mov si, str_world_11
    call print_at_color

    mov word [draw_x], 136
    mov word [draw_y], 128
    mov byte [flip_x], 0
    mov si, spr_mario_s_stand
    mov bx, 16
    call blit_sprite_clipped

    mov dh, 17
    mov dl, 19
    mov bl, 8
    mov si, hud_val_x
    call print_at_color

    mov dh, 17
    mov dl, 20
    mov bl, 8
    xor ax, ax
    mov al, [lives]
    mov cx, 2
    call draw_uint_padded

    call blit_buffer
    ret

tile_sprite_table:
    dw 0, spr_ground_top, spr_ground_deep, spr_brick
    dw spr_qblock_0, spr_qblock_0, spr_used_block
    dw spr_pipe_tl, spr_pipe_tr, spr_pipe_bl, spr_pipe_br
    dw spr_stone, spr_pole_top, spr_pole, spr_coin_0
