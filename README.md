# Bandejão Express MIPS

Máquina de vendas do Restaurante Universitário escrita em Assembly MIPS para o simulador MARS.
Trabalho da disciplina **Arquitetura e Organização de Computadores** da UNIFESP, **CRIATHON MIPS 2026**.

---

## 1. Apresentação

**Produto:** Bandejão Express, uma vending machine bem-humorada do RU. O usuário paga com tickets do RU e recebe o troco em "balas de canela".

**Integrantes:**

- Eloah Rodrigues Silva
- Lucas de Melo Tomaz
- Soraia Machado Abdouni

**Objetivo:** aplicar os conceitos da disciplina (procedimentos, pilha, vetores, laços, desvios, acesso à memória e syscalls) em um programa interativo completo no MARS.

**Funcionalidades:**

- Abastecimento automático ao ligar: lê o arquivo `estoque.txt` (o "caminhão do fornecedor"), repõe itens que já existem e cadastra itens novos no cardápio.
- Se o arquivo não existir, avisa e usa o estoque padrão de 5 itens.
- Pede o saldo inicial de tickets e valida a entrada (letras, sinal negativo ou só Enter são recusados sem travar o MARS).
- Cardápio montado a partir de vetores, com preço e estoque sempre atualizados e o aviso "(ESGOTADO)" quando um item acaba.
- Compra com verificação de código, estoque e saldo, cada caso com uma mensagem própria.
- Mensagem de entrega temática para cada item; itens vindos do arquivo recebem uma mensagem montada com o nome.
- Saída com `0`, mostrando o troco final em balas de canela.

---

## 2. Como executar

| Item | Valor |
|---|---|
| Arquivo principal | `src/main.asm` |
| Arquivo de estoque (opcional) | `estoque.txt` (exemplo na raiz do repositório) |
| Simulador | MARS 4.5 (Missouri State University) |
| Configurações do MARS | Padrão. As pseudo-instruções precisam estar permitidas (*Settings → Permit extended (pseudo) instructions*, que já vem marcada). *Delayed branching* desmarcado (padrão). |

### Onde colocar o `estoque.txt`

O MARS procura o `estoque.txt` na **pasta de onde o MARS foi aberto**, e não na pasta do `main.asm`. Escolha uma das opções:

- copie o `estoque.txt` para a mesma pasta do `Mars4_5.jar` e abra o MARS normalmente; ou
- abra o MARS pelo terminal estando na raiz do repositório: `java -jar caminho/para/Mars4_5.jar`.

Se o arquivo não for encontrado, o programa mostra `[Fornecedor] estoque.txt nao encontrado. Usando o estoque padrao.` e funciona normalmente com os 5 itens fixos.

### Passos

1. Abra o MARS 4.5 e carregue `src/main.asm` (*File → Open*).
2. Monte o programa (*Run → Assemble* ou F3).
3. Execute (*Run → Go* ou F5).
4. Veja a mensagem do fornecedor (quantas linhas do `estoque.txt` foram aplicadas).
5. Digite a quantidade de tickets no painel **Run I/O** e tecle Enter.
6. Digite o número do item do cardápio para comprar. Depois de cada compra aparecem os tickets restantes e o cardápio de novo.
7. Digite `0` para sair e ver o troco final.

### Comandos

| Entrada | Ação |
|---|---|
| `1` a `N` | Compra o item N do cardápio (N vai de 5 a 10, conforme o `estoque.txt`) |
| `0` | Sai e mostra o troco |
| Qualquer outra coisa | "Codigo nao existe no cardapio!" e o saldo não muda |

### Formato do `estoque.txt`

Uma linha por item, sem espaços em volta do `;`:

```
nome;preco;quantidade
```

