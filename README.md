# Campo Minado em Assembly x86-64

Jogo **Campo Minado** em **Assembly x86-64** NASM para Linux\
Desenvolvido para a disciplina de **Arquitetura de Computadores** da UTFPR.

Alunos:\
Ayumi Duarte Fukita\
Gabriel Luan Leonart

## Compilação

```
git clone https://github.com/g-leonart/CampoMinadox86.git
cd CampoMinadox86
nasm -f elf64 campoMinado.asm -o campoMinado.o
ld campoMinado.o -o campoMinado
./campoMinado
```
