# =============================================================================
# Bandejao Express - Maquina de vendas em Assembly MIPS (MARS)
# Arquivo principal: src/main.asm
#
# Como funciona:
#   1. Ao ligar, a maquina tenta ler o arquivo estoque.txt (o "caminhao do
#      fornecedor"). Cada linha repoe um item que ja existe ou cadastra um
#      item novo. Sem o arquivo, a maquina usa o estoque padrao.
#   2. O usuario informa quantos tickets do RU possui (saldo).
#   3. O menu e montado a partir dos vetores (nome, preco e estoque).
#   4. A cada compra, o saldo e o estoque diminuem.
#   5. Ao digitar 0, o programa mostra o troco e encerra.
#
# Formato do estoque.txt (uma linha por item, sem espacos em volta do ';'):
#   nome;preco;quantidade
#   - nome igual a um item do cardapio -> soma a quantidade e atualiza o preco
#   - nome novo -> cadastra o item (ate MAX_PRODUTOS itens no total)
#   - linhas vazias ou comecando com '#' sao ignoradas
#
# Registradores:
#   $a0-$a3 = argumentos enviados aos procedimentos / syscalls
#   $v0     = codigo da syscall / valor de retorno principal
#   $v1     = segundo valor de retorno (novo saldo, em handle_choice)
#   $t0-$t9 = temporarios (podem ser apagados por qualquer chamada)
#   $s0     = saldo de tickets do usuario (vive durante todo o programa)
#   $s1     = novo saldo dentro de handle_choice (salvo na pilha)
#   $s0-$s3 = em load_stock: ponteiro, contadores e descritor (salvos na pilha)
#   $ra     = endereco de retorno (para onde voltar apos um jal)
#   $sp     = topo da pilha
#
# Procedimentos: read_int, show_menu, handle_choice, deliver,
#                load_stock, parse_line, read_num, skip_line,
#                str_equal, find_product, add_item
# =============================================================================

# MAX_PRODUTOS = capacidade dos vetores (5 fixos + 5 vindos do arquivo)
# TAM_NOME     = bytes reservados para cada nome vindo do arquivo
# TAM_ARQUIVO  = maximo de bytes lidos do estoque.txt
.eqv MAX_PRODUTOS 10
.eqv TAM_NOME     40
.eqv TAM_ARQUIVO  1024