- Nome igual ao de um item do cardápio: a quantidade é somada ao estoque e o preço é atualizado.
- Nome novo: o item entra no cardápio (até 10 itens no total: os 5 fixos e mais 5 novos).
- Linhas vazias ou começando com `#` são puladas.
- Linhas fora do formato (sem `;`, preço 0, letras no lugar de números, sobra depois da quantidade, nome vazio) são contadas como ignoradas.
- Arquivos do Windows (`\r\n`) e última linha sem Enter funcionam.

Exemplo incluído no repositório:

```
# Bandejao Express - carga do fornecedor
# formato: nome;preco;quantidade
Suco Sabor 'Cor';1;10
Frango Desossado;12;2
Pudim de Leite Condensado Vencido Ontem;4;3
Cafe Requentado das 7h;1;6
Pao de Queijo sem Queijo;2;5
```

---

## 3. Organização do código

### Estrutura do repositório

```
README.md        documentação completa (este arquivo)
estoque.txt      exemplo de abastecimento lido ao ligar
src/main.asm     código-fonte MIPS (arquivo principal)
```

A versão final está identificada pela tag `entrega-final`.

Todo o código está em `src/main.asm`. Cada procedimento tem um cabeçalho de comentários com argumentos, retorno e uso da pilha, e os trechos menos óbvios têm comentários por linha.

### Procedimentos

| Procedimento | Função | Argumentos → Retorno | Pilha |
|---|---|---|---|
| `main` | Chama `load_stock`, lê o saldo e repete o ciclo menu → opção → compra até a saída | — | — |
| `read_int` | Lê uma linha (syscall 8) e converte para inteiro, caractere por caractere | — → `$v0` = número ou -1 | Folha, não usa |
| `show_menu` | Imprime o cardápio percorrendo os vetores `nomes`, `preco` e `estoque` | — → — | Folha, não usa |
| `handle_choice` | Valida a opção (sair, código, estoque, saldo) e faz a compra | `$a0` = opção, `$a1` = saldo → `$v0` = continuar?, `$v1` = novo saldo | Salva `$ra` e `$s1` (chama `deliver`) |
| `deliver` | Imprime a mensagem de entrega do item (própria ou genérica) | `$a0` = índice → — | Folha, não usa |
| `load_stock` | Abre, lê e fecha o `estoque.txt` (syscalls 13, 14, 16) e aplica cada linha | — → — | Salva `$ra` e `$s0`–`$s3` |
| `parse_line` | Valida uma linha `nome;preco;quantidade` e guarda os campos | `$a0` = início da linha → `$v0` = próxima linha, `$v1` = 1 ok / 0 inválida / 2 pular | Salva `$ra` e `$s0` |
| `read_num` | Converte dígitos do texto do arquivo em número | `$a0` = ponteiro → `$v0` = número ou -1, `$v1` = ponteiro após os dígitos | Folha, não usa |
| `skip_line` | Avança até o começo da próxima linha | `$a0` = ponteiro → `$v0` = próxima linha | Folha, não usa |
| `str_equal` | Compara duas strings terminadas em `\0` | `$a0`, `$a1` = strings → `$v0` = 1 iguais / 0 diferentes | Folha, não usa |
| `find_product` | Procura um nome no vetor `nomes` | `$a0` = nome → `$v0` = índice ou -1 | Salva `$ra` e `$s0`–`$s2` |
| `add_item` | Repõe um item existente ou cadastra um novo | — (usa `linha_nome`, `linha_preco`, `linha_qtd`) → `$v0` = 1 aplicou / 0 cheia | Salva `$ra` |

### Estruturas de dados

