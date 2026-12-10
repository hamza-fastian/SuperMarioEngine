; FILE PURPOSE: Goomba and Koopa behavior, enemy movement, shell handling, stomps, and combo scoring.
; ENEMY AI, MOVEMENT, SHELLS, STOMPS AND COMBO SCORING

; ----------------------------------------------------------------------
; update_enemies
; Purpose  : Update every enemy: walking, turning, ledges, gravity, pits, shells, Mario contact.
; Inputs   : enemies table, camera_x
; Outputs  : enemies table, game_state
; Registers changed: AX, BX, CX, DX, SI, DI, flags
; ----------------------------------------------------------------------
update_enemies:
    mov si, enemies
    xor cx, cx
.enemy_loop:
    cmp cx, MAX_ENEMIES
    jb .in_range
    jmp near .done
.in_range:
    cmp byte [si + 0], EN_NONE
    jne .check_vis
    jmp near .next_enemy
.check_vis:
    mov ax, [camera_x]
    sub ax, 32
    cmp [si + 2], ax
    jge .check_vis_r
    mov byte [si + 0], EN_NONE      ; left far behind the camera: remove it
    mov byte [si + 1], ES_DEAD
    jmp near .next_enemy
.check_vis_r:
    mov ax, [camera_x]
    add ax, 352
    cmp [si + 2], ax
    jle .check_flat
    jmp near .next_enemy

.check_flat:
    cmp byte [si + 1], ES_FLAT
    jne .active_enemy
    cmp byte [si + 12], 0
    je .remove_enemy
    dec byte [si + 12]
    jmp near .next_enemy
.remove_enemy:
    mov byte [si + 0], EN_NONE
    mov byte [si + 1], ES_DEAD
    jmp near .next_enemy

.active_enemy:
    cmp byte [si + 12], 0
    je .move_horiz
    dec byte [si + 12]

.move_horiz:
    mov ax, [si + 8]
    add [si + 4], al
    mov al, ah
    cbw
    adc [si + 2], ax

    cmp word [si + 2], 2
    jg .chk_eright
    mov word [si + 2], 2
    neg word [si + 8]
    mov byte [si + 14], 1
    jmp .check_ewall
.chk_eright:
    cmp word [si + 2], WORLD_W - 18
    jl .check_ewall
    mov word [si + 2], WORLD_W - 18
    neg word [si + 8]
    mov byte [si + 14], -1

.check_ewall:
; enemies that reach the left edge of the screen turn back towards Mario
    mov ax, [camera_x]
    cmp [si + 2], ax
    jge .ewall_go
    cmp word [si + 8], 0
    jge .ewall_go
    neg word [si + 8]
    neg byte [si + 14]
.ewall_go:
    cmp word [si + 8], 0
    je .ledge_check
    mov ax, [si + 2]
    add ax, 14
    cmp word [si + 8], 0
    jg .ewall_sample
    mov ax, [si + 2]
    add ax, 1
.ewall_sample:
    mov dx, [si + 5]
    add dx, 8
    push ax
    push dx
    call get_tile_at_pixel
    call is_tile_solid
    jnc .ledge_check
    neg word [si + 8]
    neg byte [si + 14]

; Koopas turn around at ledges and pit edges; Goombas walk off and fall
.ledge_check:
    call enemy_bump_check           ; turn round when walking into another enemy
    cmp byte [si + 0], EN_KOOPA     ; only Koopas stop at ledges, Goombas walk off
    jne .enemy_grav
    cmp byte [si + 1], ES_WALK
    jne .enemy_grav
    cmp word [si + 10], 0
    jne .enemy_grav
    cmp word [si + 8], 0
    je .enemy_grav
    mov ax, [si + 2]
    add ax, 15
    cmp word [si + 8], 0
    jg .ledge_sample
    mov ax, [si + 2]
.ledge_sample:
    mov dx, [si + 5]
    add dx, 17
    push ax
    push dx
    call get_tile_at_pixel
    call is_tile_solid
    jc .enemy_grav
    neg word [si + 8]
    neg byte [si + 14]

.enemy_grav:
    add word [si + 10], GRAV_NORMAL
    cmp word [si + 10], MAX_VY_FALL
    jle .ey_step
    mov word [si + 10], MAX_VY_FALL