.data
    # ---------------- Mensagens fixas ----------------
    titulo:          .asciiz "\n===== BANDEJAO EXPRESS =====\n"
    prompt_tickets:  .asciiz "\nQuantos tickets do RU voce possui? "
    tickets_invalid: .asciiz "\nDigite um numero inteiro, 0 ou maior!\n"
    cardapio:        .asciiz "\n---------- CARDAPIO ----------\n"
    sep_traco:       .asciiz " - "
    txt_ticket:      .asciiz " ticket"
    txt_plural:      .asciiz "s"
    txt_restam:      .asciiz " (restam "
    txt_fecha:       .asciiz ")\n"
    txt_esgotado:    .asciiz " (ESGOTADO)\n"
    rodape:          .asciiz "0 - Sair\nOpcao: "

    opcao_invalida:  .asciiz "\nCodigo nao existe no cardapio!\n"
    sem_estoque:     .asciiz "\nAcabou as 11h02! Este item esta esgotado.\n"
    sem_tickets:     .asciiz "\nSem tickets, va pedir emprestado!\n"

    troco_final:     .asciiz "\nTroco final: "
    unidade_troco:   .asciiz " balas de canela\n"
    saldo_atual:     .asciiz "Tickets restantes: "
    obrigado:        .asciiz "\nObrigado por comer no Bandejao Express!\n"

    # ---------------- Mensagens do arquivo de estoque ----------------
    arquivo_estoque: .asciiz "estoque.txt"
    msg_arq_falta:   .asciiz "\n[Fornecedor] estoque.txt nao encontrado. Usando o estoque padrao.\n"
    msg_arq_ok:      .asciiz "\n[Fornecedor] Caminhao descarregado! Linhas aplicadas: "
    msg_arq_ign:     .asciiz "\n[Fornecedor] Linhas ignoradas (formato invalido ou maquina cheia): "
    msg_nova_linha:  .asciiz "\n"

    entrega_ini:     .asciiz "\nEntregue: "
    entrega_fim:     .asciiz ". Chegou hoje do fornecedor!\n"

    # ---------------- Nomes dos produtos ----------------
    nome1: .asciiz "Suco Sabor 'Cor'"
    nome2: .asciiz "Salgado de Estufa de Ontem"
    nome3: .asciiz "Bife de Sola de Sapato"
    nome4: .asciiz "Salada com 'Proteina Extra' Surpresa"
    nome5: .asciiz "Frango Desossado"

    # ---------------- Mensagens de entrega ----------------
    entrega1: .asciiz "\nEntregue: Suco Sabor 'Cor'. Parece suco, pelo menos!\n"
    entrega2: .asciiz "\nEntregue: Salgado de Estufa de Ontem. Crocante onde der!\n"
    entrega3: .asciiz "\nEntregue: Bife de Sola de Sapato. Mango na nota do cardapio!\n"
    entrega4: .asciiz "\nEntregue: Salada com 'Proteina Extra' Surpresa. Boa sorte!\n"
    entrega5: .asciiz "\nEntregue: Frango Desossado. Ate acharam as sementes!\n"

    # Espaco para guardar o texto digitado pelo usuario (read_int)
    buffer: .space 16

    # Conteudo bruto do estoque.txt (+1 byte para o '\0' final)
    buf_arquivo: .space 1025

    # Nome lido da linha atual do arquivo (parse_line preenche)
    linha_nome:  .space 40

    # Nomes dos itens novos: o item de indice i usa nomes_extra + i * TAM_NOME
    nomes_extra: .space 400

    # ---------------- Vetores do catalogo ----------------
    # Todos os vetores tem MAX_PRODUTOS posicoes e usam o mesmo indice:
    #   indice 0 = produto 1, indice 1 = produto 2, ...
    # Cada .word ocupa 4 bytes, entao o elemento i fica em: base + i * 4
    # As posicoes 5 a 9 comecam vazias e sao preenchidas pelo estoque.txt.
    .align 2
    num_produtos: .word 5      # quantos itens o cardapio tem agora

    linha_preco:  .word 0      # preco lido da linha atual do arquivo
    linha_qtd:    .word 0      # quantidade lida da linha atual do arquivo

    nomes:    .word nome1, nome2, nome3, nome4, nome5, 0, 0, 0, 0, 0
    entregas: .word entrega1, entrega2, entrega3, entrega4, entrega5, 0, 0, 0, 0, 0
    preco:    .word 1, 3, 5, 2, 10, 0, 0, 0, 0, 0     # preco de cada item, em tickets
    estoque:  .word 5, 3, 2, 4, 1, 0, 0, 0, 0, 0      # unidades disponiveis (Frango: so 1!)

.text
.globl main

# =============================================================================
# main - ponto de partida do programa.
#   Carrega o estoque.txt, le o saldo inicial, depois repete:
#   mostra menu -> le opcao -> processa.
#   O saldo fica em $s0 durante todo o programa.
# =============================================================================
main:
    li   $v0, 4
    la   $a0, titulo
    syscall

    jal  load_stock             # tenta abastecer a maquina pelo estoque.txt

# Pede o saldo ate o usuario digitar um numero valido (0 ou maior)
ask_tickets:
    li   $v0, 4
    la   $a0, prompt_tickets
    syscall

    jal  read_int               # v0 = numero digitado, ou -1 se invalido
    bgez $v0, tickets_ok        # numero >= 0 -> aceito

    li   $v0, 4                 # caso contrario, avisa e pergunta de novo
    la   $a0, tickets_invalid
    syscall
    j    ask_tickets