| Dado | Tipo | Uso |
|---|---|---|
| `nomes` | vetor de 10 `.word` (endereços) | Nome de cada item; posições 5 a 9 apontam para `nomes_extra` |
| `preco` | vetor de 10 `.word` | Preço em tickets |
| `estoque` | vetor de 10 `.word` | Unidades disponíveis; diminui a cada compra |
| `entregas` | vetor de 10 `.word` (endereços) | Mensagem de entrega; 0 = usar a mensagem genérica |
| `num_produtos` | `.word` | Quantos itens o cardápio tem agora (5 a 10) |
| `buffer` | 16 bytes | Texto digitado pelo usuário |
| `buf_arquivo` | 1025 bytes | Conteúdo bruto do `estoque.txt` |
| `linha_nome`, `linha_preco`, `linha_qtd` | 40 bytes + 2 `.word` | Campos da linha em análise |
| `nomes_extra` | 400 bytes | Nomes dos itens novos (item `i` em `nomes_extra + i × 40`) |

Todos os vetores usam o mesmo índice: o elemento `i` fica em `base + i × 4`, calculado com `sll $t1, $t0, 2`.

**Registradores principais:** `$s0` guarda o saldo durante todo o programa; `$a0`/`$a1` levam argumentos; `$v0`/`$v1` trazem os retornos; `$t0`–`$t9` são temporários.

### Onde cada requisito técnico é atendido

| Requisito | Onde |
|---|---|
| Executa no MARS com instruções claras | Seção 2 deste README; cabeçalho de `src/main.asm` |
| Entrada do usuário e saída relacionada | `read_int` (saldo e opção), `show_menu`, `handle_choice`, `deliver`, `exit_program` |
| Laços e desvios com função real | Laços: `ask_tickets`, `main_loop`, `ri_loop`, `sm_loop`, `ls_loop`, `pl_nome`, `rn_loop`, `fp_loop`, `ai_copia`. Decisões: verificações de `handle_choice`, validação de `parse_line` |
| Vetor, matriz ou string | Vetores `nomes`, `preco`, `estoque`, `entregas`; strings em `buffer`, `buf_arquivo`, `nomes_extra` (percorridas byte a byte com `lb`/`sb`) |
| Pelo menos 3 procedimentos com `$a`/`$v` | 11 procedimentos além do `main` (tabela acima) |
| Preservação de `$s`/`$ra` e uso justificado da pilha | `handle_choice`, `load_stock`, `parse_line`, `find_product` e `add_item` (cada cabeçalho explica por que salva cada registrador) |
| Tratamento de entrada inválida | `read_int` (letras, sinal, vazio, mais de 6 dígitos), `ask_tickets`, `hc_invalid`, `hc_empty`, `hc_no_tickets`; linhas inválidas do arquivo em `parse_line` |
| Forma clara de sair | Opção `0` → `hc_exit` → `exit_program` (syscall 10) |
| Estado que muda + estrutura de dados | Saldo em `$s0`, vetor `estoque` e `num_produtos` mudam durante a execução |
| Pelo menos 100 instruções úteis | 391 linhas (abaixo) |

### Linhas úteis de instruções MIPS

O `src/main.asm` tem **391 linhas de instruções MIPS** no segmento `.text`, sem contar rótulos, diretivas, dados, linhas em branco e comentários. Cada linha conta uma vez, mesmo que seja uma pseudo-instrução que o MARS expande em mais de uma instrução de máquina.

| Procedimento | Linhas |
|---|---|
| `main` (com `ask_tickets`, `main_loop`, `exit_program`) | 42 |
| `read_int` | 24 |
| `show_menu` | 51 |
| `handle_choice` | 42 |
| `deliver` | 16 |
| `load_stock` | 70 |
| `parse_line` | 48 |
| `read_num` | 17 |
| `skip_line` | 6 |
| `str_equal` | 11 |
| `find_product` | 25 |
| `add_item` | 39 |
| **Total** | **391** |

**Syscalls usadas:** 1 (imprimir inteiro), 4 (imprimir string), 8 (ler string), 10 (sair), 13 (abrir arquivo), 14 (ler arquivo), 16 (fechar arquivo).

---

## 4. Testes

Executados no MARS 4.5 com o `src/main.asm` da versão final. O resultado observado reproduz as linhas mais importantes da saída do console.

### Teste 1: funcionamento normal (com o `estoque.txt` de exemplo)