.ey_step:
    mov ax, [si + 10]
    add [si + 7], al
    mov al, ah
    cbw
    adc [si + 5], ax

    mov dx, [si + 5]
    add dx, 16
    mov ax, [si + 2]
    add ax, 4
    push ax
    push dx
    call get_tile_at_pixel
    call is_tile_solid
    jc .eland
    mov ax, [si + 2]
    add ax, 11
    push ax
    push dx
    call get_tile_at_pixel
    call is_tile_solid
    jnc .epit
.eland:
    mov ax, [si + 5]
    add ax, 16
    and ax, 0FFF0h
    sub ax, 16
    mov [si + 5], ax
    mov byte [si + 7], 0
    mov word [si + 10], 0

.epit:
    cmp word [si + 5], PIT_DEATH_Y
    jl .eanim
    mov byte [si + 0], EN_NONE
    mov byte [si + 1], ES_DEAD
    jmp .next_enemy

.eanim:
    inc byte [si + 13]

    cmp byte [si + 1], ES_SHELL_MOVE
    jne .mario_vs_enemy
    call check_shell_vs_enemies

.mario_vs_enemy:
    call check_mario_vs_enemy
    cmp byte [game_state], ST_PLAYING
    jne .done

.next_enemy:
    add si, ENEMY_STRUCT_SZ
    inc cx
    jmp near .enemy_loop
.done:
    ret
; ----------------------------------------------------------------------
; enemy_bump_check
; Purpose  : Turn a walking enemy round when it walks into another enemy.
; Inputs   : SI = enemy record
; Outputs  : velocity/direction of the record
; Registers changed: none (all saved), flags
; ----------------------------------------------------------------------
enemy_bump_check:
    push ax
    push bx
    push cx
    push di
    cmp word [si + 8], 0
    je .out
    cmp byte [si + 1], ES_WALK
    jne .out
    mov di, enemies
    mov cx, MAX_ENEMIES
.loop:
    cmp di, si
    je .next
    cmp byte [di + 0], EN_NONE
    je .next
    cmp byte [di + 1], ES_FLAT
    je .next
    cmp byte [di + 1], ES_SHELL_MOVE
    je .next
    mov ax, [di + 2]
    sub ax, [si + 2]                ; AX = other.x - my.x
    cmp ax, 16
    jge .next
    cmp ax, -16
    jle .next
    mov bx, [di + 5]
    sub bx, [si + 5]                ; BX = other.y - my.y
    cmp bx, 8
    jge .next
    cmp bx, -8
    jle .next
    cmp word [si + 8], 0
    jg .going_right
    or ax, ax                       ; going left: only react to an enemy on the left
    jns .next
    jmp .flip
.going_right:
    or ax, ax                       ; going right: only react to an enemy on the right
    js .next
.flip:
    neg word [si + 8]
    neg byte [si + 14]
    jmp .out
.next:
    add di, ENEMY_STRUCT_SZ
    loop .loop
.out:
    pop di
    pop cx
    pop bx
    pop ax
    ret

; ----------------------------------------------------------------------
; check_shell_vs_enemies
; Purpose  : A sliding shell removes every enemy it touches (+500 each).
; Inputs   : SI = shell record, CX = its index
; Outputs  : enemies table, score
; Registers changed: AX, SI preserved, flags (BX, CX, DX, DI saved)
; ----------------------------------------------------------------------
check_shell_vs_enemies:
    push bx
    push cx
    push dx
    push di

    mov di, enemies
    xor dx, dx
.loop:
    cmp dx, MAX_ENEMIES
    jae .done
    cmp dx, cx
    je .next
    cmp byte [di + 0], EN_NONE
    je .next
    cmp byte [di + 1], ES_FLAT
    je .next

    mov ax, [si + 2]
    add ax, 14
    cmp ax, [di + 2]
    jl .next
    mov ax, [di + 2]
    add ax, 14
    cmp ax, [si + 2]
    jl .next

    mov ax, [si + 5]
    add ax, 14
    cmp ax, [di + 5]
    jl .next
    mov ax, [di + 5]
    add ax, 14
    cmp ax, [si + 5]
    jl .next

    mov byte [di + 0], EN_NONE
    mov byte [di + 1], ES_DEAD
    mov ax, 500
    push ax
    call add_score