tickets_ok:
    move $s0, $v0               # s0 = saldo inicial

main_loop:
    jal  show_menu              # monta o cardapio a partir dos vetores

    jal  read_int               # v0 = opcao digitada (-1 se invalida)
    move $a0, $v0               # a0 = opcao      (1o argumento)
    move $a1, $s0               # a1 = saldo atual (2o argumento)
    jal  handle_choice          # retorna v0 = continuar? e v1 = novo saldo

    move $s0, $v1               # guarda o novo saldo
    beq  $v0, $zero, exit_program   # v0 = 0 -> usuario escolheu sair

    # Mostra o saldo apos cada operacao
    li   $v0, 4
    la   $a0, saldo_atual
    syscall
    li   $v0, 1
    move $a0, $s0
    syscall

    j    main_loop

# Encerramento: o que sobrou de tickets vira "troco"
exit_program:
    li   $v0, 4
    la   $a0, troco_final
    syscall
    li   $v0, 1
    move $a0, $s0
    syscall
    li   $v0, 4
    la   $a0, unidade_troco
    syscall
    li   $v0, 4
    la   $a0, obrigado
    syscall

    li   $v0, 10                # encerra o programa
    syscall

# =============================================================================
# read_int - le uma linha de texto e converte para numero inteiro.
#   Usamos texto (syscall 8) em vez de syscall 5 porque a syscall 5 trava
#   o MARS se o usuario digitar letras.
# Argumentos: nenhum
# Retorno:    $v0 = numero lido (>= 0), ou -1 se tiver letra, sinal ou vazio
# Pilha:      nao usa (procedimento folha: nao chama ninguem)
# =============================================================================
read_int:
    li   $v0, 8                 # syscall 8 = ler string
    la   $a0, buffer            # onde guardar o texto
    li   $a1, 16                # tamanho maximo
    syscall

    la   $t0, buffer            # t0 = ponteiro para o caractere atual
    li   $t1, 0                 # t1 = numero sendo montado
    li   $t2, 0                 # t2 = quantos digitos ja lemos

ri_loop:
    lb   $t3, 0($t0)            # t3 = caractere atual (1 byte)
    beq  $t3, 10, ri_end        # '\n' (Enter) -> fim do numero
    beq  $t3, $zero, ri_end     # fim da string -> fim do numero

    blt  $t3, '0', ri_invalid   # nao e digito -> invalido
    bgt  $t3, '9', ri_invalid

    addi $t3, $t3, -48          # converte caractere em valor ('7' -> 7)
    mul  $t1, $t1, 10           # numero = numero * 10 + digito
    add  $t1, $t1, $t3

    addi $t2, $t2, 1
    bgt  $t2, 6, ri_invalid     # mais de 6 digitos -> invalido (evita estouro)
    addi $t0, $t0, 1            # avanca para o proximo caractere
    j    ri_loop

ri_end:
    beq  $t2, $zero, ri_invalid # nenhum digito (so Enter) -> invalido
    move $v0, $t1
    jr   $ra

ri_invalid:
    li   $v0, -1
    jr   $ra

# =============================================================================
# show_menu - imprime o cardapio percorrendo os vetores nomes, preco e estoque.
#   Como o menu le os vetores toda vez, preco e estoque aparecem sempre
#   atualizados (e "ESGOTADO" surge sozinho quando o estoque chega a 0).
#   O total de itens vem de num_produtos (5 fixos + os do estoque.txt).
# Argumentos: nenhum
# Retorno:    nenhum
# Pilha:      nao usa (procedimento folha: so faz syscalls)
# =============================================================================
show_menu:
    li   $v0, 4
    la   $a0, cardapio
    syscall

    li   $t0, 0                 # t0 = i (indice do produto), comeca em 0
    lw   $t4, num_produtos      # t4 = quantos itens existem no cardapio

