# Changelog

Todas as mudanças do painel. Segue o [versionamento semântico](https://semver.org/lang/pt-BR/): `MAIOR.MENOR.CORREÇÃO`.

## [3.5.1] - 2026-12-18

### Alterado
- **Download mais enxuto:** o ZIP agora traz só o `Abrir Painel TI.bat` e a pasta `Arquivos`. O guia e o histórico de versões ficam no GitHub.
- Para atualizar, apague a pasta antiga e extraia a nova. Se você usa o `computadores.txt`, guarde-o e coloque ao lado do `Abrir Painel TI.bat` ou dentro de `Arquivos`.

## [3.5.0] - 2026-12-18

### Alterado
- **Menu reorganizado** (os números das opções mudaram): Diagnóstico vem primeiro, com o check-up completo e o diagnóstico de lentidão no topo. A Manutenção foi dividida em **Limpeza e disco** e **Reparo do Windows**.
- **DISM antes do SFC** no menu, nas dicas e no guia: o DISM conserta a imagem de onde o SFC tira as cópias boas. Ao terminar, o DISM oferece rodar o SFC em seguida.

### Corrigido
- DISM que termina pedindo para reiniciar (código 3010) não aparece mais como falha.

## [3.4.0] - 2026-12-18

### Adicionado
- **Reparar o menu Iniciar e a barra de tarefas:** reinicia o menu, a pesquisa e a barra; registra os componentes de novo; no Windows 11, volta os itens fixados ao padrão, guardando a lista atual.
- **Reparar ou reinstalar os apps da Loja:** limpa o cache da Loja, repara os apps do usuário sem apagar dados e reinstala apps do Windows que faltam (Loja, Calculadora, Fotos, Ferramenta de Captura...).
- **Reparar o WMI:** testa o WMI e, se preciso, reinicia o serviço, repara o repositório ou, em último caso, zera. Faz cópia antes; zerar pede para digitar ZERAR e é bloqueado em servidores.
- Check-up completo agora testa o WMI.

## [3.3.1] - 2026-12-18

### Corrigido
- **Alerta falso de "Defender e/ou Firewall desligados"** em PC com outro antivírus (Kaspersky, ESET...). O painel agora consulta a Central de Segurança do Windows, mostra o nome do antivírus ativo e só alerta se nada estiver protegendo o PC.
- **Desligar/ligar Defender e Firewall:** não tenta mais mexer no que é controlado por outro antivírus ou firewall.
- **Religação automática em 60 min:** só é agendada se algo foi mesmo desligado, e religa só o que o painel desligou.
- **Inventário de vários PCs:** mostra o nome do antivírus de terceiros em vez de marcar "Defender desligado".

## [3.3.0] - 2026-12-17

### Adicionado
- **Análise de tela azul** (Diagnóstico): lista as telas azuis dos últimos 90 dias lendo os relatórios `.dmp` e o histórico do Windows, explica a causa provável de cada código e, com o depurador da Microsoft (WinDbg, instalado pelo painel se faltar), aponta o driver culpado com fabricante e versão. Copia os relatórios para um `.zip` e liga a gravação de relatórios quando está desligada.
- **Perfis de usuário** (novo grupo Usuários e perfis): detecta perfil temporário/corrompido, corrige o perfil temporário pelo registro (com backup `.reg`), recria perfil corrompido renomeando a pasta antiga, copia os dados do perfil antigo para o novo e apaga perfis sem uso há mais de 90 dias.
- **Contas locais e administradores:** ativar/desativar, redefinir senha, desbloquear, pôr ou tirar do grupo Administradores, com proteção contra tirar o próprio admin ou o último.
- **Inventário de vários PCs da rede** (TI): coleta remota, sem alterar nada, com relatório `.html` e `.csv`. Lista de PCs digitada, de arquivo ou do Active Directory.
- Check-up completo agora inclui telas azuis e perfis.

### Corrigido
- `winget` e WinDbg: com mais de uma versão instalada, o painel escolhia a mais antiga (versão comparada como texto).

## [3.2.0] - 2026-12-17

### Adicionado
- **Ferramenta de emergência** (`Recuperar Windows.cmd`) para quando o Windows não inicia. Roda no Prompt de Comando da tela de recuperação do Windows (sem PowerShell). Opções: salvar arquivos do usuário, destravar BitLocker, reparar a inicialização, desfazer atualização pela metade, remover atualização ou driver recente, ponto de restauração, modo de segurança, chkdsk, SFC e DISM (com o pendrive de instalação).
- O painel instala a ferramenta sozinho em `C:\PainelTI\RECUPERAR.cmd` ao abrir (pasta protegida: usuários comuns não alteram) e tem a opção **Ferramenta de emergência** no grupo TI, com o passo a passo.

### Corrigido
- **Corrigir registro:** não acusa mais como "quebrada" uma entrada que aponta para um disco travado pelo BitLocker.
- **Limpezas:** se a própria pasta a limpar for um atalho de pasta (junção), ela é ignorada em vez de apagar o destino.
- **Dispositivos com erro:** o "procurar drivers no Windows Update" testa a internet antes de perguntar, como as outras opções.

## [3.1.3] - 2026-12-17

### Alterado
- Opções que precisam de internet: o painel testa a conexão sozinho. Com internet, só pergunta "Começar agora?"; sem internet, avisa e volta ao menu (não deixa começar).
- O teste de internet baixa o arquivo de teste da Microsoft e confere o conteúdo (rede de hotel/visitante com página de login não conta como internet) e passa pelo proxy da empresa com a conta do Windows.
- Reparo online do Office, winget e "procurar drivers no Windows Update" (a partir de Dispositivos com erro e Drivers desconhecidos) também testam a internet antes, sem perguntas repetidas, e mostram o tempo estimado.

### Corrigido
- Backup/restauração de dados: na lista de usuários, contas do Entra ID podiam aparecer com nome em branco.
- Drivers desconhecidos: teclado/mouse recebiam a dica de "driver do chipset".

## [3.1.2] - 2026-12-17

### Corrigido
- **O painel não abria** (a janela abria e fechava): erro de sintaxe em duas mensagens (`$LASTEXITCODE:` dentro de texto, que o PowerShell lê como nome de variável). Afetava desde a 3.0.0.
- `Abrir Painel TI.bat`: se o painel não abrir, o erro fica na tela em vez de a janela fechar sozinha.

## [3.1.1] - 2026-12-17

### Alterado
- Toda opção do menu mostra o **tempo estimado** e pede confirmação (S/Y = sim) antes de começar; N volta ao menu sem fazer nada.
- Opções que precisam de internet (DISM, atualizar drivers, Windows Update, Intune, Assistência Rápida e as escolhas de reparo online do Office e do winget) avisam, testam a conexão e perguntam antes de começar. Antes, o DISM começava direto.
- As confirmações aceitam S ou Y.

### Corrigido
Revisão completa do painel:
- **Limpar cache do Teams** podia seguir uma junção dentro do cache e apagar arquivos de outra pasta. Agora usa a mesma limpeza segura das outras opções, que também não mexe numa pasta que seja ela própria uma junção.
- **Backup de dados repetido no mesmo dia** falhava nas impressoras (o arquivo anterior não era sobrescrito).
- **Diagnóstico de lentidão:** o uso de processador por programa saía inflado e a leitura de "processador lento sob carga" podia vir desatualizada.
- **Diagnóstico de Wi-Fi:** com o log de rede sem fio desligado, mostrava "nenhuma queda" em verde. Agora avisa que não conseguiu ler.
- **Maiores pastas:** sem usuário identificado, mostrava um bloco "Perfil de" vazio.
- Teste de internet usa a porta 80 (a 443 podia dar falso "sem internet").

## [3.1.0] - 2026-12-17

### Adicionado
- **Login do Office/Teams travado:** limpa credenciais salvas, cache de contas e licença do usuário logado.
- **Reparar Office e Outlook:** reparo rápido e online, recriar o cache do Outlook (OST) e Outlook em modo de segurança.
- **Câmera, microfone e som:** aparelhos, bloqueios de privacidade (PC, usuário e Teams) e reinício do áudio.
- **O que mais ocupa espaço no disco:** maiores pastas do `C:` e do perfil, arquivos acima de 500 MB e dicas.
- **Diagnóstico de Wi-Fi:** sinal, faixa, velocidade, quedas em 7 dias e relatório do Windows.
- **Saúde da bateria:** capacidade atual x de fábrica, ciclos e relatório do Windows.
- **Programas instalados e atualizações:** lista em `.txt` e atualização pelo `winget`.
- **Abrir a Assistência Rápida.**
- Check-up completo inclui bateria, câmera/microfone/som e Wi-Fi.
- Versionamento semântico e este CHANGELOG.

### Corrigido
Revisão completa do painel após a implementação:
- **Corrigir registro** podia marcar como quebrada (e remover) entrada de inicialização do usuário com `%APPDATA%`, porque a variável era expandida com o perfil do admin. O mesmo erro afetava a lista de programas de inicialização.
- **Diagnóstico de lentidão** sempre contava 1 programa de inicialização (o aviso de "muitos programas" nunca aparecia). O espaço livre do disco deixava de ser checado se a leitura da partição falhasse. A primeira leitura de processador e disco vinha desatualizada.
- **Usuário logado (contas do Entra ID):** quando o nome não batia, o painel podia escolher o perfil de outra pessoa. Agora só usa um perfil que corresponda à conta. Perfis gravados como `%SystemDrive%\Users\...` não eram achados.
- **Drivers desconhecidos:** o tipo do aparelho não era identificado quando vinha só no ID compatível (`PCI\CC_xxxx`).
- **Eventos críticos:** a mensagem de cada evento era montada duas vezes, deixando a busca lenta.
- **Restaurar dados do usuário:** o Edge/Chrome ficam rodando em segundo plano depois de fechados e podiam regravar os favoritos antigos. Agora o painel fecha o que sobrou do usuário antes de copiar.
- Tarefas agendadas do painel (religar Defender/Firewall) não rodavam com o notebook na bateria.

## [3.0.0] - 2026-12-17

### Adicionado
- Backup e restauração dos dados do usuário (pastas, favoritos, assinaturas, Wi-Fi, impressoras, lista de programas).
- Situação do BitLocker (chave de recuperação, cópia no Entra ID, suspender/retomar).
- Check-up completo (relatório `.txt` para o chamado).
- Diagnóstico de lentidão e drivers desconhecidos.
- Backup e restauração de drivers em pendrive/HD externo, com busca dos backups em qualquer pasta.
- Versão no menu e barra de progresso com tempo restante.
- Menu numerado em sequência por grupo.

### Corrigido
- Revisão completa do projeto: correção do registro mais segura, limpeza sem seguir junções, contas do Entra ID, `.bat` com apóstrofo no caminho e política que bloqueia `.ps1`, Defender/Firewall religando sozinho, rede/impressão/Teams/Windows Update com tratamento de falhas.
