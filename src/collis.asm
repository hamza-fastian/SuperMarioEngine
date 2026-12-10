; FILE PURPOSE: Tile lookup and solid-tile collision helpers used by the player and game world.
%ifndef COLLISION_ASM
%define COLLISION_ASM
; ----------------------------------------------------------------------
; get_tile_at_pixel
; Purpose  : GetTile(px,py): map tile code at a world pixel position (0 outside the map).
; Inputs   : [bp+6] = x, [bp+4] = y (pushed x then y; callee does RET 4)
; Outputs  : AL = tile code
; Registers changed: AX only (everything else saved), flags
; ----------------------------------------------------------------------
get_tile_at_pixel:
    push bp
    mov bp, sp
    push bx
    push cx
    push dx
    mov ax, [bp + 6]            ; x (pushed first)
    mov dx, [bp + 4]            ; y (pushed second)
    cmp ax, 0
    jl .empty
    cmp ax, WORLD_W
    jge .empty
    cmp dx, 0
    jl .empty
    cmp dx, MAP_ROWS * TILE_SIZE
    jge .empty

    mov cl, 4
    mov bx, ax
    shr bx, cl
    mov ax, dx
    shr ax, cl
    mov cl, MAP_COLS
    mul cl
    add bx, ax
    mov al, [work_level_map + bx]
    jmp .out
.empty:
    xor al, al
.out:
    pop dx
    pop cx
    pop bx
    pop bp
    ret 4

; ----------------------------------------------------------------------
; is_tile_solid
; Purpose  : Decide whether a tile code blocks Mario.
; Inputs   : AL = tile code
; Outputs  : CF = 1 if solid
; Registers changed: flags
; ----------------------------------------------------------------------
is_tile_solid:
    cmp al, T_EMPTY
    je .not_solid
    cmp al, T_COIN
    je .not_solid
    cmp al, T_POLE
    je .not_solid
    cmp al, T_POLE_TOP
    je .not_solid
    stc
    ret
.not_solid:
    clc
    ret
; ----------------------------------------------------------------------
; get_mario_height
; Purpose  : Height of the current hero form.
; Inputs   : power_state
; Outputs  : BX = 16 (Small) or 32 (Super)
; Registers changed: BX, flags
; ----------------------------------------------------------------------
get_mario_height:
    mov bx, 16
    cmp byte [power_state], 1
    jne .done
    mov bx, 32
.done:
    ret
; ----------------------------------------------------------------------
; resolve_player_x_collision
; Purpose  : Horizontal tile collision: push Mario out of walls, zero vx.
; Inputs   : player_x/y, player_vx
; Outputs  : player_x, player_vx
; Registers changed: AX, BX, CX, DX, SI, DI, BP, flags
; ----------------------------------------------------------------------
resolve_player_x_collision:
    cmp word [player_vx], 0
    jne .start
    ret
.start:
    call get_mario_height
    mov si, [player_y]
    add si, 2
    mov di, [player_y]
    add di, bx
    sub di, 3
    mov bp, [player_y]
    shr bx, 1
    add bp, bx

    cmp word [player_vx], 0
    jl .check_left

    mov cx, [player_x]
    add cx, 13

    mov ax, cx
    mov dx, si
    push ax
    push dx
    call get_tile_at_pixel
    call is_tile_solid
    jc .hit_right

    mov ax, cx
    mov dx, bp
    push ax
    push dx
    call get_tile_at_pixel
    call is_tile_solid
    jc .hit_right

    mov ax, cx
    mov dx, di
    push ax
    push dx
    call get_tile_at_pixel
    call is_tile_solid
    jnc .done

.hit_right:
    and cx, 0FFF0h
    sub cx, 14
    mov [player_x], cx
    mov byte [player_x_frac], 0
    mov word [player_vx], 0
    ret

.check_left:
    mov cx, [player_x]
    add cx, 2

    mov ax, cx
    mov dx, si
    push ax
    push dx
    call get_tile_at_pixel
    call is_tile_solid
    jc .hit_left

    mov ax, cx
    mov dx, bp
    push ax
    push dx
    call get_tile_at_pixel
    call is_tile_solid
    jc .hit_left

    mov ax, cx
    mov dx, di
    push ax
    push dx
    call get_tile_at_pixel
    call is_tile_solid
    jnc .done

.hit_left:
    and cx, 0FFF0h
    add cx, 14
    mov [player_x], cx
    mov byte [player_x_frac], 0
    mov word [player_vx], 0
.done:
    ret