sm_loop:
    bge  $t0, $t4, sm_end       # percorreu todos os produtos -> sai do laco
    sll  $t1, $t0, 2            # t1 = i * 4 (deslocamento em bytes)

    # "N - "  (numero da opcao = i + 1)
    li   $v0, 1
    addi $a0, $t0, 1
    syscall
    li   $v0, 4
    la   $a0, sep_traco
    syscall

    # nome: nomes[i] guarda um endereco; a syscall 4 imprime o texto dele
    lw   $a0, nomes($t1)
    li   $v0, 4
    syscall
    li   $v0, 4
    la   $a0, sep_traco
    syscall

    # preco: "X ticket" + "s" se o preco for maior que 1
    lw   $t2, preco($t1)        # t2 = preco[i]
    li   $v0, 1
    move $a0, $t2
    syscall
    li   $v0, 4
    la   $a0, txt_ticket
    syscall
    ble  $t2, 1, sm_estoque     # preco 1 -> singular, pula o "s"
    li   $v0, 4
    la   $a0, txt_plural
    syscall

sm_estoque:
    # estoque: "(restam N)" ou "(ESGOTADO)"
    lw   $t3, estoque($t1)      # t3 = estoque[i]
    beq  $t3, $zero, sm_esgotado
    li   $v0, 4
    la   $a0, txt_restam
    syscall
    li   $v0, 1
    move $a0, $t3
    syscall
    li   $v0, 4
    la   $a0, txt_fecha
    syscall
    j    sm_next

sm_esgotado:
    li   $v0, 4
    la   $a0, txt_esgotado
    syscall

sm_next:
    addi $t0, $t0, 1            # i++
    j    sm_loop

sm_end:
    li   $v0, 4
    la   $a0, rodape
    syscall
    jr   $ra

# =============================================================================
# handle_choice - valida a opcao e, se possivel, realiza a compra.
#   Ordem das verificacoes: sair? -> codigo existe? -> tem estoque? -> saldo basta?
# Argumentos: $a0 = opcao digitada, $a1 = saldo atual
# Retorno:    $v0 = 0 para sair, 1 para continuar
#             $v1 = saldo depois da operacao
# Pilha:      salva $ra, porque chama deliver (o jal sobrescreve $ra)
#             salva $s1, porque usa $s1 para guardar o novo saldo durante
#             a chamada de deliver (e $s1 precisa ser devolvido intacto)
# =============================================================================
handle_choice:
    addi $sp, $sp, -8           # abre espaco para 2 palavras na pilha
    sw   $ra, 4($sp)            # guarda o endereco de retorno
    sw   $s1, 0($sp)            # guarda o valor antigo de $s1

    move $s1, $a1               # por padrao, o saldo nao muda

    beq  $a0, $zero, hc_exit    # 0 -> sair

    lw   $t4, num_produtos      # t4 = quantos itens existem no cardapio
    blt  $a0, 1, hc_invalid     # fora de 1..num_produtos (ou -1) -> invalido
    bgt  $a0, $t4, hc_invalid

    # Calcula a posicao do produto nos vetores
    addi $t0, $a0, -1           # t0 = indice = opcao - 1
    sll  $t1, $t0, 2            # t1 = indice * 4

    lw   $t2, estoque($t1)      # t2 = estoque do item
    blez $t2, hc_empty          # sem estoque -> esgotado

    lw   $t3, preco($t1)        # t3 = preco do item
    blt  $a1, $t3, hc_no_tickets    # saldo < preco -> nao pode comprar

    # Compra aprovada: atualiza saldo e estoque
    sub  $s1, $a1, $t3          # novo saldo = saldo - preco
    addi $t2, $t2, -1           # estoque - 1
    sw   $t2, estoque($t1)      # grava o novo estoque no vetor

    move $a0, $t0               # a0 = indice do produto
    jal  deliver                # imprime a mensagem de entrega
    # (aqui $t0-$t3 podem ter mudado, mas $s1 continua com o novo saldo)

    li   $v0, 1                 # continuar
    j    hc_return

