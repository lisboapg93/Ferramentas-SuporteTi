# Painel de Suporte TI

Menu em PowerShell com as soluções mais comuns do suporte para Windows 10 e 11. Leve, sem instalação, e usa principalmente recursos que já vêm no Windows.

**[⬇ Baixar a versão mais recente (SuporteTi.zip)](https://github.com/lisboapg93/Ferramentas-SuporteTi/releases/latest/download/SuporteTi.zip)**

## Como usar

1. Baixe o ZIP, clique em **Extrair tudo** e deixe a pasta no PC ou num pendrive (não abra de dentro do ZIP nem direto da rede).
2. Dê dois cliques em **`Abrir Painel TI.bat`** e aceite a permissão de administrador. A pasta `Arquivos` precisa ficar ao lado dele.
3. Escolha a opção pelo número. O painel mostra o tempo estimado e só começa depois que você confirmar.

Log, relatórios e backups ficam em `C:\ProgramData\PainelTI\`.

## O que ele faz

- **Diagnóstico:** por que o PC está lento, tela azul, saúde do disco e da bateria, Wi-Fi, câmera e microfone, e um check-up completo com relatório.
- **Limpeza e reparo:** limpeza de disco, reparo do Windows (DISM, SFC e chkdsk), serviços travados, menu Iniciar, apps da Loja, WMI, ponto de restauração.
- **Rede e impressão:** testes de conexão, reset de rede, fila de impressão travada.
- **Drivers e programas:** drivers desconhecidos, atualização, backup e restauração.
- **Microsoft 365:** login travado do Office e do Teams, reparo do Office e do Outlook.
- **Usuários e dados:** backup antes de formatar, perfis corrompidos, contas locais, BitLocker.
- **Vários PCs:** inventário pela rede, com relatório.
- **Windows não inicia:** ferramenta de emergência para a tela de recuperação.

## Problemas mais comuns

| Problema | Use, nesta ordem |
|---|---|
| PC lento | Diagnóstico de lentidão → Programas que abrem com o Windows → Limpeza de temporários |
| Disco cheio | O que mais ocupa espaço no disco → Limpeza de temporários → Limpeza de disco avançada |
| Sem internet | Testes de conectividade → Limpar cache de DNS → Reset de rede |
| Impressora não imprime | Limpar fila de impressão → Listar impressoras |
| Windows com erros ou travando | Eventos críticos → DISM → SFC |
| Tela azul | Análise de tela azul (aponta o driver culpado) → Saúde do disco → Dispositivos com erro |
| Menu Iniciar não abre | Reparar o menu Iniciar e a barra de tarefas → DISM → SFC |
| Vai formatar ou trocar de PC | Veja o [passo a passo](docs/GUIA.md#formatar-ou-trocar-de-pc) |
| Windows não inicia | Veja a [ferramenta de emergência](docs/GUIA.md#windows-não-inicia-ferramenta-de-emergência) |

Lista completa, cuidados, glossário e configuração para empresas no **[guia completo](docs/GUIA.md)**. Novidades de cada versão no [CHANGELOG](CHANGELOG.md).

## Antes de usar

O painel roda como administrador e algumas opções alteram o sistema. Faça backup do que for importante e leia os [cuidados](docs/GUIA.md#cuidados).

## Licença

[MIT](LICENSE): use, modifique e compartilhe à vontade, mantendo o aviso de autoria. Fornecido sem garantia.