; ----------------------------------------------------------------------
; resolve_player_y_collision
; Purpose  : Vertical tile collision: land on tiles (on-ground, stomp chain 0), bonk heads and trigger blocks.
; Inputs   : player_x/y, player_vy
; Outputs  : player_y, player_vy, grounded
; Registers changed: AX, BX, CX, DX, SI, DI, BP, flags
; ----------------------------------------------------------------------
resolve_player_y_collision:
    mov bl, [grounded]
    mov [was_grounded], bl
    mov byte [grounded], 0

    call get_mario_height
    mov si, [player_x]
    add si, 3
    mov di, [player_x]
    add di, 12

    cmp word [player_vy], 0
    jl .check_ceiling

    mov cx, [player_y]
    add cx, bx

    mov ax, si
    mov dx, cx
    push ax
    push dx
    call get_tile_at_pixel
    call is_tile_solid
    jc .landed

    mov ax, di
    mov dx, cx
    push ax
    push dx
    call get_tile_at_pixel
    call is_tile_solid
    jnc .done

.landed:
    and cx, 0FFF0h
    sub cx, bx
    mov [player_y], cx
    mov byte [player_y_frac], 0
    mov word [player_vy], 0
    mov byte [grounded], 1
    mov byte [stomp_combo], 0
    cmp byte [was_grounded], 0
    jne .done
    mov byte [land_timer], 3
.done:
    ret

.check_ceiling:
    mov cx, [player_y]
    mov bp, [player_x]
    add bp, 8

    mov ax, bp
    mov dx, cx
    push ax
    push dx
    call get_tile_at_pixel
    call is_tile_solid
    jc .bonk_center

    mov ax, si
    mov dx, cx
    push ax
    push dx
    call get_tile_at_pixel
    call is_tile_solid
    jc .bonk_left

    mov ax, di
    mov dx, cx
    push ax
    push dx
    call get_tile_at_pixel
    call is_tile_solid
    jnc .done
    mov bp, di
    jmp .bonk_center

.bonk_left:
    mov bp, si

.bonk_center:
    mov ax, cx
    and ax, 0FFF0h
    add ax, 16
    mov [player_y], ax
    mov byte [player_y_frac], 0
    mov word [player_vy], 0
    mov byte [jump_hold_cnt], 0

    mov cl, 4
    shr bp, cl
    shr ax, cl
    dec ax
    call trigger_block_hit
    ret
; ----------------------------------------------------------------------
; trigger_block_hit
; Purpose  : Block hit from below: coin block, mushroom block, brick (Super only breaks it).
; Inputs   : AX = tile row, BP = tile column
; Outputs  : work_level_map, score, coins, mushroom
; Registers changed: flags (AX, BX, CX, DX saved)
; ----------------------------------------------------------------------
trigger_block_hit:
    cmp ax, 0
    jl .tbh_oob
    cmp ax, MAP_ROWS
    jge .tbh_oob
    cmp bp, 0
    jl .tbh_oob
    cmp bp, MAP_COLS
    jl .tbh_inside
.tbh_oob:
    jmp .done
.tbh_inside:

    push ax
    push bx
    push cx
    push dx

    mov [hit_row], ax
    mov [hit_col], bp
    mov cl, MAP_COLS
    mul cl
    add ax, bp
    mov bx, ax
    mov al, [work_level_map + bx]

    cmp al, T_QBLOCK_COIN
    je .q_coin
    cmp al, T_QBLOCK_MUSH
    je .q_mush
    cmp al, T_BRICK
    je .brick
    jmp .pop_done

.q_coin:
    mov byte [work_level_map + bx], T_USED
    call award_coin
    mov ax, 200
    push ax
    call add_score

    mov ax, [hit_col]
    mov cl, 4
    shl ax, cl
    mov [popup_coin_x], ax
    mov ax, [hit_row]
    shl ax, cl
    sub ax, 14
    mov [popup_coin_y], ax
    mov byte [popup_coin_timer], 12
    jmp .pop_done

.q_mush:
    mov byte [work_level_map + bx], T_USED
    mov ax, [hit_col]
    mov cl, 4
    shl ax, cl
    mov [mush_x], ax
    mov byte [mush_x_frac], 0
    mov ax, [hit_row]
    shl ax, cl
    mov [mush_y], ax
    mov byte [mush_y_frac], 0
    mov word [mush_vx], MUSH_SPEED
    mov word [mush_vy], 0
    mov byte [mush_rise], 16
    mov byte [mush_active], 1
    jmp .pop_done

.brick:
    cmp byte [power_state], 1
    jne .pop_done
    mov byte [work_level_map + bx], T_EMPTY
    mov ax, 50
    push ax
    call add_score
    mov ax, [hit_col]
    mov dx, [hit_row]
    call spawn_brick_debris

.pop_done:
    pop dx
    pop cx
    pop bx
    pop ax
.done:
    ret
%endif