hc_empty:
    li   $v0, 4
    la   $a0, sem_estoque
    syscall
    li   $v0, 1
    j    hc_return

hc_no_tickets:
    li   $v0, 4
    la   $a0, sem_tickets
    syscall
    li   $v0, 1
    j    hc_return

hc_invalid:
    li   $v0, 4
    la   $a0, opcao_invalida
    syscall
    li   $v0, 1
    j    hc_return

hc_exit:
    li   $v0, 0                 # sair

# Ponto unico de saida: devolve o saldo e restaura a pilha
hc_return:
    move $v1, $s1               # v1 = saldo final da operacao
    lw   $s1, 0($sp)            # restaura $s1 de quem chamou
    lw   $ra, 4($sp)            # restaura o endereco de retorno
    addi $sp, $sp, 8            # fecha o espaco da pilha
    jr   $ra

# =============================================================================
# deliver - imprime a mensagem de entrega do produto.
#   Em vez de varios blocos repetidos, busca o endereco da mensagem no vetor
#   entregas (mesma ideia do vetor nomes). Itens vindos do estoque.txt nao
#   tem frase propria (entregas[i] = 0): para eles a mensagem e montada
#   com o nome do item.
# Argumentos: $a0 = indice do produto
# Retorno:    nenhum
# Pilha:      nao usa (procedimento folha)
# =============================================================================
deliver:
    sll  $t0, $a0, 2            # t0 = indice * 4
    lw   $a0, entregas($t0)     # a0 = endereco da mensagem
    beq  $a0, $zero, dl_generica    # 0 -> item sem frase propria
    li   $v0, 4
    syscall
    jr   $ra

dl_generica:
    li   $v0, 4                 # "Entregue: "
    la   $a0, entrega_ini
    syscall
    lw   $a0, nomes($t0)        # nome do item
    li   $v0, 4
    syscall
    li   $v0, 4                 # ". Chegou hoje do fornecedor!"
    la   $a0, entrega_fim
    syscall
    jr   $ra

# =============================================================================
# load_stock - abastece a maquina com o conteudo do estoque.txt.
#   1. syscall 13 abre o arquivo (se falhar, avisa e mantem o estoque padrao)
#   2. syscall 14 le ate TAM_ARQUIVO bytes para buf_arquivo
#   3. syscall 16 fecha o arquivo
#   4. percorre o texto linha por linha (parse_line + add_item)
# Argumentos: nenhum
# Retorno:    nenhum (altera os vetores e num_produtos)
# Pilha:      salva $ra (chama outros procedimentos) e $s0-$s3
#   $s0 = ponteiro para o inicio da linha atual
#   $s1 = linhas aplicadas
#   $s2 = linhas ignoradas
#   $s3 = descritor do arquivo
# =============================================================================
load_stock:
    addi $sp, $sp, -20
    sw   $ra, 16($sp)
    sw   $s0, 12($sp)
    sw   $s1, 8($sp)
    sw   $s2, 4($sp)
    sw   $s3, 0($sp)

    # --- abre o arquivo: a0 = nome, a1 = 0 (somente leitura), a2 = modo ---
    li   $v0, 13
    la   $a0, arquivo_estoque
    li   $a1, 0
    li   $a2, 0
    syscall
    bltz $v0, ls_sem_arquivo    # descritor negativo -> arquivo nao existe
    move $s3, $v0               # s3 = descritor

    # --- le o conteudo: a0 = descritor, a1 = buffer, a2 = maximo ---
    li   $v0, 14
    move $a0, $s3
    la   $a1, buf_arquivo
    li   $a2, TAM_ARQUIVO
    syscall
    move $t0, $v0               # t0 = bytes lidos (negativo = erro)
    bgez $t0, ls_lido
    li   $t0, 0                 # erro na leitura -> trata como arquivo vazio