.next:
    add di, ENEMY_STRUCT_SZ
    inc dx
    jmp .loop
.done:
    pop di
    pop dx
    pop cx
    pop bx
    ret

; ----------------------------------------------------------------------
; check_mario_vs_enemy
; Purpose  : Rectangle overlap Mario/enemy, then stomp, kick or hurt (spec 5.6).
; Inputs   : SI = enemy record
; Outputs  : score, player_vy, enemy state, damage
; Registers changed: AX, BX, DX, flags
; ----------------------------------------------------------------------
check_mario_vs_enemy:
    mov ax, [player_x]
    add ax, 13
    mov bx, [si + 2]
    inc bx
    cmp ax, bx
    jl .no_hit_far

    mov ax, [si + 2]
    add ax, 14
    mov bx, [player_x]
    add bx, 2
    cmp ax, bx
    jl .no_hit_far

    call get_mario_height
    mov ax, [player_y]
    add ax, bx
    dec ax
    mov dx, [si + 5]
    add dx, 2
    cmp ax, dx
    jl .no_hit_far

    mov ax, [si + 5]
    add ax, 15
    cmp ax, [player_y]
    jge .hit_ok
.no_hit_far:
    jmp .no_hit
.hit_ok:

    cmp byte [si + 1], ES_SHELL_IDLE
    jne .not_idle_shell

    mov byte [si + 1], ES_SHELL_MOVE
    mov byte [si + 12], 8
    mov ax, 400
    push ax
    call add_score

    mov ax, [player_x]
    cmp ax, [si + 2]
    jg .kick_left
    mov word [si + 8], SHELL_SPEED
    mov byte [si + 14], 1
    jmp .shell_bounce
.kick_left:
    mov word [si + 8], -SHELL_SPEED
    mov byte [si + 14], -1
.shell_bounce:
    cmp word [player_vy], 0
    jle .no_hit
    mov word [player_vy], -0280h
    ret

.not_idle_shell:
    cmp word [player_vy], 0
    jle .side_hit

    call get_mario_height
    mov ax, [player_y]
    add ax, bx
    mov dx, [si + 5]
    add dx, 10
    cmp ax, dx
    jg .side_hit

    mov word [player_vy], -0380h
    cmp byte [key_space], 1
    jne .stomp_score
    mov word [player_vy], -0440h
    mov byte [jump_hold_cnt], 6

.stomp_score:
    call award_stomp_combo

    cmp byte [si + 0], EN_GOOMBA
    jne .stomp_koopa
    mov byte [si + 1], ES_FLAT
    mov word [si + 8], 0
    mov byte [si + 12], FPS_HZ
    ret

.stomp_koopa:
    mov byte [si + 1], ES_SHELL_IDLE
    mov word [si + 8], 0
    mov byte [si + 12], 8
    ret

.side_hit:
    cmp byte [si + 1], ES_SHELL_MOVE
    jne .chk_invuln
    cmp byte [si + 12], 0
    jne .no_hit

.chk_invuln:
    cmp byte [invuln_timer], 0
    jne .no_hit
    call damage_mario
.no_hit:
    ret

; ----------------------------------------------------------------------
; damage_mario
; Purpose  : Super -> Small with 2 s invulnerability, Small -> death.
; Inputs   : power_state
; Outputs  : power_state / game_state
; Registers changed: AX, flags
; ----------------------------------------------------------------------
damage_mario:
    cmp byte [power_state], 1
    jne .kill_small
    mov byte [power_state], 0
    add word [player_y], 16
    mov byte [invuln_timer], FPS_HZ * 2
    ret
.kill_small:
    call start_player_death
    ret
; ----------------------------------------------------------------------
; award_stomp_combo
; Purpose  : Score the stomp chain (table, 11th = 1-UP) and increase the chain counter.
; Inputs   : stomp_combo
; Outputs  : score, stomp_combo
; Registers changed: AX, flags (BX saved)
; ----------------------------------------------------------------------
award_stomp_combo:
    push bx
    xor bx, bx
    mov bl, [stomp_combo]
    cmp bl, 10
    jae .extra_life
    shl bx, 1
    mov ax, [stomp_table + bx]
    push ax
    call add_score
    inc byte [stomp_combo]
    pop bx
    ret
.extra_life:
    call award_extra_life
    pop bx
    ret
