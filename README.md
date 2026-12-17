# Painel de Suporte TI

Menu em PowerShell com as rotinas de suporte mais comuns em PCs Windows. Registra tudo o que foi feito em log.

## Como usar

Copie a pasta inteira para o PC (pasta local ou pendrive) e dê dois cliques em **`Abrir Painel TI.bat`** (pede permissão de administrador). Precisa de Windows 10/11.

O `.bat` lê o script como texto e o abre na janela de administrador: funciona mesmo quando a política da empresa bloqueia arquivos `.ps1` e com apóstrofo, espaço ou acento no caminho. Evite abrir direto de uma pasta de rede ou unidade mapeada: a janela de administrador pode não enxergá-la.

As tarefas com várias etapas mostram uma barra de progresso com o **tempo restante aproximado** (ex.: `[██████░░░░] 3/6 ~1 min  Testando Teams...`), calculado pela média das etapas já feitas. SFC, DISM e chkdsk mostram o próprio progresso do Windows.

Se a proteção do Defender ou do Firewall estiver desligada, o menu mostra um alerta em vermelho.

As limpezas e o cache do Teams agem no perfil de **quem está logado no PC**, mesmo que a TI tenha aberto o painel com a própria conta de admin.

Antes de distribuir, troque o endereço do SharePoint no início do `PainelTI.ps1` (usado no teste de conexão):

```powershell
$SharePointEmpresa = 'suaempresa.sharepoint.com'
```

Versão atual: **3.0**. Ela aparece no topo do menu e no log. Ao mudar o script, suba `$VersaoPainel` no início do `PainelTI.ps1` (3.1, 3.2... para ajustes; 4.0 para mudanças grandes): assim dá para saber se o PC está com a cópia mais recente.

Os números das opções são gerados em sequência e mudam quando entram opções novas; por isso este README cita as opções pelo nome.

## Opções

- **Manutenção:** limpar temporários, Limpeza de Disco, SFC, DISM, chkdsk, saúde do disco, corrigir registro (com backup), criar ponto de restauração, reiniciar serviços travados (impressão, Windows Update com reset do cache, pesquisa), programas que abrem com o Windows (desativar/reativar) e sincronizar data e hora.
- **Rede:** reset de rede, informações de rede, teste de conectividade (roteador, internet, Microsoft 365, Teams), limpar DNS.
- **Impressão:** destravar a fila e listar impressoras.
- **Diagnóstico:** informações do sistema, ficha completa do hardware (salva em `.txt`), processos que mais usam memória, eventos críticos dos últimos 7 dias (tela azul, desligamentos, erros de disco/hardware, programas travando; salvos em `.txt`) diagnóstico de lentidão e check-up completo (veja abaixo).
- **Drivers e atualizações:** dispositivos com erro, drivers desconhecidos, atualizar drivers, backup e restauração de drivers (veja abaixo) e Windows Update.
- **Dados do usuário:** backup e restauração de pastas, favoritos, assinaturas, Wi-Fi e impressoras (veja abaixo).
- **Microsoft 365:** vínculo com Entra ID, sincronizar Intune e limpar cache do Teams.
- **Segurança:** ligar/desligar Defender e Firewall e situação do BitLocker (veja abaixo).

