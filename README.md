# Painel de Suporte TI — v3.0

Menu em PowerShell com as rotinas de suporte mais comuns em PCs Windows 10/11. Tudo o que é feito fica registrado em log.

## Como usar

1. Copie a pasta para o PC ou para um pendrive (não abra direto da rede).
2. Dê dois cliques em **`Abrir Painel TI.bat`** e aceite a permissão de administrador.
3. Escolha a opção pelo número.

As ações agem no **usuário logado no PC**, mesmo que a TI abra o painel com a própria conta de admin. Log, relatórios e backups ficam em `C:\ProgramData\PainelTI\`.

Antes de distribuir, troque o SharePoint no início do `PainelTI.ps1` (usado no teste de conexão):

```powershell
$SharePointEmpresa = 'suaempresa.sharepoint.com'
```

## Opções

| Grupo | O que faz |
|---|---|
| Manutenção | Limpezas, SFC, DISM, chkdsk, saúde do disco, corrigir registro, ponto de restauração, serviços travados, programas de inicialização, data e hora |
| Rede | Reset de rede, informações, teste de conexão (roteador, internet, Microsoft 365, Teams), limpar DNS |
| Impressão | Destravar a fila e listar impressoras |
| Diagnóstico | Informações e ficha do PC, processos, eventos críticos, **lentidão** e **check-up completo** |
| Drivers | Dispositivos com erro, **drivers desconhecidos**, atualizar, backup e restauração |
| Dados do usuário | Backup e restauração de pastas, favoritos, assinaturas, Wi-Fi e impressoras |
| Microsoft 365 | Vínculo com Entra ID, sincronizar Intune, limpar cache do Teams |
| Segurança | Defender e Firewall, **BitLocker** |

Tarefas longas mostram uma barra com o tempo restante aproximado: `[██████░░░░] 3/6 ~1 min  Testando Teams...`

## Destaques

- **Lentidão:** mede processador, memória e disco por 15 s e lista as causas prováveis (antivírus, Windows Update, HD mecânico, pouca RAM, muitos programas na inicialização...). Rode **quando o PC estiver lento**.
- **Check-up completo:** roda todos os diagnósticos sem alterar nada e gera um `.txt` para anexar ao chamado (1 a 2 min).
- **Drivers desconhecidos:** identifica, sem internet, o tipo e o fabricante prováveis de cada aparelho sem driver e pesquisa o ID no navegador.
- **BitLocker:** mostra se o disco está criptografado e se a chave de recuperação está no Entra ID. Permite ver a chave, enviá-la ao Entra ID e suspender a proteção para atualizar a BIOS.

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

## Cuidados

- **Defender/Firewall desligados** deixam o PC exposto. A proteção volta sozinha em 60 min e o menu mostra um alerta enquanto estiver desligada.
- **Backup com Wi-Fi** guarda as senhas em texto: proteja o pendrive.
- **Chave do BitLocker:** não envie por e-mail ou chat.
- **Reset de rede** só vale depois de reiniciar, e o acesso remoto cai no reinício.
- **Corrigir registro** só remove o que aponta, com certeza, para arquivo inexistente. Antes, faz ponto de restauração e backup `.reg`.
- **SFC, DISM e atualização de drivers** podem levar vários minutos: não feche a janela.

## Para quem mantém

- A versão fica em `$VersaoPainel`, no início do `PainelTI.ps1`, e aparece no menu e no log. Suba para 3.1, 3.2... nos ajustes e para 4.0 em mudanças grandes.
- Os números do menu são gerados em sequência. Para incluir uma opção, adicione-a no grupo certo em `$grupos`: a numeração se ajusta sozinha.
- O `.bat` lê o script como texto. Assim, funciona com política que bloqueia `.ps1` e com qualquer nome de pasta.
