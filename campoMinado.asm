; Na secao data é onde ficam as constantes e mensagens iniciais do programa
; ex:
; msg_header inicializa e grava na memoria o conteudo
; len_header serve para determinar o numero de bytes da msg

section .data
    msg_header   db 10, "  0 1 2 3 4 5", 10
    len_header   equ $ - msg_header

    msg_prompt   db 10, "Linha e coluna (0-5, ex: 1 3): "
    len_prompt   equ $ - msg_prompt

    msg_invalid  db "Entrada invalida! Digite Linha e coluna (0-5, ex: 1 3):", 10
    len_invalid  equ $ - msg_invalid

    msg_opened   db "Essa casa ja foi aberta!", 10
    len_opened   equ $ - msg_opened

    msg_lose     db 10, "Voce atingiu uma bomba. Fim de jogo!", 10
    len_lose     equ $ - msg_lose

    msg_win      db 10, "PARABENS! Voce ganhou!", 10
    len_win      equ $ - msg_win

		; condicao de vitoria | 36 casas - 6 bombas = 30 seguras
    safe_left    dq 30

; espaços na memória que serão preenchidos apenas durante a execução do programa
section .bss
    board_mines  resb 36            ; 0 = vazio, 1 = bomba
    board_view   resb 36            ; '.' = fechado, '0'..'8' = aberto, '*' = bomba
    input_buf    resb 16            ; buffer de leitura do teclado
    char_buf     resb 1             ; buffer de 1 byte para imprimir caracteres

; é a seção do código onde ficam as instruções executáveis do programa,ou seja, os comandos que o processador vai de fato rodar
; global_start marca o ponto de entrada onde o sistema operacional começa a executar o programa
section .text
    global _start


_start:
    ; 1. Inicializa o tabuleiro visivel com '.'
    ; escreva 36 '.'
    mov rcx, 36
    mov rdi, board_view
    mov al, '.'
    rep stosb

    ; 2. Posiciona 6 bombas aleatorias usando rdtsc + gerador congruente linear
    rdtsc                           ; variavel do numero de ciclos que o processador rodou desde que o programa comecou
    mov r8, rax                     ; salvando o rax no registrador r8
    xor rbx, rbx                    ; zera o registrador

.place_mines:
    cmp rbx, 6
    je .game_loop

		; gera numero aleatorio
    imul r8, r8, 1103515245
    add r8, 12345
    mov rax, r8
    shr rax, 16
    xor rdx, rdx
    mov rcx, 36
    div rcx                         ; rdx = resto (0 a 35)

    cmp byte [board_mines + rdx], 1
    je .place_mines                 ; se ja tem bomba ai, tenta outra posicao

    mov byte [board_mines + rdx], 1
    inc rbx
    jmp .place_mines

; ---------------------------------------------------------
; Loop Principal do Jogo
; ---------------------------------------------------------
.game_loop:
    call print_board

    ; se nao tiver espacos sem bomba sobrando, ganhou
    cmp qword [safe_left], 0
    je .win

    ; printa o pedido de jogada
    mov rsi, msg_prompt
    mov rdx, len_prompt
    call print_str

    ; Le entrada do teclado (sys_read)
    mov rax, 0
    mov rdi, 0
    mov rsi, input_buf
    mov rdx, 16
    syscall

    ; Extrai linha (r12) e coluna (r13) da entrada
    call parse_input
    cmp rax, 0
    je .invalid_input

    ; Calcula indice = linha * 6 + coluna
    mov rbx, r12
    imul rbx, rbx, 6
    add rbx, r13

    ; Verifica se a casa ja foi aberta
    cmp byte [board_view + rbx], '.'
    jne .already_open

    ; Verifica se acertou uma bomba
    cmp byte [board_mines + rbx], 1
    je .lose

    ; Casa segura: conta bombas vizinhas e atualiza o tabuleiro
    call count_adjacent
    add al, '0'                     ; converte numero (0-8) para ASCII
    mov byte [board_view + rbx], al
    dec qword [safe_left]
    jmp .game_loop

.invalid_input:
    mov rsi, msg_invalid
    mov rdx, len_invalid
    call print_str
    jmp .game_loop

.already_open:
    mov rsi, msg_opened
    mov rdx, len_opened
    call print_str
    jmp .game_loop

.lose:
    ; Revela todas as bombas no tabuleiro antes de encerrar
    xor rcx, rcx