ls_lido:
    la   $t1, buf_arquivo
    add  $t1, $t1, $t0
    sb   $zero, 0($t1)          # coloca '\0' depois do ultimo byte lido

    # --- fecha o arquivo ---
    li   $v0, 16
    move $a0, $s3
    syscall

    # --- percorre as linhas ---
    la   $s0, buf_arquivo       # s0 = inicio da primeira linha
    li   $s1, 0                 # aplicadas = 0
    li   $s2, 0                 # ignoradas = 0

ls_loop:
    lb   $t0, 0($s0)
    beq  $t0, $zero, ls_fim     # chegou ao '\0' -> acabou o arquivo

    move $a0, $s0
    jal  parse_line             # v0 = proxima linha, v1 = 1 ok / 0 ruim / 2 pular
    move $s0, $v0

    beq  $v1, 2, ls_loop        # linha vazia ou comentario
    beq  $v1, $zero, ls_ignora  # formato invalido

    jal  add_item               # v0 = 1 se coube, 0 se a maquina esta cheia
    beq  $v0, $zero, ls_ignora
    addi $s1, $s1, 1            # aplicadas++
    j    ls_loop

ls_ignora:
    addi $s2, $s2, 1            # ignoradas++
    j    ls_loop

ls_fim:
    li   $v0, 4                 # "Linhas aplicadas: N"
    la   $a0, msg_arq_ok
    syscall
    li   $v0, 1
    move $a0, $s1
    syscall
    beq  $s2, $zero, ls_fim_nl  # nenhuma linha ruim -> nao mostra o aviso
    li   $v0, 4                 # "Linhas ignoradas: N"
    la   $a0, msg_arq_ign
    syscall
    li   $v0, 1
    move $a0, $s2
    syscall
ls_fim_nl:
    li   $v0, 4
    la   $a0, msg_nova_linha
    syscall
    j    ls_return

ls_sem_arquivo:
    li   $v0, 4
    la   $a0, msg_arq_falta
    syscall

ls_return:
    lw   $s3, 0($sp)
    lw   $s2, 4($sp)
    lw   $s1, 8($sp)
    lw   $s0, 12($sp)
    lw   $ra, 16($sp)
    addi $sp, $sp, 20
    jr   $ra

# =============================================================================
# parse_line - interpreta uma linha "nome;preco;quantidade".
#   Copia o nome para linha_nome e guarda preco e quantidade em
#   linha_preco e linha_qtd.
# Argumentos: $a0 = ponteiro para o inicio da linha
# Retorno:    $v0 = ponteiro para o inicio da proxima linha
#             $v1 = 1 linha valida, 0 linha invalida, 2 linha vazia/comentario
# Pilha:      salva $ra (chama read_num e skip_line) e $s0 (status da linha)
# =============================================================================
parse_line:
    addi $sp, $sp, -8
    sw   $ra, 4($sp)
    sw   $s0, 0($sp)

    li   $s0, 2                 # status padrao: pular
    lb   $t0, 0($a0)
    beq  $t0, 10, pl_pular      # '\n'  -> linha vazia
    beq  $t0, 13, pl_pular      # '\r'  -> linha vazia (arquivo do Windows)
    beq  $t0, '#', pl_pular     # '#'   -> comentario

    li   $s0, 0                 # a partir daqui, so vira 1 se tudo der certo

    # --- copia o nome ate o ';' ---
    la   $t1, linha_nome        # t1 = destino
    li   $t2, 0                 # t2 = tamanho do nome
pl_nome:
    lb   $t0, 0($a0)
    beq  $t0, ';', pl_nome_fim
    beq  $t0, 10, pl_pular      # acabou a linha sem ';' -> invalida
    beq  $t0, 13, pl_pular
    beq  $t0, $zero, pl_pular
    bge  $t2, 39, pl_pular      # nome grande demais (39 + '\0' = 40 bytes)
    sb   $t0, 0($t1)
    addi $t1, $t1, 1
    addi $t2, $t2, 1
    addi $a0, $a0, 1
    j    pl_nome