| | |
|---|---|
| **Preparação** | `estoque.txt` de exemplo na pasta de onde o MARS foi aberto |
| **Entradas** | `20` (tickets), `7`, `1`, `5`, `0` |
| **Resultado esperado** | 5 linhas aplicadas. Suco passa a 15 unidades, Frango a preço 12 com 3 unidades, e 3 itens novos (6 a 8) entram no cardápio. Item 7 (1 ticket) deixa 19, Suco (1) deixa 18, Frango (12) deixa 6. Troco final 6. |
| **Resultado observado** | `[Fornecedor] Caminhao descarregado! Linhas aplicadas: 5`; cardápio com 8 itens, incluindo `5 - Frango Desossado - 12 tickets (restam 3)` e `7 - Cafe Requentado das 7h - 1 ticket (restam 6)`; `Entregue: Cafe Requentado das 7h. Chegou hoje do fornecedor!` → `Tickets restantes: 19`; Suco → `18`; Frango → `6`; `Troco final: 6 balas de canela`. Igual ao esperado. |

### Teste 2: entrada inválida (linha com preço 0 no `estoque.txt`)

| | |
|---|---|
| **Preparação** | `estoque.txt` com duas linhas: `Item B;0;4` e `Item OK;2;3` |
| **Entradas** | `5` (tickets), `6`, `0` |
| **Resultado esperado** | A linha com preço 0 é recusada e contada como ignorada, e `Item B` não aparece. `Item OK` entra como item 6; comprá-lo (2 tickets) deixa 3. |
| **Resultado observado** | `Linhas aplicadas: 1` e `Linhas ignoradas (formato invalido ou maquina cheia): 1`; cardápio com 6 itens, o último `6 - Item OK - 2 tickets (restam 3)`; `Entregue: Item OK. Chegou hoje do fornecedor!` → `Tickets restantes: 3`; `Troco final: 3 balas de canela`. Igual ao esperado. |

### Teste 3: situação limite (sem o `estoque.txt`)

| | |
|---|---|
| **Preparação** | Nenhum `estoque.txt` na pasta de onde o MARS foi aberto |
| **Entradas** | `10` (tickets), `1`, `0` |
| **Resultado esperado** | Aviso de arquivo ausente e cardápio padrão com 5 itens. Comprar o Suco deixa 9 tickets; troco 9. O programa funciona como a versão sem arquivo. |
| **Resultado observado** | `[Fornecedor] estoque.txt nao encontrado. Usando o estoque padrao.`; cardápio com os 5 itens fixos; `Entregue: Suco Sabor 'Cor'. Parece suco, pelo menos!` → `Tickets restantes: 9`; `Troco final: 9 balas de canela`. Igual ao esperado. |

---

## 5. Vídeo

Demonstração do programa funcionando (até 2 minutos): https://youtu.be/_uH8Nbr5Qxk

---

## 6. Participação dos integrantes

Levantada pelo histórico de commits do repositório (autor de cada commit).

| Integrante | Contribuição | Commits |
|---|---|---|
| Eloah Rodrigues Silva | Controle de estoque com vetor e verificação de item esgotado; preparação do catálogo para um número variável de produtos (`num_produtos`, `MAX_PRODUTOS`); mensagem de entrega genérica para itens sem frase própria | `a31adb0`, `c0b5212`, `1e7955e` |
| Lucas de Melo Tomaz | Refatoração e documentação das convenções de registradores e pilha; versão com menu montado por vetores, `read_int` e `deliver`; leitura do `estoque.txt` com as syscalls 13, 14 e 16 (`load_stock`); procedimentos auxiliares de texto (`skip_line`, `read_num`, `str_equal`); `estoque.txt` de exemplo; README final | `258407c`, `522c084`, `39890c3`, `43f5fa2`, `f3ff0e0`, commit do README final |
| Soraia Machado Abdouni | Criação do repositório e do primeiro README; primeira versão do menu interativo; tema do Restaurante Universitário (Bandejão Express); interpretação das linhas `nome;preco;quantidade` (`parse_line`); aplicação do estoque com `find_product` e `add_item` | `ef5744e`, `5070e06`, `a982538`, `beb3588`, `87c9384` |

