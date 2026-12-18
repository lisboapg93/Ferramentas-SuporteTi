# Guia completo

Detalhes de cada opção do [Painel de Suporte TI](../README.md).

- [Problema → o que usar](#problema--o-que-usar)
- [Configurar para a sua empresa](#configurar-para-a-sua-empresa)
- [Opções](#opções)
- [Destaques](#destaques)
- [Formatar ou trocar de PC](#formatar-ou-trocar-de-pc)
- [Windows não inicia](#windows-não-inicia-ferramenta-de-emergência)
- [Cuidados](#cuidados)
- [Glossário](#glossário)
- [Para quem mantém](#para-quem-mantém)

As ações agem no **usuário logado no PC**, mesmo que a TI abra o painel com a própria conta de admin. Antes de cada opção, **S** ou **Y** começa e **N** volta ao menu. Nas que precisam de internet, o painel testa a conexão antes; sem internet, a opção não começa.

## Problema → o que usar

| Problema | Use, nesta ordem |
|---|---|
| PC lento | Diagnóstico de lentidão → Programas que abrem com o Windows → Limpeza de temporários |
| Disco cheio | O que mais ocupa espaço no disco → Limpeza de temporários → Limpeza de disco avançada |
| Sem internet | Testes de conectividade → Limpar cache de DNS → Reset de rede |
| Wi-Fi fraco ou caindo | Diagnóstico de Wi-Fi → Atualizar drivers |
| Impressora não imprime | Limpar fila de impressão → Listar impressoras |
| Windows com erros ou travando | Eventos críticos → DISM → SFC |
| Tela azul | Análise de tela azul (aponta o driver culpado) → Saúde do disco → Dispositivos com erro |
| Desliga ou reinicia sozinho, sem tela azul | Eventos críticos → Saúde da bateria |
| "Você entrou com um perfil temporário" | Perfis de usuário → Corrigir perfil temporário |
| Menu Iniciar, pesquisa ou barra de tarefas não funciona | Reparar o menu Iniciar e a barra de tarefas (opções 1 e 2) → DISM → SFC |
| Calculadora, Fotos ou outro app do Windows sumiu ou não abre | Reparar ou reinstalar os apps da Loja |
| Microsoft Store não abre ou não baixa | Reparar ou reinstalar os apps da Loja (limpar o cache) |
| Inventário, antivírus ou Intune com erro de WMI | Reparar o WMI |
| Menu Iniciar, pesquisa ou área de trabalho quebrados só para uma pessoa | Perfis de usuário → Recriar perfil → Copiar dados do perfil antigo |
| Esqueceu a senha da conta local, conta bloqueada, precisa ser admin | Contas locais e administradores |
| Saber a situação de todos os PCs da empresa | Inventário de vários PCs da rede |
| Aparelho sem funcionar após formatar | Drivers desconhecidos → Atualizar drivers |
| Office/Teams pede senha ou entra com conta errada | Login do Office/Teams travado → Vínculo com a Microsoft |
| Outlook com pastas vazias, lento ou travando | Reparar Office e Outlook (modo de segurança → recriar cache → reparo rápido) |
| Teams estranho ou lento | Limpar cache do Teams |
| Câmera ou microfone não funciona na reunião | Câmera, microfone e som |
| Notebook com bateria durando pouco | Saúde da bateria |
| Programas desatualizados | Programas instalados e atualizações |
| Atender a pessoa remotamente | Abrir a Assistência Rápida |
| Abrir chamado ou não sabe a causa | Check-up completo (anexe o `.txt` ao chamado) |
| Vai formatar ou trocar de PC | Veja [Formatar ou trocar de PC](#formatar-ou-trocar-de-pc) |

## Configurar para a sua empresa

Antes de distribuir, troque o SharePoint no início do `Arquivos/PainelTI.ps1` (usado no teste de conexão):

```powershell
$SharePointEmpresa = 'suaempresa.sharepoint.com'
```

## Opções

| Grupo | O que faz |
|---|---|
| Diagnóstico | **Check-up completo**, **lentidão**, eventos críticos, **tela azul**, processos, informações e ficha do PC, câmera/microfone/som e bateria |
| Limpeza e disco | Limpezas, maiores pastas do disco, saúde do disco, chkdsk |
| Reparo do Windows | Ponto de restauração, DISM, SFC, **menu Iniciar**, **apps da Loja**, serviços travados, programas de inicialização, data e hora, corrigir registro, **WMI** |
| Rede | Reset de rede, informações, teste de conexão (roteador, internet, Microsoft 365, Teams), **Wi-Fi**, limpar DNS |
| Impressão | Destravar a fila e listar impressoras |
| Drivers e atualizações | Dispositivos com erro, **drivers desconhecidos**, atualizar, backup e restauração, Windows Update, programas (winget) |
| Dados do usuário | Backup e restauração de pastas, favoritos, assinaturas, Wi-Fi e impressoras |
| Microsoft 365 | Vínculo com Entra ID, sincronizar Intune, cache do Teams, **login travado**, **reparar Office/Outlook** |
| Segurança | Defender e Firewall, **BitLocker** |
| Usuários e perfis | **Perfis** (temporário, corrompido, apagar antigos) e **contas locais** (senha, desbloquear, administradores) |
| TI | Ferramenta de emergência, Assistência Rápida, **inventário de vários PCs**, registro de ações |

Tarefas longas mostram uma barra com o tempo restante aproximado: `[██████░░░░] 3/6 ~1 min  Testando Teams...`

## Destaques

- **Lentidão:** mede processador, memória e disco por 15 s e lista as causas prováveis (antivírus, Windows Update, HD mecânico, pouca RAM, muitos programas na inicialização...). Rode **quando o PC estiver lento**.
- **Login do Office/Teams travado:** fecha Office e Teams do usuário e apaga as contas salvas (credenciais, cache e licença). Ele entra de novo com a conta da empresa; arquivos e e-mails não são tocados.
- **Reparar Office e Outlook:** reparo rápido ou online do Office, recriar o cache do Outlook (o arquivo antigo é renomeado, não apagado) e abrir o Outlook em modo de segurança.
- **Câmera, microfone e som:** mostra os aparelhos e se a privacidade do Windows está bloqueando câmera/microfone (no PC, para o usuário ou para o Teams). Libera e reinicia o áudio.
- **Maiores pastas do disco:** mede o `C:` e o perfil do usuário, lista o que mais ocupa e os arquivos acima de 500 MB, com dica do que pode ser limpo.
- **Wi-Fi:** sinal, faixa (2,4 ou 5 GHz), velocidade e quedas dos últimos 7 dias; gera o relatório de Wi-Fi do Windows.
- **Bateria:** capacidade atual comparada à de fábrica, ciclos de carga e relatório da bateria do Windows.
- **Check-up completo:** roda todos os diagnósticos sem alterar nada e gera um `.txt` para anexar ao chamado (1 a 2 min).
- **Drivers desconhecidos:** identifica, sem internet, o tipo e o fabricante prováveis de cada aparelho sem driver e pesquisa o ID no navegador.
- **Menu Iniciar:** três níveis, do mais leve ao mais forte: reiniciar, registrar de novo e voltar os itens fixados ao padrão. A barra de tarefas some por alguns segundos.
- **Apps da Loja:** repara os apps instalados mantendo dados e logins, e reinstala os que vêm com o Windows e foram removidos. Primeiro procura no próprio PC; só baixa se precisar.
- **WMI:** testa antes e avisa se está saudável. O reparo também vai do mais leve ao mais forte.
- **Tela azul:** lista as telas azuis dos últimos 90 dias com a causa provável de cada código. Com o depurador da Microsoft (o painel instala se precisar), aponta o **driver culpado**, o fabricante e a versão. Copia os relatórios `.dmp` num `.zip` para o chamado.
- **Perfis de usuário:** mostra perfis temporários e corrompidos; corrige o "perfil temporário" pelo registro (com backup), recria um perfil corrompido **sem perder arquivos** (a pasta antiga é renomeada) e depois copia Área de Trabalho, Documentos, favoritos e assinaturas para o perfil novo. Apaga perfis sem uso há mais de 90 dias (pede para digitar APAGAR).
- **Contas locais:** ativa/desativa, redefine senha, desbloqueia e põe ou tira do grupo Administradores (aceita contas do domínio e do Entra ID). Nunca tira o próprio admin nem o último administrador.
- **Inventário de vários PCs:** a partir de uma lista digitada, de um `computadores.txt` (ao lado do `Abrir Painel TI.bat`) ou do domínio, coleta pela rede (sem alterar nada) usuário, Windows, disco livre, memória, modelo e série, última atualização, BitLocker, Defender e reinício pendente. Gera um relatório `.html` (PCs com problema em amarelo) e um `.csv` para o Excel em `C:\ProgramData\PainelTI\Gestao`. Precisa de conta admin nos PCs e acesso remoto (WinRM ou WMI) liberado.
- **BitLocker:** mostra se o disco está criptografado e se a chave de recuperação está no Entra ID. Permite ver a chave, enviá-la ao Entra ID e suspender a proteção para atualizar a BIOS.

Exemplo do diagnóstico de lentidão:

```
  [!]  Processador em uso: 92% (média de 5 s, 4 núcleos)
          61%  MsMpEng  (antivírus (Defender) verificando o PC)
  [!]  Disco do Windows: HD mecânico
  [OK] Memória em uso: 64% de 7,9 GB

POSSÍVEIS CAUSAS DA LENTIDÃO
 1. MsMpEng usando 61% do processador - antivírus (Defender) verificando o PC.
 2. Windows num HD mecânico: trocar por SSD é o que mais acelera o PC.
```

`[!]` = fora do normal; `[OK]` = tudo certo.

## Formatar ou trocar de PC

**Antes:**
1. **Situação do BitLocker:** confira se a chave de recuperação está guardada.
2. **Backup dos drivers** e **Backup dos dados do usuário:** salve num pendrive ou HD externo (o `C:` é apagado na formatação).

**Depois:**
1. **Restaurar drivers de um backup.**
2. **Restaurar dados do usuário**, com o usuário já logado.
3. **Drivers desconhecidos:** confira se sobrou algum aparelho sem driver.

O backup de dados leva Área de Trabalho, Documentos, Downloads, Imagens, Vídeos, Músicas, favoritos do Edge e do Chrome, assinaturas do Outlook e a lista de programas instalados. Redes Wi-Fi e impressoras são opcionais. Senhas de navegador não são copiadas.

Na restauração, os backups do pendrive aparecem numa lista, mesmo que o pendrive mude de letra. Para outra pasta, use **P** (janela do Windows) ou digite o caminho. Nada é apagado: arquivos mais novos no PC são mantidos.

## Windows não inicia (ferramenta de emergência)

Ao abrir, o painel instala a ferramenta de emergência em `C:\PainelTI\RECUPERAR.cmd`. Ela funciona na tela de recuperação do Windows, sem PowerShell:

1. Na tela azul **Escolha uma opção**: Solucionar problemas > Opções avançadas > **Prompt de Comando**. Se a tela não aparecer, ligue e desligue o PC 3 vezes durante o logo do Windows.
2. Se pedir, digite a chave de recuperação do BitLocker.
3. Digite `C:\PainelTI\RECUPERAR`. Se não achar, tente `D:\PainelTI\RECUPERAR` (nessa tela a letra do disco muda).
4. Comece salvando os arquivos do usuário (opção 1).

| Problema | Opção |
|---|---|
| Erro de boot, "nenhum sistema operacional" | Reparar a inicialização |
| Reinicia sem parar, trava em "Trabalhando nas atualizações" | Desfazer atualização pela metade |
| Parou de iniciar depois de uma atualização | Remover atualização recente |
| Tela azul depois de instalar um driver | Remover driver instalado recentemente |
| Não sabe a causa | Voltar para um ponto de restauração, ou modo de segurança |
| Arquivos corrompidos | chkdsk → SFC. Se não resolver e você tiver o pendrive de instalação do Windows: DISM → SFC de novo |

Guarde também a pasta do painel no pendrive da TI e rode `Arquivos\Recuperar Windows.cmd` de lá se o disco estiver danificado ou com BitLocker sem a chave. O que for feito fica no `recuperacao.log`, na mesma pasta da ferramenta (`C:\PainelTI` ou a pasta `Arquivos` do pendrive).

## Cuidados

- **Defender/Firewall desligados** deixam o PC exposto. A proteção volta sozinha em 60 min e o menu mostra um alerta enquanto estiver desligada. Com outro antivírus ativo (Kaspersky, ESET...), o Defender fica desligado de propósito: o painel mostra o nome do antivírus, sem alerta.
- **Backup com Wi-Fi** guarda as senhas em texto: proteja o pendrive.
- **Chave do BitLocker:** não envie por e-mail ou chat.
- **Reset de rede** só vale depois de reiniciar, e o acesso remoto cai no reinício.
- **Login travado** desconecta o Office e o Teams: a pessoa precisa saber a senha da conta da empresa.
- **Recriar o cache do Outlook** baixa a caixa de novo do servidor: em caixas grandes pode levar horas.
- **Atualizar todos os programas** pode fechar programas abertos.
- **Corrigir registro** só remove o que aponta, com certeza, para arquivo inexistente. Antes, faz ponto de restauração e backup `.reg`.
- **Zerar o WMI** é o último recurso: antivírus e programas de gerenciamento da empresa podem precisar ser reparados depois.
- **DISM, SFC e atualização de drivers** podem levar vários minutos: não feche a janela.

## Glossário

| Termo | O que é |
|---|---|
| SFC | Verifica e repara arquivos do Windows corrompidos. Rode depois do DISM; sem internet, pode rodar sozinho. |
| DISM | Repara a "imagem" do Windows, de onde o SFC tira as cópias boas. Rode antes do SFC; precisa de internet. |
| chkdsk | Verifica erros no sistema de arquivos do disco. |
| Winsock / TCP/IP | Configurações de rede do Windows que o reset de rede volta ao padrão. |
| Spooler | Serviço que gerencia a fila de impressão. |
| Driver | Programa que faz o Windows conversar com um aparelho (vídeo, Wi-Fi, som...). |
| Entra ID | Antigo Azure AD: as contas e os PCs da empresa no Microsoft 365. |
| Intune | Gerenciamento dos PCs da empresa pela Microsoft (políticas e programas). |
| BitLocker | Criptografia do disco. Sem a chave de recuperação, os dados ficam inacessíveis. |
| OneDrive | Armazenamento em nuvem da Microsoft; pastas nele já têm cópia online. |
| OST | Cópia local da caixa do Outlook. Pode ser recriada: tudo volta do servidor. |
| WMI | Base de informações do Windows, usada por antivírus, inventário, Intune e pelo próprio painel. |
| winget | Gerenciador de programas do Windows, usado para atualizar programas de uma vez. |
| Assistência Rápida | Acesso remoto da Microsoft que já vem no Windows (Quick Assist). |

## Para quem mantém

- **Versionamento semântico** (`MAIOR.MENOR.CORREÇÃO`), em `$VersaoPainel` no início do `Arquivos/PainelTI.ps1` (aparece no menu, no log e no check-up):
  - **CORREÇÃO** (3.1.**1**): só conserto de bug.
  - **MENOR** (3.**2**.0): opção nova ou melhoria que não muda o uso.
  - **MAIOR** (**4**.0.0): mudança que quebra o uso anterior (ex.: backups antigos deixam de ser lidos).
- Cada versão é registrada no [CHANGELOG.md](../CHANGELOG.md) e marcada no git com a tag `vX.Y.Z`. Ao enviar a tag, o GitHub publica sozinho o release com o `SuporteTi.zip` (`.github/workflows/release.yml`); ele recusa se a versão dos arquivos não bater com a da tag.
- Os números do menu são gerados em sequência. Para incluir uma opção, adicione-a no grupo certo em `$grupos`: a numeração se ajusta sozinha.
- Mantenha a `VERSAO` do `Recuperar Windows.cmd` igual à `$VersaoPainel`. O `.cmd` não tem acentos de propósito: a tela de recuperação não mostra acentos direito.
- O ZIP leva só o `Abrir Painel TI.bat` e a pasta `Arquivos`. Documentação e licença ficam no GitHub (o texto da licença também está no início do `PainelTI.ps1`).
- O `.bat` lê o script como texto. Assim, funciona com política que bloqueia `.ps1` e com qualquer nome de pasta.