pl_nome_fim:
    beq  $t2, $zero, pl_pular   # nome vazio -> invalida
    sb   $zero, 0($t1)          # termina o nome com '\0'
    addi $a0, $a0, 1            # pula o ';'

    # --- preco (precisa ser >= 1 e seguido de ';') ---
    jal  read_num               # v0 = numero (-1 se nao tem digito), v1 = ponteiro
    move $a0, $v1
    blez $v0, pl_pular          # preco 0 ou ausente -> invalida
    sw   $v0, linha_preco
    lb   $t0, 0($a0)
    bne  $t0, ';', pl_pular
    addi $a0, $a0, 1            # pula o ';'

    # --- quantidade (>= 0, seguida de fim de linha) ---
    jal  read_num
    move $a0, $v1
    bltz $v0, pl_pular          # sem digitos -> invalida
    sw   $v0, linha_qtd
    lb   $t0, 0($a0)
    beq  $t0, 10, pl_ok
    beq  $t0, 13, pl_ok
    beq  $t0, $zero, pl_ok
    j    pl_pular               # sobrou lixo depois da quantidade

pl_ok:
    li   $s0, 1                 # linha valida

pl_pular:
    jal  skip_line              # v0 = inicio da proxima linha (a0 = onde parou)
    move $v1, $s0
    lw   $s0, 0($sp)
    lw   $ra, 4($sp)
    addi $sp, $sp, 8
    jr   $ra

# =============================================================================
# read_num - converte os digitos a partir de um ponteiro em numero.
#   Mesma ideia do read_int, mas lendo do texto do arquivo.
# Argumentos: $a0 = ponteiro para o primeiro caractere
# Retorno:    $v0 = numero lido, ou -1 se nao havia digito (ou > 6 digitos)
#             $v1 = ponteiro para o primeiro caractere depois dos digitos
# Pilha:      nao usa (procedimento folha)
# =============================================================================
read_num:
    li   $v0, 0                 # v0 = numero sendo montado
    li   $t2, 0                 # t2 = quantos digitos
rn_loop:
    lb   $t0, 0($a0)
    blt  $t0, '0', rn_fim
    bgt  $t0, '9', rn_fim
    addi $t0, $t0, -48          # caractere -> valor
    mul  $v0, $v0, 10
    add  $v0, $v0, $t0
    addi $t2, $t2, 1
    addi $a0, $a0, 1
    j    rn_loop
rn_fim:
    move $v1, $a0
    beq  $t2, $zero, rn_invalido
    bgt  $t2, 6, rn_invalido    # evita estouro, igual ao read_int
    jr   $ra
rn_invalido:
    li   $v0, -1
    jr   $ra

# =============================================================================
# skip_line - avanca ate o comeco da proxima linha.
# Argumentos: $a0 = ponteiro em qualquer posicao da linha
# Retorno:    $v0 = ponteiro logo apos o '\n' (ou no '\0' final)
# Pilha:      nao usa (procedimento folha)
# =============================================================================
skip_line:
    move $v0, $a0
sk_loop:
    lb   $t0, 0($v0)
    beq  $t0, $zero, sk_fim     # fim do arquivo: fica parado no '\0'
    addi $v0, $v0, 1
    bne  $t0, 10, sk_loop       # ainda nao passou pelo '\n'
sk_fim:
    jr   $ra

# =============================================================================
# str_equal - compara duas strings terminadas em '\0'.
# Argumentos: $a0 = endereco da 1a string, $a1 = endereco da 2a string
# Retorno:    $v0 = 1 se forem iguais, 0 se forem diferentes
# Pilha:      nao usa (procedimento folha)
# =============================================================================
str_equal:
    lb   $t0, 0($a0)
    lb   $t1, 0($a1)
    bne  $t0, $t1, se_diferente
    beq  $t0, $zero, se_igual   # chegaram juntas ao '\0'
    addi $a0, $a0, 1
    addi $a1, $a1, 1
    j    str_equal