---

## 7. Uso de IA e outras fontes

| Ferramenta / material | Finalidade | Como a correção foi verificada |
|---|---|---|
| Claude (Anthropic) | Revisão do código em relação ao enunciado; sugestão de trocar a syscall 5 por `read_int`, montar o menu a partir de vetores e juntar as cinco mensagens de entrega em `deliver` | Entradas de teste executadas no MARS (letras, negativos, compra, esgotado, sem tickets, saída) e comparação da saída antes e depois de cada mudança |
| Claude (Anthropic) | Implementação da leitura do `estoque.txt` (`load_stock`, `parse_line`, `read_num`, `skip_line`, `str_equal`, `find_product`, `add_item`), dividida em 8 commits | Cada commit montado e executado no MARS 4.5; saída dos commits que não mudam comportamento comparada byte a byte com a versão anterior; testes com arquivo de exemplo, arquivo com linhas inválidas, arquivo vazio e sem arquivo (seção 4) |
| Claude (Anthropic) | Rascunho deste README | Conteúdo conferido pelo grupo com o código e com as execuções no MARS |
| Livro *Introdução à arquitetura e à organização de computadores* (Saito e Hiroki) | Referência teórica sobre a arquitetura MIPS, procedimentos e pilha | Conceitos aplicados no código e conferidos nas execuções no MARS |
| Vídeo no YouTube sobre pilha e vetores em Assembly (https://www.youtube.com/watch?v=u_-oQx_4jvo) | Estudo do uso da pilha (stack) e das chamadas de procedimentos | Comparação com o uso de `$sp`, `$ra` e `$s` nos procedimentos, acompanhado passo a passo no MARS |
| Material da disciplina e ajuda do MARS (*Help → MIPS → Syscalls*) | Referência das instruções e das syscalls 13, 14 e 16 | Consulta direta |

**Mudança de arquitetura e gestão do repositório:** a IA ajudou a reorganizar a arquitetura do código para acomodar o novo `estoque.txt` (a constante de 5 produtos virou a variável `num_produtos`, os vetores passaram a ter 10 posições e os nomes dos itens novos ganharam a área `nomes_extra`) e auxiliou em questões de gestão do repositório, como dividir as mudanças em commits pequenos e com mensagens descritivas.

**Trabalho em grupo:** todos os integrantes estudaram o programa completo, inclusive as partes feitas com apoio de IA. O grupo fez chamadas para rodar o código juntos no MARS e usou chats para debater os passos do desenvolvimento, sempre compartilhando fontes e conhecimentos sobre o projeto entre si.

---

## 8. Limitações conhecidas

- O estoque não é salvo: as compras não alteram o `estoque.txt`, e cada execução começa de novo pelo estoque padrão mais o arquivo.
- O `estoque.txt` precisa estar na pasta de onde o MARS foi aberto, não na pasta do `main.asm`.
- O arquivo é lido só até 1024 bytes; o que passar disso é descartado (a última linha pode ser cortada).
- No máximo 10 itens no cardápio (5 fixos + 5 novos). Itens novos além disso são contados como ignorados.
- Nomes vindos do arquivo têm até 39 caracteres, não podem ter espaços em volta do `;` e são comparados exatamente (maiúsculas, minúsculas e espaços contam).
- Acentos no `estoque.txt` podem aparecer errados no console do MARS; recomenda-se escrever sem acento.
- Itens novos recebem uma mensagem de entrega genérica, não uma frase própria.
- Entradas numéricas com mais de 6 dígitos são recusadas (para evitar estouro).
- O troco usa sempre o plural: "1 balas de canela".