Log, fichas, listas e backups ficam em `C:\ProgramData\PainelTI\`.

## Diagnóstico de lentidão

A opção **Diagnóstico de lentidão** mede o PC por cerca de 15 segundos e marca com **[!]** o que está fora do normal:

- **Processador:** uso médio e os programas que mais consomem, com o que cada um costuma ser (antivírus verificando, Windows Update instalando, indexação, OneDrive, navegador...). Também avisa quando o processador está lento sob carga, sinal de aquecimento.
- **Memória:** uso atual, maiores consumidores e se há menos de 8 GB instalados.
- **Disco:** quanto tempo fica ocupado, se o Windows está em HD mecânico, saúde do disco e espaço livre no `C:`.
- **Outros:** dias sem reiniciar, reinício pendente de atualização, quantidade de programas que abrem com o Windows, plano "Economia de energia", notebook na bateria e tamanho dos arquivos temporários.

No fim lista as **possíveis causas** com o que fazer e pode salvar o resultado em `.txt`. Rode no momento em que o PC estiver lento: se a lentidão vai e volta, uma medição com o PC normal não mostra nada.

## Check-up completo

Roda em sequência, sem perguntas e sem alterar nada: ficha do computador, diagnóstico de lentidão, saúde do disco, eventos críticos, dispositivos com erro, drivers desconhecidos, BitLocker, vínculo com a Microsoft e testes de conexão. Leva 1 a 2 minutos e grava tudo em `C:\ProgramData\PainelTI\Checkup_<PC>_<data>.txt`, pronto para anexar ao chamado.

## Drivers desconhecidos

A opção **Drivers desconhecidos** lista os aparelhos sem driver (os "Dispositivo desconhecido" do Gerenciador de Dispositivos) e, para cada um, mostra o **tipo provável** (Wi-Fi, vídeo, som, chipset, leitor biométrico...), o **fabricante provável**, o **ID de hardware** e o que fazer. A identificação funciona sem internet, útil logo após formatar, quando a rede pode estar sem driver.

Depois da lista: o **número** do aparelho abre uma pesquisa do ID no navegador (só o ID vai na busca), **S** salva a lista em `.txt` e copia para a área de transferência, **W** procura drivers no Windows Update.

Fabricante "código XXXX" é um fabricante que o painel não conhece: pesquise o ID para descobrir.

## Drivers: backup e restauração após formatar

1. **Antes de formatar** (**Backup dos drivers**): escolha o pendrive/HD externo da lista ou **P** para escolher qualquer pasta na janela do Windows. O backup vai para uma pasta `Drivers_<PC>_<data>`.
2. **Depois de formatar** (**Restaurar drivers de um backup**): copie o painel, conecte o pendrive/HD e escolha o backup na lista. Para pegar outra pasta, use **P** (janela do Windows) ou digite o caminho.
3. **Conferir** (**Drivers desconhecidos**): veja se sobrou algum aparelho sem driver.

A lista mostra os backups em `C:\ProgramData\PainelTI`, em `X:\PainelTI` e na raiz de cada disco, além dos salvos em outras pastas: estes ficam anotados em `X:\PainelTI\backups.txt` no próprio disco, sem a letra da unidade, e continuam aparecendo mesmo que o pendrive mude de letra. Pela opção **P** dá para escolher a pasta acima do backup (ex.: `E:\Backups`): o painel procura os `Drivers_*` até 3 níveis abaixo.

Backups em pasta de rede ou feitos antes dessa versão não aparecem sozinhos: use **P**. Restaurar backup de outro PC só se for o mesmo modelo.

## Dados do usuário: backup e restauração

**Backup dos dados do usuário:** escolha o usuário (Enter = o logado) e o destino, como no backup de drivers. Vai para `Dados_<usuário>_<PC>_<data>`:

- **Pastas:** Área de Trabalho, Documentos, Downloads, Imagens, Vídeos e Músicas, nos locais reais (inclusive se foram movidas). Pastas que estão no **OneDrive** já ficam na nuvem: o painel pergunta se copia mesmo assim.
- **Favoritos** do Edge e do Chrome (todos os perfis). Senhas e cookies **não** são copiados.
- **Assinaturas** do Outlook clássico.
- **Lista de programas instalados** (`Programas instalados.txt`), para saber o que reinstalar.
- Opcional: **redes Wi-Fi** (as senhas ficam em texto no backup) e **impressoras** com drivers (PrintBrm).

O painel mede o tamanho antes e confere o espaço livre no destino. O `backup.json` resume o que foi salvo e o `copia.log` registra a cópia.

**Restaurar dados do usuário:** escolha o backup (lista, **P** ou caminho, como nos drivers) e o usuário de destino. Ele precisa ter entrado no PC pelo menos uma vez; de preferência, esteja logado, para as pastas irem aos locais certos (OneDrive incluído). Nada é apagado e arquivos mais novos no PC são mantidos. Os favoritos atuais ficam guardados como `Bookmarks.antes_restauracao` (feche o navegador antes). Wi-Fi e impressoras pedem confirmação, e no fim dá para abrir a lista de programas para reinstalar.

## BitLocker

A opção **Situação do BitLocker** mostra, por unidade, se o disco está criptografado, se a proteção está ligada ou **suspensa**, o ID da chave de recuperação e se há cópia da chave no **Entra ID** (registro do próprio PC). Ações:

- **C** mostra a chave de recuperação (não envie por e-mail/chat);
- **E** envia a chave ao Entra ID;
- **R** retoma a proteção suspensa;
- **S** suspende até o próximo reinício (para atualizar a BIOS sem o PC pedir a chave).

Antes de formatar ou trocar placa-mãe/disco, garanta que a chave está guardada. Na edição Home o BitLocker não está disponível.

## Cuidados

- Desligar Defender/Firewall deixa o PC exposto: a proteção **volta sozinha em 60 minutos** (tarefa agendada), mas religue antes pelo painel assim que terminar o teste.
- O reset de rede só vale depois de reiniciar o PC; o acesso remoto (AnyDesk, Assistência Rápida, RDP) cai no reinício.
- A correção do registro só remove entradas que apontam, com certeza, para arquivo inexistente num disco local; caminhos de rede, pendrive, unidade mapeada ou com variáveis do perfil são ignorados. Antes de remover, faz ponto de restauração e backup `.reg`.
- Limpar o cache do Teams fecha só o Teams do usuário logado.
- Backups (drivers e dados) salvos no `C:` somem na formatação: salve em pendrive/HD externo.
- Backup com redes Wi-Fi guarda as senhas em texto: proteja o pendrive.
- SFC, DISM e drivers podem levar vários minutos: não feche a janela.
- Contas do Entra ID (`AzureAD\...`): o painel tenta achar o perfil do usuário logado pelo perfil carregado; se não conseguir, avisa e trabalha só com o que é do computador.