se_igual:
    li   $v0, 1
    jr   $ra
se_diferente:
    li   $v0, 0
    jr   $ra

# =============================================================================
# find_product - procura um nome no vetor nomes.
# Argumentos: $a0 = endereco do nome procurado
# Retorno:    $v0 = indice do produto, ou -1 se nao existir
# Pilha:      salva $ra (chama str_equal) e $s0-$s2
#   $s0 = nome procurado, $s1 = i, $s2 = num_produtos
# =============================================================================
find_product:
    addi $sp, $sp, -16
    sw   $ra, 12($sp)
    sw   $s0, 8($sp)
    sw   $s1, 4($sp)
    sw   $s2, 0($sp)

    move $s0, $a0
    li   $s1, 0
    lw   $s2, num_produtos
fp_loop:
    bge  $s1, $s2, fp_nao_achou
    sll  $t0, $s1, 2
    lw   $a1, nomes($t0)        # a1 = nomes[i]
    move $a0, $s0
    jal  str_equal
    bne  $v0, $zero, fp_achou
    addi $s1, $s1, 1
    j    fp_loop
fp_achou:
    move $v0, $s1
    j    fp_return
fp_nao_achou:
    li   $v0, -1
fp_return:
    lw   $s2, 0($sp)
    lw   $s1, 4($sp)
    lw   $s0, 8($sp)
    lw   $ra, 12($sp)
    addi $sp, $sp, 16
    jr   $ra

# =============================================================================
# add_item - aplica a linha lida (linha_nome, linha_preco, linha_qtd).
#   Se o item ja existe: estoque += quantidade e o preco e atualizado.
#   Se nao existe: cadastra no proximo indice livre (ate MAX_PRODUTOS).
# Argumentos: nenhum (usa linha_nome, linha_preco e linha_qtd)
# Retorno:    $v0 = 1 se aplicou, 0 se a maquina esta cheia
# Pilha:      salva $ra (chama find_product)
# =============================================================================
add_item:
    addi $sp, $sp, -4
    sw   $ra, 0($sp)

    la   $a0, linha_nome
    jal  find_product           # v0 = indice ou -1
    lw   $t2, linha_preco
    lw   $t3, linha_qtd
    bltz $v0, ai_novo

    # --- reposicao de um item que ja existe ---
    sll  $t1, $v0, 2
    lw   $t4, estoque($t1)
    add  $t4, $t4, $t3          # estoque antigo + quantidade nova
    sw   $t4, estoque($t1)
    sw   $t2, preco($t1)
    li   $v0, 1
    j    ai_return

ai_novo:
    lw   $t0, num_produtos      # t0 = indice livre
    bge  $t0, MAX_PRODUTOS, ai_cheio
    sll  $t1, $t0, 2            # t1 = indice * 4

    # destino do nome: nomes_extra + indice * TAM_NOME
    li   $t5, TAM_NOME
    mul  $t5, $t0, $t5
    la   $t6, nomes_extra
    add  $t6, $t6, $t5          # t6 = onde o nome vai morar
    sw   $t6, nomes($t1)        # nomes[i] aponta para la

    la   $t7, linha_nome        # copia linha_nome -> t6 (incluindo o '\0')
ai_copia:
    lb   $t8, 0($t7)
    sb   $t8, 0($t6)
    addi $t7, $t7, 1
    addi $t6, $t6, 1
    bne  $t8, $zero, ai_copia

    sw   $t2, preco($t1)
    sw   $t3, estoque($t1)
    sw   $zero, entregas($t1)   # sem frase propria -> deliver monta uma
    addi $t0, $t0, 1
    sw   $t0, num_produtos      # cardapio ganhou um item
    li   $v0, 1
    j    ai_return

ai_cheio:
    li   $v0, 0

ai_return:
    lw   $ra, 0($sp)
    addi $sp, $sp, 4
    jr   $ra