.reveal_loop:
    cmp rcx, 36
    je .show_lose
    cmp byte [board_mines + rcx], 1
    jne .next_reveal
    mov byte [board_view + rcx], '*'
.next_reveal:
    inc rcx
    jmp .reveal_loop

.show_lose:
    call print_board
    mov rsi, msg_lose
    mov rdx, len_lose
    call print_str
    jmp .exit

.win:
    mov rsi, msg_win
    mov rdx, len_win
    call print_str

.exit:
    mov rax, 60                     ; sys_exit
    xor rdi, rdi                    ; codigo de retorno 0
    syscall

; ---------------------------------------------------------
; Sub-rotina: count_adjacent
; ---------------------------------------------------------
count_adjacent:
    xor r14, r14                    ; contador de bombas = 0
    mov r8, -1                      ; dr = -1
    
; percorre as linhas adjacentes
.loop_dr:
    cmp r8, 1
    jg .done_count
    mov r10, r12
    add r10, r8                     ; r10 = linha vizinha
    cmp r10, 0
    jl .next_dr
    cmp r10, 5
    jg .next_dr

    mov r9, -1                      ; dc = -1
    
 ; percorre as colunas adjacentes   
.loop_dc:
    cmp r9, 1
    jg .next_dr
    mov r11, r13
    add r11, r9                     ; r11 = coluna vizinha
    cmp r11, 0
    jl .next_dc
    cmp r11, 5
    jg .next_dc

    ; indice vizinho = r10 * 6 + r11
    ; conta se tem bomba no lugar i,j
    mov rax, r10
    imul rax, rax, 6
    add rax, r11
    cmp byte [board_mines + rax], 1
    jne .next_dc
    inc r14

; proxima coluna / proxima linha
.next_dc:
    inc r9
    jmp .loop_dc
.next_dr:
    inc r8
    jmp .loop_dr

; retorna o num de bombas
.done_count:
    mov rax, r14
    ret

; ---------------------------------------------------------
; Sub-rotina: parse_input
; ---------------------------------------------------------

parse_input:

; zera rcx, linhas e colunas
    xor rcx, rcx                   
    mov r12, -1
    mov r13, -1
    
; responsavel por vasculhar o que o usuario digitou no teclado
.scan:
    cmp rcx, 16
    je .check_done
    movzx rax, byte [input_buf + rcx]    ; pega o byte atual e ve se eh 10 (enter)
    cmp al, 10                           ; fim da linha ('\n')
    je .check_done
    cmp al, '0'                          ; se o caractere for menor que '0' ou maior que '5'
    jl .next_char                        ; ele ignora esse caractere e pula
    cmp al, '5'
    jg .next_char

    sub al, '0'                           ; converte o caractere ASCII para numero real
    cmp r12, -1
    jne .set_col                          
    mov r12, rax
    jmp .next_char
.set_col:
    mov r13, rax
    mov rax, 1
    ret
.next_char:
    inc rcx
    jmp .scan
.check_done:
    xor rax, rax                           ; erro: nao encontrou dois digitos validos
    ret

; ---------------------------------------------------------
; Sub-rotina: print_board
; ---------------------------------------------------------
print_board:
    mov rsi, msg_header
    mov rdx, len_header
    call print_str

    xor r12, r12                    ; linha = 0
    
    ; printa o label das linhas
.row_loop:
    cmp r12, 6
    je .end_board

    mov al, r12b
    add al, '0'
    call print_char
    mov al, ' '
    call print_char

    xor r13, r13                    ; coluna = 0
    
    ; printa o label das colunas
.col_loop:
    cmp r13, 6
    je .end_row

    mov rax, r12
    imul rax, rax, 6
    add rax, r13
    mov al, [board_view + rax]
    call print_char

    mov al, ' '
    call print_char

    inc r13
    jmp .col_loop

.end_row:
    mov al, 10                      ; quebra de linha ('\n')
    call print_char
    inc r12
    jmp .row_loop

.end_board:
    ret

; ---------------------------------------------------------
; Auxiliares de impressao (sys_write)
; ---------------------------------------------------------
print_str:
    mov rax, 1
    mov rdi, 1
    syscall
    ret

print_char:
    mov [char_buf], al
    mov rax, 1
    mov rdi, 1
    mov rsi, char_buf
    mov rdx, 1
    syscall
    ret