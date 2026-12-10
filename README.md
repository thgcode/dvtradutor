# Tradutor do sistema Dosvox
Este repositório visa abrigar o tradutor do sistema Dosvox, com adaptações para
compilar com o FPC (Free Pascal Compiler) e para funcionar com a pipeline que
estamos criando para o repositório de modificações do [Edivox](https://github.com/JosielSantos/edivox).

## Auxiliar SAPI de 32 bits

O código do auxiliar fica em [src/dvsapi32](src/dvsapi32).

Com o FPC e o alvo i386-win32 instalados, execute `build-sapi32.bat`.
O script gera `dvsapi32.exe` em `build/sapi32`. Passe um diretório como
primeiro argumento para escolher outro destino.

Distribua o auxiliar ao lado do executável de 64 bits que usa o
dvtradutor. A unit `dvsapi` inicia o auxiliar sob demanda para as vozes
COM SAPI 4, 5 e 54. O processo auxiliar roda sem janela nem console e
vigia o término do processo que o iniciou por um handle herdado. As APIs
da ponte estão disponíveis a partir do Windows 7.

## Créditos
Este código foi produzido pela equipe do [Projeto Dosvox](http://intervox.nce.ufrj.br/dosvox/) (NCE/UFRJ). Fiz leves
modificações para compilar no FPC, mas o crédito todo deve ser dado a eles.
