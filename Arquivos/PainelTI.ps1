<#
  Painel de Suporte da TI
  ----------------------------------------
  Uso exclusivo da TI. Rodar como administrador (o "Abrir Painel TI.bat" já pede).
  Quando a TI entra com a própria conta de admin no PC de outra pessoa, o Windows
  roda o script com o perfil da TI. Por isso as limpezas e o cache do Teams agem
  no perfil de QUEM ESTÁ LOGADO na máquina (detectado abaixo), não no do admin.

  Registro de tudo o que foi feito: C:\ProgramData\PainelTI\painel.log

  Projeto e guia completo: https://github.com/lisboapg93/Ferramentas-SuporteTi
  ----------------------------------------
  MIT License

  Copyright (c) 2026 Pedro Lisboa

  Permission is hereby granted, free of charge, to any person obtaining a copy
  of this software and associated documentation files (the "Software"), to deal
  in the Software without restriction, including without limitation the rights
  to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
  copies of the Software, and to permit persons to whom the Software is
  furnished to do so, subject to the following conditions:

  The above copyright notice and this permission notice shall be included in all
  copies or substantial portions of the Software.

  THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
  IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
  FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
  AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
  LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
  OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
  SOFTWARE.
#>

#Requires -Version 5.1
$ErrorActionPreference = 'Continue'
# Esconde a barra azul padrão do PowerShell: o painel usa a própria barra (Barra-Progresso).
$ProgressPreference = 'SilentlyContinue'
$Host.UI.RawUI.WindowTitle = 'Painel de Suporte TI'
try { [Console]::OutputEncoding = [System.Text.Encoding]::UTF8 } catch {}

# ---------- Base ----------

# Versão do painel (versionamento semântico, MAIOR.MENOR.CORREÇÃO): aparece no menu, no log e no check-up.
#   CORREÇÃO (3.1.1): só correção de bug.  MENOR (3.2.0): opção nova ou melhoria.  MAIOR (4.0.0): mudança que quebra
#   o uso anterior (ex.: formato de backup incompatível). Registre cada versão no CHANGELOG.md.
#   Mantenha a VERSAO do "Recuperar Windows.cmd" igual a esta.
$VersaoPainel = '3.5.1'

# Ajuste aqui o endereço do SharePoint da sua empresa (usado no teste de conexão).
$SharePointEmpresa = 'suaempresa.sharepoint.com'

$PastaTI = Join-Path $env:ProgramData 'PainelTI'
$Log = Join-Path $PastaTI 'painel.log'
New-Item -ItemType Directory -Path $PastaTI -Force | Out-Null

function Escrever-Log([string]$texto) {
    $linha = '{0:yyyy-MM-dd HH:mm:ss} | {1} | {2} | {3}' -f (Get-Date), $env:COMPUTERNAME, $env:USERNAME, $texto
    Add-Content -Path $Log -Value $linha -Encoding UTF8
}

function Eh-Admin {
    $id = [Security.Principal.WindowsIdentity]::GetCurrent()
    (New-Object Security.Principal.WindowsPrincipal $id).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

# ---------- Barra de progresso ----------
# Uma linha só, reescrita a cada passo:  [██████░░░░░░░░░░░░░░] 3/6 ~1 min  Testando Teams...
# Ela some sozinha antes de qualquer mensagem (Ok, Aviso, Erro, Titulo, perguntas).
# Tempo restante = média das etapas já feitas x etapas que faltam (aproximado: etapas têm durações diferentes).

$script:BarraAtiva = $false
# Modo automático (check-up completo): sem barra de progresso e sem perguntas (todas respondidas "não").
$script:Automatico = $false
$script:EtapaN = 0
$script:EtapaTotal = 1
$script:InicioBarra = Get-Date

function Barra-Progresso([int]$atual, [int]$total, [string]$texto) {
    if ($script:Automatico) { return }
    $largura = 20
    $total = [math]::Max(1, $total)
    $atual = [math]::Min([math]::Max(0, $atual), $total)
    $cheio = [math]::Round($largura * $atual / $total)
    $barra = ([string][char]0x2588 * $cheio) + ([string][char]0x2591 * ($largura - $cheio))
    if ($atual -le 1) { $script:InicioBarra = Get-Date }
    $passados = ((Get-Date) - $script:InicioBarra).TotalSeconds
    $estimativa = ''
    if ($atual -gt 1 -and $passados -ge 2) {
        $resta = $passados / ($atual - 1) * ($total - $atual + 1)
        $estimativa = if ($resta -lt 60) { ' ~{0:N0} s' -f [math]::Max(1, $resta) } else { ' ~{0:N0} min' -f [math]::Ceiling($resta / 60) }
    }
    $linha = ('  [{0}] {1}/{2}{3}  {4}' -f $barra, $atual, $total, $estimativa, $texto)
    Write-Host ("`r" + $linha.PadRight(78).Substring(0, 78)) -NoNewline -ForegroundColor DarkCyan
    $script:BarraAtiva = $true
}

function Limpar-Linha {
    if ($script:BarraAtiva) { Write-Host ("`r" + (' ' * 78) + "`r") -NoNewline; $script:BarraAtiva = $false }
}

# Para tarefas com várias etapas: Iniciar-Etapas 3; Etapa 'Parando...'; Etapa 'Limpando...'; ...
function Iniciar-Etapas([int]$total) { $script:EtapaN = 0; $script:EtapaTotal = [math]::Max(1, $total) }
function Etapa([string]$texto) { $script:EtapaN++; Barra-Progresso $script:EtapaN $script:EtapaTotal $texto }

function Titulo([string]$texto) { Limpar-Linha; Write-Host ''; Write-Host "=== $texto ===" -ForegroundColor Cyan }
function Ok([string]$texto) { Limpar-Linha; Write-Host "[OK] $texto" -ForegroundColor Green }
function Aviso([string]$texto) { Limpar-Linha; Write-Host "[!]  $texto" -ForegroundColor Yellow }
function Erro([string]$texto) { Limpar-Linha; Write-Host "[X]  $texto" -ForegroundColor Red }

function Confirmar([string]$pergunta) {
    if ($script:Automatico) { return $false }
    Limpar-Linha
    $r = Read-Host "$pergunta (S/N)"
    return "$r".Trim() -match '^[sSyY]'
}

# Testa a internet e mostra o resultado. Devolve $true se há internet.
# Baixa o arquivo de teste da Microsoft (o mesmo que o Windows usa) e confere o conteúdo: uma rede de
# hotel/visitante que só mostra página de login não conta como internet. Vai pelo proxy do Windows,
# com a conta de quem está logado (proxy de empresa).
function Testar-Internet {
    Limpar-Linha
    Write-Host 'Testando a internet...' -NoNewline
    $online = $false
    $progresso = $ProgressPreference; $ProgressPreference = 'SilentlyContinue'
    try {
        $r = Invoke-WebRequest 'http://www.msftconnecttest.com/connecttest.txt' -UseBasicParsing -UseDefaultCredentials -TimeoutSec 8 -ErrorAction Stop
        $online = "$($r.Content)" -match 'Microsoft Connect Test'
    } catch {}
    $ProgressPreference = $progresso
    Write-Host "`r$(' ' * 30)`r" -NoNewline
    if ($online) { Ok 'Internet detectada.' } else { Erro 'Sem internet: esta opção não funciona sem conexão. Conecte o PC (cabo ou Wi-Fi) e tente de novo.' }
    return $online
}

# Para escolhas dentro de uma opção que precisam de internet: sem internet, cancela; com internet, pergunta se começa.
function Confirmar-Internet([string]$tempo) {
    if ($script:Automatico) { return $false }
    if ($tempo) { Write-Host "Tempo estimado: $tempo" }
    if (-not (Testar-Internet)) { return $false }
    return (Confirmar 'Começar agora')
}

# Antes de qualquer opção do menu: mostra o tempo estimado (e a internet, se precisar) e pede confirmação.
# "Não" volta ao menu sem fazer nada.
function Confirmar-Opcao($opcao) {
    if ($script:Automatico) { return $false }
    Write-Host ''
    Write-Host "=== $($opcao[0]) ===" -ForegroundColor Cyan
    Write-Host "Tempo estimado: $($opcao[2])"
    if ($opcao.Count -gt 3 -and $opcao[3] -and -not (Testar-Internet)) {
        Pausar
        return $false
    }
    return (Confirmar 'Começar agora')
}

function Pausar { Limpar-Linha; Write-Host ''; Read-Host 'Enter para voltar ao menu' | Out-Null }

# Usuário logado na máquina (não o admin que abriu o painel) e a pasta do perfil dele.
function Obter-UsuarioLogado {
    $nome = (Get-CimInstance Win32_ComputerSystem -OperationTimeoutSec 20 -ErrorAction SilentlyContinue).UserName
    if (-not $nome) { return $null }
    $sid = $null
    try { $sid = (New-Object Security.Principal.NTAccount $nome).Translate([Security.Principal.SecurityIdentifier]).Value } catch {}
    if (-not $sid) {
        # Contas do Entra ID (AzureAD\fulano) costumam falhar na tradução: procura entre os perfis carregados
        # (menos o do admin do painel) a pasta com o nome da conta: igual, "nome.DOMINIO"/"nome.000" ou
        # o nome cortado (o Windows encurta nomes longos). Sem um único candidato, não chuta: fica sem perfil.
        $eu = [Security.Principal.WindowsIdentity]::GetCurrent().User.Value
        $folha = ($nome -split '\\')[-1]
        $carregados = @(Get-CimInstance Win32_UserProfile -Filter 'Loaded = TRUE AND Special = FALSE' -OperationTimeoutSec 20 -ErrorAction SilentlyContinue |
            Where-Object { $_.LocalPath -like "$env:SystemDrive\Users\*" -and $_.SID -ne $eu })
        $p = @($carregados | Where-Object {
                $pasta = Split-Path $_.LocalPath -Leaf
                $pasta -eq $folha -or $pasta -like "$folha.*" -or ($pasta.Length -ge 6 -and $folha.StartsWith($pasta, [StringComparison]::OrdinalIgnoreCase))
            })
        if ($p.Count -eq 1) { $sid = $p[0].SID }
    }
    if (-not $sid) { return [pscustomobject]@{ Nome = $nome; Sid = $null; Perfil = $null } }
    $perfil = (Get-ItemProperty "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\ProfileList\$sid" -ErrorAction SilentlyContinue).ProfileImagePath
    if ($perfil) { $perfil = [Environment]::ExpandEnvironmentVariables($perfil) }
    return [pscustomobject]@{ Nome = $nome; Sid = $sid; Perfil = $perfil }
}

# Arquivos (ou, com -Pastas, subpastas) de uma pasta, recursivamente, SEM entrar em junções/links.
# No PS 5.1 o Get-ChildItem -Recurse entra neles: uma junção dentro do Temp apontando para Documentos
# faria a limpeza apagar arquivos de lá, e uma junção em ciclo travaria a contagem.
function Listar-Itens([string]$caminho, [switch]$Pastas) {
    # A própria pasta sendo uma junção: não entra (apagaria/contaria o destino).
    $raiz = Get-Item -LiteralPath $caminho -Force -ErrorAction SilentlyContinue
    if (-not $raiz -or ($raiz.Attributes -band [IO.FileAttributes]::ReparsePoint)) { return }
    $fila = New-Object System.Collections.Generic.Queue[string]
    $fila.Enqueue($caminho)
    while ($fila.Count) {
        foreach ($i in Get-ChildItem -LiteralPath $fila.Dequeue() -Force -ErrorAction SilentlyContinue) {
            if ($i.PSIsContainer) {
                if ($i.Attributes -band [IO.FileAttributes]::ReparsePoint) { continue }
                if ($Pastas) { $i }
                $fila.Enqueue($i.FullName)
            } elseif (-not $Pastas) { $i }
        }
    }
}

function Tamanho-Pasta([string]$caminho) {
    if (-not (Test-Path -LiteralPath $caminho)) { return 0 }
    [double](Listar-Itens $caminho | Measure-Object Length -Sum).Sum
}

# Apaga arquivos com mais de N dias. São 3 etapas na barra: medir, apagar, conferir.
function Limpar-Pasta([string]$caminho, [int]$diasMinimos = 1) {
    if (-not (Test-Path -LiteralPath $caminho)) { Etapa "$caminho (não existe)"; Etapa '...'; Etapa '...'; return 0 }
    Etapa "Medindo $caminho..."
    $antes = Tamanho-Pasta $caminho
    $limite = (Get-Date).AddDays(-$diasMinimos)
    Etapa "Apagando arquivos em $caminho..."
    Listar-Itens $caminho |
        Where-Object { $_.LastWriteTime -lt $limite } |
        ForEach-Object { Remove-Item -LiteralPath $_.FullName -Force -ErrorAction SilentlyContinue }
    Listar-Itens $caminho -Pastas |
        Sort-Object { $_.FullName.Length } -Descending |
        Where-Object { -not (Get-ChildItem -LiteralPath $_.FullName -Force -ErrorAction SilentlyContinue) } |
        ForEach-Object { Remove-Item -LiteralPath $_.FullName -Force -ErrorAction SilentlyContinue }
    Etapa "Conferindo $caminho..."
    return [math]::Max(0, $antes - (Tamanho-Pasta $caminho))
}

function MB([double]$bytes) { '{0:N0} MB' -f ($bytes / 1MB) }

# ---------- Manutenção ----------

function Limpar-Temporarios {
    Titulo 'Limpeza de arquivos temporários'
    $usuario = Obter-UsuarioLogado
    $pastas = @("$env:windir\Temp")
    if ($usuario -and $usuario.Perfil) {
        $pastas += Join-Path $usuario.Perfil 'AppData\Local\Temp'
        Write-Host "Usuário logado: $($usuario.Nome)"
    } else {
        Aviso 'Nenhum usuário logado encontrado; limpando só a pasta Temp do Windows.'
    }
    $total = 0
    $resultados = @()
    Iniciar-Etapas (3 * $pastas.Count)
    foreach ($p in $pastas) {
        $liberado = Limpar-Pasta $p 1
        $total += $liberado
        $resultados += ("  {0}: {1} liberados" -f $p, (MB $liberado))
    }
    Limpar-Linha
    $resultados | ForEach-Object { Write-Host $_ }
    Ok "Total liberado: $(MB $total) (arquivos em uso ou com menos de 1 dia foram mantidos)."
    Escrever-Log "Limpeza de temporários: $(MB $total)"
}

function Limpeza-Avancada {
    Titulo 'Limpeza de disco avançada'
    Write-Host 'Abre a Limpeza de Disco do Windows (inclui arquivos de sistema e de atualizações).'
    Write-Host 'Obs.: os itens "por usuário" da Limpeza de Disco são do admin que abriu o painel; para o usuário logado, use a limpeza de temporários.'
    Start-Process cleanmgr.exe -ArgumentList "/d $env:SystemDrive"
    Escrever-Log 'Abriu a Limpeza de Disco'
}

function Reparar-ArquivosWindows {
    Titulo 'Verificação e reparo de arquivos do Windows (SFC)'
    Aviso 'Pode levar de 10 a 20 minutos. Não feche esta janela.'
    sfc /scannow
    Escrever-Log "SFC /scannow executado (código $LASTEXITCODE)"
    if ($LASTEXITCODE -ne 0) { Aviso "O SFC terminou com código ${LASTEXITCODE}: leia a mensagem acima e, se não reparou, rode o DISM e depois o SFC de novo." }
}

function Reparar-ImagemWindows {
    Titulo 'Reparo da imagem do Windows (DISM)'
    Write-Host 'O DISM conserta a imagem de onde o SFC tira as cópias boas. Por isso vem antes do SFC.'
    Aviso 'Não feche a janela.'
    DISM /Online /Cleanup-Image /RestoreHealth
    $codigo = $LASTEXITCODE
    Escrever-Log "DISM RestoreHealth executado (código $codigo)"
    # 3010 = concluído, falta reiniciar.
    if ($codigo -notin 0, 3010) { Erro "O DISM falhou (código $codigo). Confira a internet e tente de novo."; return }
    if ($codigo -eq 3010) { Aviso 'O DISM terminou, mas pede para reiniciar. Reinicie o PC e depois rode o SFC.'; return }
    Ok 'Imagem do Windows em ordem.'
    Write-Host 'Próximo passo: o SFC, que usa essa imagem para reparar os arquivos do Windows (10 a 20 minutos).'
    if (Confirmar 'Rodar o SFC agora?') { Reparar-ArquivosWindows }
}

function Verificar-Disco {
    Titulo "Verificação do disco $env:SystemDrive (somente leitura)"
    chkdsk $env:SystemDrive /scan
    # 0 = sem erros; 1 = erros corrigidos; 2 = limpeza feita; 3 = não conseguiu verificar ou achou erros a corrigir.
    if ($LASTEXITCODE -ge 3) { Aviso "O chkdsk encontrou problemas ou não conseguiu verificar (código $LASTEXITCODE). Faça backup e veja a saúde do disco." }
    Escrever-Log "chkdsk $env:SystemDrive /scan executado (código $LASTEXITCODE)"
}

function Saude-Disco {
    Titulo 'Saúde do disco (HD/SSD)'
    Iniciar-Etapas 2
    Etapa 'Lendo os discos...'
    $discos = Get-PhysicalDisk | ForEach-Object {
        $c = $_ | Get-StorageReliabilityCounter -ErrorAction SilentlyContinue
        [pscustomobject]@{
            Disco       = $_.FriendlyName
            Tipo        = $_.MediaType
            Tamanho     = '{0:N0} GB' -f ($_.Size / 1GB)
            Saude       = $_.HealthStatus
            Situacao    = $_.OperationalStatus
            Temperatura = if ($c.Temperature) { "$($c.Temperature) °C" } else { '-' }
            Desgaste    = if ($null -ne $c.Wear) { "$($c.Wear)%" } else { '-' }
            ErrosLeitura = $c.ReadErrorsTotal
        }
    }
    Etapa 'Lendo as unidades...'
    $volumes = Get-Volume | Where-Object DriveLetter | Select-Object DriveLetter, FileSystemLabel,
        @{n = 'Livre'; e = { '{0:N1} GB' -f ($_.SizeRemaining / 1GB) } },
        @{n = 'Total'; e = { '{0:N1} GB' -f ($_.Size / 1GB) } }
    Limpar-Linha
    $discos | Format-List | Out-Host
    $volumes | Format-Table -AutoSize | Out-Host
    Aviso 'Se Saude não for "Healthy" ou o desgaste estiver alto, programe a troca do disco.'
    Escrever-Log 'Consultou a saúde do disco'
}

# Cria um ponto de restauração e confere se o Windows o registrou de fato.
# O Windows ignora (só com um aviso, sem erro) um segundo ponto em menos de 24 h; por isso
# esse limite é zerado durante a criação e volta ao valor anterior logo em seguida.
function Novo-PontoRestauracao([string]$descricao) {
    $chave = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\SystemRestore'
    $nomeValor = 'SystemRestorePointCreationFrequency'
    $anterior = (Get-ItemProperty -Path $chave -Name $nomeValor -ErrorAction SilentlyContinue).$nomeValor
    $ultimo = [int](Get-ComputerRestorePoint -ErrorAction SilentlyContinue | Measure-Object SequenceNumber -Maximum).Maximum
    try {
        New-ItemProperty -Path $chave -Name $nomeValor -Value 0 -PropertyType DWord -Force -ErrorAction Stop | Out-Null
        Checkpoint-Computer -Description $descricao -RestorePointType MODIFY_SETTINGS -ErrorAction Stop -WarningAction SilentlyContinue
    } finally {
        if ($null -eq $anterior) { Remove-ItemProperty -Path $chave -Name $nomeValor -ErrorAction SilentlyContinue }
        else { New-ItemProperty -Path $chave -Name $nomeValor -Value $anterior -PropertyType DWord -Force -ErrorAction SilentlyContinue | Out-Null }
    }
    $novo = Get-ComputerRestorePoint -ErrorAction SilentlyContinue | Where-Object { $_.SequenceNumber -gt $ultimo } | Select-Object -Last 1
    if (-not $novo) { throw 'o Windows não registrou o ponto (a Proteção do Sistema pode estar desligada no disco do Windows).' }
    return $novo
}

function Criar-PontoRestauracao {
    Titulo 'Criar ponto de restauração'
    Write-Host 'Guarda o estado atual do Windows (configurações, drivers, programas e registro).'
    Write-Host 'Arquivos pessoais (documentos, fotos) não entram no ponto de restauração.'
    $padrao = 'Painel TI - manual {0:dd/MM/yyyy HH:mm}' -f (Get-Date)
    $descricao = "$(Read-Host "Descrição (Enter para '$padrao')")".Trim()
    if (-not $descricao) { $descricao = $padrao }

    Iniciar-Etapas 1
    Etapa 'Criando o ponto de restauração (pode levar 1 minuto)...'
    $ponto = $null
    try { $ponto = Novo-PontoRestauracao $descricao }
    catch {
        $motivo = $_.Exception.Message
        Erro "Ponto de restauração não criado: $motivo"
        if (-not (Confirmar "Ligar a Proteção do Sistema no $env:SystemDrive e tentar de novo?")) {
            Escrever-Log "Ponto de restauração: falhou ($motivo)"
            return
        }
        Iniciar-Etapas 2
        Etapa "Ligando a Proteção do Sistema no $env:SystemDrive..."
        try { Enable-ComputerRestore -Drive "$env:SystemDrive\" -ErrorAction Stop }
        catch {
            Erro "Não consegui ligar a Proteção do Sistema: $($_.Exception.Message)"
            Escrever-Log "Ponto de restauração: falhou ao ligar a Proteção do Sistema ($($_.Exception.Message))"
            return
        }
        Etapa 'Criando o ponto de restauração...'
        try { $ponto = Novo-PontoRestauracao $descricao }
        catch {
            Erro "Ponto de restauração não criado: $($_.Exception.Message)"
            Escrever-Log "Ponto de restauração: falhou ($($_.Exception.Message))"
            return
        }
        Ok "Proteção do Sistema ligada no $env:SystemDrive."
    }

    Ok ('Ponto de restauração criado: {0} (nº {1}).' -f $ponto.Description, $ponto.SequenceNumber)
    Write-Host 'Para voltar a ele: Executar > rstrui.exe (Restauração do Sistema).'
    Write-Host ''
    Write-Host 'Últimos pontos de restauração neste PC:'
    Get-ComputerRestorePoint -ErrorAction SilentlyContinue | Select-Object -Last 5 |
        Format-Table @{n = 'Nº'; e = { $_.SequenceNumber } }, @{n = 'Data'; e = { $_.ConvertToDateTime($_.CreationTime) } }, Description -AutoSize | Out-Host
    Escrever-Log "Ponto de restauração criado: $($ponto.Description)"
}

# Primeiro executável de uma linha de comando do registro (ex.: '"C:\x\a.exe" /min' -> 'C:\x\a.exe').
# $perfil = pasta do usuário dono da entrada: as variáveis do perfil (%APPDATA%, %LOCALAPPDATA%...) são
# trocadas pelas dele, porque o painel roda como admin e as do processo apontam para o perfil do admin.
function Executavel-DoComando([string]$comando, [string]$perfil) {
    $cmd = $comando
    if ($perfil) {
        $cmd = $cmd -replace '%USERPROFILE%', $perfil -replace '%LOCALAPPDATA%', "$perfil\AppData\Local" `
                    -replace '%APPDATA%', "$perfil\AppData\Roaming" -replace '%TEMP%|%TMP%', "$perfil\AppData\Local\Temp"
    }
    $cmd = [Environment]::ExpandEnvironmentVariables($cmd).Trim()
    if ($cmd -match '^"([^"]+)"') { return $Matches[1] }
    if ($cmd -match '^(.+?\.(exe|com|bat|cmd|vbs|vbe|js|wsf|ps1|msi|dll|lnk|url|hta|scr|cpl|msc|jar))(\s|,|$)') { return $Matches[1] }
    return ($cmd -split '\s+')[0]
}

# Só acusa como quebrado o que aponta, com certeza, para um arquivo local que não existe.
# Na dúvida, NÃO acusa: comandos sem caminho (MsiExec.exe, rundll32), variável de perfil sem dono conhecido,
# caminho sem extensão (ex.: C:\Program Files\App sem aspas), rede (\\servidor), pendrive/HD desconectado,
# unidade mapeada (o admin não enxerga as do usuário) ou disco travado pelo BitLocker.
function Caminho-Ausente([string]$comando, [string]$perfil) {
    if (-not $comando) { return $false }
    if (-not $perfil -and $comando -match '%(USERPROFILE|APPDATA|LOCALAPPDATA|TEMP|TMP|HOMEPATH)%') { return $false }
    $exe = Executavel-DoComando $comando $perfil
    try {
        if ($exe -match '%' -or -not [IO.Path]::IsPathRooted($exe)) { return $false }
        if ($exe -like '\\*') { return $false }
        if (-not [IO.Path]::GetExtension($exe)) { return $false }
        # Aliases de apps da Store (WindowsApps) são stubs que o Test-Path não enxerga: não acusar.
        if ($exe -like '*\WindowsApps\*') { return $false }
        $disco = New-Object IO.DriveInfo ([IO.Path]::GetPathRoot($exe))
        if (-not $disco.IsReady -or $disco.DriveType -ne [IO.DriveType]::Fixed) { return $false }
        # Disco travado pelo BitLocker aparece como pronto, mas sem sistema de arquivos conhecido.
        if ($disco.DriveFormat -notin 'NTFS', 'ReFS', 'FAT32', 'exFAT') { return $false }
        return -not (Test-Path -LiteralPath $exe)
    } catch { return $false }
}

# 'HKLM:\X' -> 'HKLM\X' e 'Registry::HKEY_USERS\X' -> 'HKU\X' (formato do reg.exe).
function Chave-ParaRegExe([string]$chave) {
    $chave -replace '^HKLM:\\', 'HKLM\' -replace '^Registry::HKEY_USERS\\', 'HKU\'
}

function Corrigir-Registro {
    Titulo 'Corrigir registro do Windows'
    Write-Host 'Procura entradas quebradas do registro: programas que iniciam com o Windows e'
    Write-Host 'programas na lista de "Aplicativos instalados" cujos arquivos não existem mais.'
    $usuario = Obter-UsuarioLogado
    $raizes = @('HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion', 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion')
    if ($usuario -and $usuario.Sid -and (Test-Path "Registry::HKEY_USERS\$($usuario.Sid)")) {
        $raizes += "Registry::HKEY_USERS\$($usuario.Sid)\Software\Microsoft\Windows\CurrentVersion"
    } else {
        Aviso 'Usuário logado não identificado: as entradas do perfil dele não serão verificadas.'
    }

    $achados = New-Object System.Collections.Generic.List[object]
    Iniciar-Etapas $raizes.Count
    foreach ($raiz in $raizes) {
        $onde = if ($raiz -like 'Registry::HKEY_USERS*') { 'do usuário logado' } elseif ($raiz -like '*WOW6432Node*') { 'de 32 bits' } else { 'do computador' }
        Etapa "Verificando entradas $onde..."
        $perfil = if ($raiz -like 'Registry::HKEY_USERS*') { $usuario.Perfil } else { $null }
        foreach ($sub in 'Run', 'RunOnce') {
            $chave = "$raiz\$sub"
            $item = Get-Item -LiteralPath $chave -ErrorAction SilentlyContinue
            if (-not $item) { continue }
            foreach ($nome in $item.GetValueNames()) {
                if (-not $nome) { continue }
                # Sem expandir %APPDATA% etc.: expandido aqui viraria o perfil do admin, não o do usuário.
                $valor = "$($item.GetValue($nome, $null, [Microsoft.Win32.RegistryValueOptions]::DoNotExpandEnvironmentNames))"
                if (Caminho-Ausente $valor $perfil) {
                    $achados.Add([pscustomobject]@{ Tipo = 'Inicialização'; Nome = $nome; Arquivo = (Executavel-DoComando $valor $perfil); Chave = $chave; Valor = $nome })
                }
            }
        }
        foreach ($app in Get-ChildItem -LiteralPath "$raiz\Uninstall" -ErrorAction SilentlyContinue) {
            $p = Get-ItemProperty -LiteralPath $app.PSPath -ErrorAction SilentlyContinue
            if (-not ($p.DisplayName -and $p.UninstallString)) { continue }
            if ($p.InstallLocation -and (Test-Path -LiteralPath $p.InstallLocation -ErrorAction SilentlyContinue)) { continue }
            if (Caminho-Ausente $p.UninstallString $perfil) {
                $achados.Add([pscustomobject]@{ Tipo = 'Programa fantasma'; Nome = $p.DisplayName; Arquivo = (Executavel-DoComando $p.UninstallString $perfil); Chave = ($app.PSPath -replace '^Microsoft\.PowerShell\.Core\\Registry::HKEY_LOCAL_MACHINE\\', 'HKLM:\' -replace '^Microsoft\.PowerShell\.Core\\Registry::', 'Registry::'); Valor = $null })
            }
        }
    }

    if ($achados.Count -eq 0) {
        Ok 'Nenhuma entrada quebrada encontrada no registro.'
        Write-Host 'Se o Windows está com erros de sistema, use as opções de DISM e SFC, nessa ordem.'
        Escrever-Log 'Registro: nenhuma entrada quebrada'
        return
    }

    Limpar-Linha
    $i = 0
    foreach ($a in $achados) {
        $i++
        Write-Host (' {0,2}. [{1}] {2}' -f $i, $a.Tipo, $a.Nome)
        Write-Host ('     arquivo que não existe mais: {0}' -f $a.Arquivo) -ForegroundColor DarkGray
    }
    Write-Host ''
    if (-not (Confirmar "Remover as $i entrada(s) quebrada(s)? Um backup é feito antes")) { return }

    $chaves = @($achados.Chave | Select-Object -Unique)
    Iniciar-Etapas (1 + $chaves.Count + $achados.Count)
    Etapa 'Criando ponto de restauração (pode levar 1 minuto)...'
    try {
        Novo-PontoRestauracao 'Painel TI - antes de corrigir o registro' | Out-Null
        Ok 'Ponto de restauração criado.'
    } catch { Aviso "Ponto de restauração não criado ($($_.Exception.Message)). Seguindo só com o backup .reg." }

    $backup = Join-Path $PastaTI ("Registro_{0}_{1:yyyy-MM-dd_HHmm}" -f $env:COMPUTERNAME, (Get-Date))
    New-Item -ItemType Directory -Path $backup -Force | Out-Null
    $n = 0
    foreach ($chave in $chaves) {
        $n++
        Etapa "Fazendo backup ($n de $($chaves.Count))..."
        reg.exe export (Chave-ParaRegExe $chave) (Join-Path $backup ('{0:D2}.reg' -f $n)) /y | Out-Null
        if ($LASTEXITCODE -ne 0) { Erro "Não consegui fazer backup de $chave. Nada foi removido."; return }
    }
    Ok "Backup salvo em $backup (dois cliques num .reg desfazem a correção)."

    $removidos = 0
    foreach ($a in $achados) {
        Etapa "Removendo $($a.Nome)..."
        try {
            # -Name aceita curingas (* ? [ ]): escapa para remover só o valor com esse nome exato.
            if ($a.Valor) { Remove-ItemProperty -LiteralPath $a.Chave -Name ([Management.Automation.WildcardPattern]::Escape($a.Valor)) -ErrorAction Stop }
            else { Remove-Item -LiteralPath $a.Chave -Recurse -Force -ErrorAction Stop }
            $removidos++
        } catch { Erro "$($a.Nome): $($_.Exception.Message)" }
    }
    Ok "$removidos de $($achados.Count) entrada(s) removida(s)."
    Escrever-Log "Registro: removeu $removidos entrada(s) quebrada(s); backup em $backup"
}

# ---------- Serviços travados ----------

# Para (se preciso) e inicia um serviço. Devolve true se ele voltou a rodar.
function Reiniciar-Servico([string]$nome) {
    $s = Get-Service $nome -ErrorAction SilentlyContinue
    if (-not $s) { Aviso "O serviço $nome não existe neste PC."; return $false }
    try {
        if ($s.Status -ne 'Stopped') { Stop-Service $nome -Force -ErrorAction Stop }
        Start-Service $nome -ErrorAction Stop
    } catch {}
    return ((Get-Service $nome).Status -eq 'Running')
}

# Zera o cache do Windows Update: para os serviços, renomeia SoftwareDistribution e catroot2
# (o Windows recria as pastas vazias) e sobe os serviços de novo. As pastas antigas ficam como .old-DATA.
function Reset-WindowsUpdate {
    $servicos = 'wuauserv', 'bits', 'cryptsvc'
    $pastas = "$env:windir\SoftwareDistribution", "$env:windir\System32\catroot2"
    $sufixo = '{0:yyyyMMdd-HHmmss}' -f (Get-Date)
    Iniciar-Etapas 4
    Etapa 'Parando os serviços do Windows Update...'
    foreach ($s in $servicos + 'msiserver') { Stop-Service $s -Force -ErrorAction SilentlyContinue }
    Etapa 'Renomeando o cache de atualizações...'
    foreach ($p in $pastas) {
        if (-not (Test-Path $p)) { continue }
        $novo = '{0}.old-{1}' -f (Split-Path $p -Leaf), $sufixo
        $feito = $false
        # O Windows às vezes religa um serviço sozinho; para de novo e tenta mais uma vez.
        for ($t = 0; $t -lt 2 -and -not $feito; $t++) {
            try { Rename-Item $p $novo -ErrorAction Stop; $feito = $true }
            catch { foreach ($s in $servicos) { Stop-Service $s -Force -ErrorAction SilentlyContinue }; Start-Sleep -Seconds 2 }
        }
        if ($feito) { Ok "Renomeado: $p" } else { Erro "Não foi possível renomear $p (arquivo em uso)." }
    }
    Etapa 'Iniciando os serviços...'
    foreach ($s in $servicos) { Start-Service $s -ErrorAction SilentlyContinue }
    Etapa 'Conferindo...'
    $parados = @($servicos | Where-Object { (Get-Service $_).Status -ne 'Running' })
    if ($parados.Count) { Erro "Não voltaram: $($parados -join ', '). Verifique em services.msc." }
    else { Ok 'Windows Update zerado. Use "Procurar atualizações do Windows" para baixar de novo.' }
    Write-Host 'As pastas .old podem ser apagadas depois que as atualizações voltarem a funcionar.'
    Escrever-Log "Reset do Windows Update (pastas antigas: *.old-$sufixo)"
}

function Reiniciar-Servicos {
    Titulo 'Reiniciar serviços travados'
    Write-Host '  [1] Impressão (Spooler)'
    Write-Host '  [2] Windows Update (zera o cache de atualizações)'
    Write-Host '  [3] Pesquisa do Windows (menu Iniciar não encontra nada)'
    Write-Host '  [0] Voltar'
    $op = "$(Read-Host 'Escolha')".Trim()
    switch ($op) {
        '1' {
            Iniciar-Etapas 1
            Etapa 'Reiniciando o serviço de impressão...'
            if (Reiniciar-Servico 'Spooler') { Ok 'Serviço de impressão reiniciado.' }
            else { Erro 'O serviço de impressão não voltou. Tente "Limpar fila de impressão travada".' }
            Escrever-Log 'Reiniciou o Spooler'
        }
        '2' {
            Aviso 'Para o Windows Update e apaga o cache de atualizações baixadas (o histórico é mantido).'
            if (Confirmar 'Continuar?') { Reset-WindowsUpdate }
        }
        '3' {
            Iniciar-Etapas 2
            Etapa 'Reiniciando o serviço de pesquisa...'
            $ok = Reiniciar-Servico 'WSearch'
            Etapa 'Reabrindo a pesquisa do menu Iniciar...'
            Get-Process SearchHost, SearchApp, SearchUI -ErrorAction SilentlyContinue | Stop-Process -Force
            if ($ok) { Ok 'Pesquisa do Windows reiniciada. A indexação pode levar alguns minutos para voltar.' }
            else { Erro 'O serviço de pesquisa (WSearch) não voltou. Verifique em services.msc.' }
            Escrever-Log 'Reiniciou a Pesquisa do Windows'
        }
    }
}

# ---------- Programas que abrem com o Windows ----------
# Desativa do mesmo jeito que o Gerenciador de Tarefas (chaves StartupApproved): nada é apagado.

$ChaveAprovados = 'SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved'

# O primeiro byte do valor em StartupApproved é ímpar quando o item foi desativado.
function Item-Desativado([string]$chaveAprovados, [string]$nome) {
    $k = Get-Item -LiteralPath $chaveAprovados -ErrorAction SilentlyContinue
    if (-not $k) { return $false }
    $v = $k.GetValue($nome)
    return ($v -is [byte[]] -and $v.Length -gt 0 -and ($v[0] -band 1))
}

function Definir-ItemInicializacao([string]$chaveAprovados, [string]$nome, [bool]$ativar) {
    if (-not (Test-Path -LiteralPath $chaveAprovados)) { New-Item -Path $chaveAprovados -Force | Out-Null }
    $bytes = New-Object byte[] 12
    $bytes[0] = if ($ativar) { 2 } else { 3 }
    if (-not $ativar) { [BitConverter]::GetBytes((Get-Date).ToFileTime()).CopyTo($bytes, 4) }
    New-ItemProperty -LiteralPath $chaveAprovados -Name $nome -PropertyType Binary -Value $bytes -Force | Out-Null
}

function Listar-Inicializacao($usuario) {
    $itens = New-Object System.Collections.Generic.List[object]
    $run = 'SOFTWARE\Microsoft\Windows\CurrentVersion\Run'
    $hku = if ($usuario -and $usuario.Sid) { "Registry::HKEY_USERS\$($usuario.Sid)" } else { $null }

    # Registro (Run)
    $fontes = @(
        @{ Origem = 'todos os usuários'; Chave = "HKLM:\$run"; Aprov = "HKLM:\$ChaveAprovados\Run" },
        @{ Origem = 'todos os usuários'; Chave = 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Run'; Aprov = "HKLM:\$ChaveAprovados\Run32" }
    )
    if ($hku) { $fontes += @{ Origem = 'usuário logado'; Chave = "$hku\$run"; Aprov = "$hku\$ChaveAprovados\Run" } }
    foreach ($f in $fontes) {
        $k = Get-Item -LiteralPath $f.Chave -ErrorAction SilentlyContinue
        if (-not $k) { continue }
        foreach ($nome in $k.GetValueNames()) {
            if (-not $nome) { continue }
            $itens.Add([pscustomobject]@{ Origem = $f.Origem; Nome = $nome; Comando = [string]$k.GetValue($nome, $null, [Microsoft.Win32.RegistryValueOptions]::DoNotExpandEnvironmentNames); Aprov = $f.Aprov; Tarefa = $null })
        }
    }

    # Pastas "Inicializar"
    $pastas = @(@{ Origem = 'todos os usuários'; Pasta = "$env:ProgramData\Microsoft\Windows\Start Menu\Programs\StartUp"; Aprov = "HKLM:\$ChaveAprovados\StartupFolder" })
    if ($hku -and $usuario.Perfil) {
        $pastas += @{ Origem = 'usuário logado'; Pasta = (Join-Path $usuario.Perfil 'AppData\Roaming\Microsoft\Windows\Start Menu\Programs\Startup'); Aprov = "$hku\$ChaveAprovados\StartupFolder" }
    }
    foreach ($p in $pastas) {
        Get-ChildItem -LiteralPath $p.Pasta -File -ErrorAction SilentlyContinue | Where-Object Name -ne 'desktop.ini' | ForEach-Object {
            $itens.Add([pscustomobject]@{ Origem = $p.Origem; Nome = $_.Name; Comando = $_.FullName; Aprov = $p.Aprov; Tarefa = $null })
        }
    }

    # Tarefas agendadas que rodam no logon (fora as do próprio Windows)
    Get-ScheduledTask -ErrorAction SilentlyContinue | Where-Object {
        $_.TaskPath -notlike '\Microsoft\*' -and
        ($_.Triggers | Where-Object { $_.CimClass.CimClassName -eq 'MSFT_TaskLogonTrigger' })
    } | ForEach-Object {
        $acao = $_.Actions | Select-Object -First 1
        $itens.Add([pscustomobject]@{ Origem = 'tarefa agendada'; Nome = $_.TaskName; Comando = ("$($acao.Execute) $($acao.Arguments)").Trim(); Aprov = $null; Tarefa = $_ })
    }
    return , $itens
}

function Item-Ativo($item) {
    if ($item.Tarefa) {
        $t = Get-ScheduledTask -TaskName $item.Tarefa.TaskName -TaskPath $item.Tarefa.TaskPath -ErrorAction SilentlyContinue
        return ($t -and $t.State -ne 'Disabled')
    }
    return -not (Item-Desativado $item.Aprov $item.Nome)
}

function Programas-Inicializacao {
    Titulo 'Programas que abrem com o Windows'
    $usuario = Obter-UsuarioLogado
    if (-not ($usuario -and $usuario.Sid)) { Aviso 'Nenhum usuário logado encontrado; mostrando só os itens de todos os usuários.' }
    while ($true) {
        Iniciar-Etapas 1
        Etapa 'Lendo os programas de inicialização...'
        $itens = Listar-Inicializacao $usuario
        Limpar-Linha
        if ($itens.Count -eq 0) { Ok 'Nenhum programa configurado para abrir com o Windows.'; break }
        Write-Host ''
        for ($n = 0; $n -lt $itens.Count; $n++) {
            $i = $itens[$n]
            $ativo = Item-Ativo $i
            $cmd = $i.Comando
            if ($cmd.Length -gt 70) { $cmd = $cmd.Substring(0, 67) + '...' }
            Write-Host (' {0,2}. {1,-10} {2}  ({3})' -f ($n + 1), $(if ($ativo) { 'ativo' } else { 'DESATIVADO' }), $i.Nome, $i.Origem) -ForegroundColor $(if ($ativo) { 'Gray' } else { 'DarkGray' })
            Write-Host "                 $cmd" -ForegroundColor DarkGray
        }
        Write-Host ''
        Write-Host 'Nada é apagado: o item só deixa de abrir com o Windows e pode ser reativado aqui.'
        $op = "$(Read-Host 'Número para desativar/reativar (Enter volta ao menu)')".Trim()
        if (-not $op) { break }
        $idx = 0
        if (-not [int]::TryParse($op, [ref]$idx) -or $idx -lt 1 -or $idx -gt $itens.Count) { Aviso 'Número inválido.'; continue }
        $i = $itens[$idx - 1]
        $ativar = -not (Item-Ativo $i)
        try {
            if ($i.Tarefa) {
                if ($ativar) { Enable-ScheduledTask -InputObject $i.Tarefa -ErrorAction Stop | Out-Null }
                else { Disable-ScheduledTask -InputObject $i.Tarefa -ErrorAction Stop | Out-Null }
            } else {
                Definir-ItemInicializacao $i.Aprov $i.Nome $ativar
            }
            $acao = if ($ativar) { 'reativado' } else { 'desativado' }
            Ok "$($i.Nome): $acao."
            Escrever-Log "Inicialização: $($i.Nome) ($($i.Origem)) $acao"
        } catch {
            Erro "Não foi possível alterar $($i.Nome): $($_.Exception.Message)"
        }
    }
}

# ---------- Data e hora ----------

# Diferença em segundos entre o relógio do PC e o servidor de horário; $null se ele não respondeu.
function Diferenca-Horario([string]$servidor = 'time.windows.com') {
    $saida = w32tm /stripchart /computer:$servidor /samples:1 /dataonly 2>&1
    $m = [regex]::Match(($saida -join ' '), '([+-]\d+[.,]\d+)s')
    if (-not $m.Success) { return $null }
    return [double]::Parse($m.Groups[1].Value.Replace(',', '.'), [Globalization.CultureInfo]::InvariantCulture)
}

function Sincronizar-Horario {
    Titulo 'Sincronizar data e hora'
    Iniciar-Etapas 4
    Etapa 'Comparando o relógio com time.windows.com...'
    $antes = Diferenca-Horario
    Limpar-Linha
    Write-Host ('  Hora do PC : {0:dd/MM/yyyy HH:mm:ss}' -f (Get-Date))
    Write-Host ('  Fuso       : {0}' -f (Get-TimeZone).DisplayName)
    Write-Host ('  Fonte      : {0}' -f "$(w32tm /query /source 2>$null)".Trim())
    if ($null -ne $antes) { Write-Host ('  Diferença  : {0:N1} s' -f $antes) }
    else { Aviso 'time.windows.com não respondeu (porta UDP 123 bloqueada?).' }

    Etapa 'Ligando o serviço de horário...'
    if ((Get-Service w32time).StartType -eq 'Disabled') { Set-Service w32time -StartupType Manual }
    Start-Service w32time -ErrorAction SilentlyContinue

    Etapa 'Sincronizando...'
    w32tm /resync /rediscover 2>&1 | Out-Null
    if ($LASTEXITCODE -ne 0) {
        if ((Get-CimInstance Win32_ComputerSystem).PartOfDomain) {
            Erro 'Não sincronizou. PC em domínio: o horário vem do controlador de domínio (verifique a rede/VPN).'
        } elseif (Confirmar 'Não sincronizou. Configurar o PC para usar time.windows.com e tentar de novo?') {
            w32tm /config /manualpeerlist:'time.windows.com,0x9' /syncfromflags:manual /update 2>&1 | Out-Null
            Restart-Service w32time -Force -ErrorAction SilentlyContinue
            w32tm /resync /rediscover 2>&1 | Out-Null
            Escrever-Log 'Horário: configurou time.windows.com como fonte'
        }
    }

    Etapa 'Conferindo...'
    $depois = Diferenca-Horario
    Limpar-Linha
    if ($null -eq $depois) { Aviso 'Não deu para conferir o resultado com time.windows.com.' }
    elseif ([math]::Abs($depois) -le 5) { Ok ('Relógio certo (diferença de {0:N1} s).' -f $depois) }
    else {
        Erro ('O relógio continua com {0:N0} s de diferença.' -f $depois)
        Write-Host 'Diferença de horas cheias = fuso horário errado. Diferença grande = acerte a data à mão e rode de novo.'
        if (Confirmar 'Abrir as configurações de data e hora?') { Start-Process 'ms-settings:dateandtime' }
    }
    Escrever-Log ('Sincronizou o horário (diferença antes: {0}; depois: {1})' -f $antes, $depois)
}

# ---------- Rede ----------

function Reset-Rede {
    Titulo 'Reset de rede (IP, Winsock e DNS)'
    Aviso 'O reset vale depois de REINICIAR o PC. Acesso remoto (AnyDesk, Assistência Rápida, RDP) cai no reinício.'
    if ($env:SESSIONNAME -like 'RDP-*') { Aviso 'Você está numa Área de Trabalho Remota: só reinicie se tiver outro jeito de voltar ao PC.' }
    if (-not (Confirmar 'Continuar?')) { return }
    # Sem "ipconfig /release": derrubaria agora a conexão de quem está atendendo remotamente.
    Iniciar-Etapas 3
    $falhas = @()
    Etapa 'Limpando o cache de DNS...';   ipconfig /flushdns 2>&1 | Out-Null
    Etapa 'Redefinindo o Winsock...';     netsh winsock reset 2>&1 | Out-Null; if ($LASTEXITCODE -ne 0) { $falhas += 'Winsock' }
    Etapa 'Redefinindo o TCP/IP...';      netsh int ip reset (Join-Path $PastaTI 'reset-ip.log') 2>&1 | Out-Null; if ($LASTEXITCODE -ne 0) { $falhas += 'TCP/IP' }
    if ($falhas.Count) { Aviso "Não foi possível redefinir: $($falhas -join ', ')." }
    else { Ok 'Rede redefinida. Reinicie o computador para concluir.' }
    Escrever-Log "Reset de rede$(if ($falhas.Count) { " (falhou: $($falhas -join ', '))" })"
}

function Info-Rede {
    Titulo 'Informações de rede'
    Iniciar-Etapas 2
    Etapa 'Lendo as placas de rede...'
    $placas = Get-NetIPConfiguration | Where-Object { $_.NetAdapter.Status -eq 'Up' } | ForEach-Object {
        [pscustomobject]@{
            Placa   = $_.InterfaceAlias
            IP      = ($_.IPv4Address.IPAddress -join ', ')
            Gateway = ($_.IPv4DefaultGateway.NextHop -join ', ')
            DNS     = ($_.DNSServer | Where-Object AddressFamily -eq 2).ServerAddresses -join ', '
        }
    }
    Etapa 'Lendo o Wi-Fi...'
    $wifi = netsh wlan show interfaces 2>$null | Select-String 'SSID|Sinal|Signal' | Select-Object -First 3
    Limpar-Linha
    $placas | Format-List | Out-Host
    if ($wifi) { Write-Host 'Wi-Fi:'; $wifi | ForEach-Object { Write-Host "  $($_.Line.Trim())" } }
    Escrever-Log 'Consultou informações de rede'
}

# Abre uma conexão TCP com tempo limite (sem a barra de progresso do Test-NetConnection).
function Testar-Porta([string]$alvo, [int]$porta, [int]$ms = 3000) {
    $tcp = New-Object System.Net.Sockets.TcpClient
    try {
        $tarefa = $tcp.ConnectAsync($alvo, $porta)
        return ($tarefa.Wait($ms) -and $tcp.Connected)
    } catch { return $false }
    finally { $tcp.Dispose() }
}

# Ping com tempo limite: true se qualquer uma das tentativas responder.
function Testar-Ping([string]$alvo, [int]$ms = 2000, [int]$tentativas = 2) {
    $ping = New-Object System.Net.NetworkInformation.Ping
    try {
        for ($i = 0; $i -lt $tentativas; $i++) {
            try { if ($ping.Send($alvo, $ms).Status -eq 'Success') { return $true } } catch {}
        }
        return $false
    } finally { $ping.Dispose() }
}

function Testar-Conexao {
    Titulo 'Testes de conectividade'
    Iniciar-Etapas 7
    Etapa 'Procurando o roteador...'
    $gateway = (Get-NetIPConfiguration | Where-Object IPv4DefaultGateway | Select-Object -First 1).IPv4DefaultGateway.NextHop
    $testes = @(
        @{ Nome = 'Roteador (gateway)'; Alvo = $gateway; Porta = $null },
        @{ Nome = 'Internet (8.8.8.8)'; Alvo = '8.8.8.8'; Porta = $null },
        @{ Nome = 'DNS (google.com)'; Alvo = 'google.com'; Porta = 443 },
        @{ Nome = 'Microsoft 365 / Outlook'; Alvo = 'outlook.office365.com'; Porta = 443 },
        @{ Nome = 'SharePoint da empresa'; Alvo = $SharePointEmpresa; Porta = 443 },
        @{ Nome = 'Teams'; Alvo = 'teams.microsoft.com'; Porta = 443 }
    )
    foreach ($t in $testes) {
        Etapa "Testando $($t.Nome)..."
        if (-not $t.Alvo) { Erro "$($t.Nome): sem gateway (cabo/Wi-Fi desconectado?)"; continue }
        if ($t.Alvo -like 'suaempresa*') { Aviso "$($t.Nome): endereço não configurado no início do PainelTI.ps1 (pulado)."; continue }
        if ($t.Porta) { $ok = Testar-Porta $t.Alvo $t.Porta }
        else {
            # Muitas redes bloqueiam ping: para a internet, tenta também a porta 53 (DNS do Google).
            $ok = (Testar-Ping $t.Alvo) -or ($t.Alvo -eq '8.8.8.8' -and (Testar-Porta $t.Alvo 53))
        }
        if ($ok) { Ok "$($t.Nome)" }
        elseif ($t.Nome -like 'Roteador*') { Erro "$($t.Nome) não respondeu ao ping (alguns roteadores bloqueiam ping: confira os testes seguintes)" }
        else { Erro "$($t.Nome) não respondeu" }
    }
    Write-Host ''
    Write-Host 'Leitura: falhou o roteador = problema no cabo/Wi-Fi; roteador ok e internet não = link da operadora;'
    Write-Host 'internet ok e Microsoft não = DNS/firewall ou instabilidade da Microsoft.'
    Escrever-Log 'Testes de conectividade'
}

function Limpar-DNS {
    Titulo 'Limpar cache de DNS'
    ipconfig /flushdns
    Escrever-Log 'Flush DNS'
}

function Abrir-ConexoesRede { Start-Process ncpa.cpl; Escrever-Log 'Abriu Conexões de Rede' }

# ---------- Impressão ----------

function Limpar-FilaImpressao {
    Titulo 'Limpar fila de impressão travada'
    Iniciar-Etapas 3
    Etapa 'Parando o serviço de impressão...'
    $spooler = Get-Service Spooler -ErrorAction SilentlyContinue
    if (-not $spooler) { Erro 'O serviço de impressão (Spooler) não existe neste PC.'; return }
    try {
        Stop-Service Spooler -Force -NoWait -ErrorAction Stop
        $spooler.WaitForStatus('Stopped', [TimeSpan]::FromSeconds(20))
    } catch {
        # Spooler preso ao parar (comum com driver ruim): encerra o processo à força.
        Stop-Process -Name spoolsv -Force -ErrorAction SilentlyContinue
        Start-Sleep -Seconds 2
    }
    if ((Get-Service Spooler).Status -ne 'Stopped') { Erro 'Não consegui parar o serviço de impressão. Nada foi apagado.'; return }
    Etapa 'Apagando os trabalhos travados...'
    Get-ChildItem -LiteralPath "$env:windir\System32\spool\PRINTERS" -File -Force -ErrorAction SilentlyContinue |
        ForEach-Object { Remove-Item -LiteralPath $_.FullName -Force -ErrorAction SilentlyContinue }
    Etapa 'Iniciando o serviço de impressão...'
    Start-Service Spooler
    if ((Get-Service Spooler).Status -eq 'Running') { Ok 'Fila limpa e serviço de impressão reiniciado.' }
    else { Erro 'O serviço de impressão não voltou. Verifique em services.msc.' }
    Escrever-Log 'Limpou a fila de impressão'
}

function Listar-Impressoras {
    Titulo 'Impressoras instaladas'
    Iniciar-Etapas 1
    Etapa 'Lendo as impressoras...'
    try { $impressoras = Get-Printer -ErrorAction Stop | Select-Object Name, PrinterStatus, PortName, Default }
    catch { Limpar-Linha; Erro "Não foi possível listar as impressoras: $($_.Exception.Message)"; return }
    Limpar-Linha
    $impressoras | Format-Table -AutoSize | Out-Host
    Escrever-Log 'Listou impressoras'
}

# ---------- Sistema ----------

function Info-Sistema {
    Titulo 'Informações do sistema'
    Iniciar-Etapas 3
    Etapa 'Lendo o Windows...'
    $so = Get-CimInstance Win32_OperatingSystem
    $pc = Get-CimInstance Win32_ComputerSystem
    $bios = Get-CimInstance Win32_BIOS
    Etapa 'Lendo o hardware...'
    $cpu = Get-CimInstance Win32_Processor | Select-Object -First 1
    $c = Get-Volume -DriveLetter $env:SystemDrive.TrimEnd(':')
    Etapa 'Lendo o usuário logado...'
    $usuario = Obter-UsuarioLogado
    Limpar-Linha
    [pscustomobject]@{
        Computador     = $env:COMPUTERNAME
        UsuarioLogado  = if ($usuario) { $usuario.Nome } else { '-' }
        Fabricante     = "$($pc.Manufacturer) $($pc.Model)"
        NumeroSerie    = $bios.SerialNumber
        Windows        = "$($so.Caption) ($($so.Version))"
        Processador    = $cpu.Name.Trim()
        Memoria        = '{0:N0} GB' -f ($pc.TotalPhysicalMemory / 1GB)
        DiscoWindows   = '{0:N0} GB livres de {1:N0} GB' -f ($c.SizeRemaining / 1GB), ($c.Size / 1GB)
        LigadoDesde    = $so.LastBootUpTime
        DiasLigado     = [math]::Round(((Get-Date) - $so.LastBootUpTime).TotalDays, 1)
    } | Format-List | Out-Host
    if ((((Get-Date) - $so.LastBootUpTime).TotalDays) -gt 7) { Aviso 'Ligado há mais de 7 dias: peça para REINICIAR (desligar e ligar não zera com a Inicialização rápida ativa).' }
    Escrever-Log 'Consultou informações do sistema'
}

function GB([double]$bytes) { '{0:N0} GB' -f ($bytes / 1GB) }

# Ficha completa da máquina: computador, processador, memória (pente a pente),
# discos, placa de vídeo, rede, monitores e bateria. Pode salvar em .txt.
function Especificacoes-Computador {
    Titulo 'Especificações completas do computador'
    $linhas = New-Object System.Collections.Generic.List[string]
    function Sec([string]$t) { $linhas.Add(''); $linhas.Add("--- $t ---") }
    function Item([string]$rotulo, $valor) { $linhas.Add(('  {0,-22} {1}' -f $rotulo, $valor)) }

    $chassi = (Get-CimInstance Win32_SystemEnclosure).ChassisTypes
    $notebook = [bool]($chassi | Where-Object { $_ -in 8, 9, 10, 11, 12, 14, 18, 21, 30, 31, 32 })
    Iniciar-Etapas $(if ($notebook) { 8 } else { 7 })
    function Passo([string]$t) { Etapa "Lendo $t..." }

    Passo 'dados do computador'
    $so = Get-CimInstance Win32_OperatingSystem
    $pc = Get-CimInstance Win32_ComputerSystem
    $bios = Get-CimInstance Win32_BIOS
    $placa = Get-CimInstance Win32_BaseBoard
    $usuario = Obter-UsuarioLogado
    $versao = (Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion' -ErrorAction SilentlyContinue).DisplayVersion

    Sec 'COMPUTADOR'
    Item 'Nome' $env:COMPUTERNAME
    Item 'Usuário logado' $(if ($usuario) { $usuario.Nome } else { '-' })
    Item 'Tipo' $(if ($notebook) { 'Notebook' } else { 'Desktop' })
    Item 'Fabricante/Modelo' "$($pc.Manufacturer) $($pc.Model)"
    Item 'Número de série' $bios.SerialNumber
    Item 'Placa-mãe' "$($placa.Manufacturer) $($placa.Product)"
    Item 'BIOS' "$($bios.SMBIOSBIOSVersion) ($('{0:dd/MM/yyyy}' -f $bios.ReleaseDate))"
    Item 'Windows' "$($so.Caption) $versao (build $($so.BuildNumber))"
    Item 'Instalado em' ('{0:dd/MM/yyyy}' -f $so.InstallDate)
    Item 'Ligado desde' ('{0:dd/MM/yyyy HH:mm}' -f $so.LastBootUpTime)

    Passo 'processador'
    Sec 'PROCESSADOR'
    foreach ($cpu in Get-CimInstance Win32_Processor) {
        Item 'Modelo' $cpu.Name.Trim()
        Item 'Núcleos / threads' "$($cpu.NumberOfCores) núcleos / $($cpu.NumberOfLogicalProcessors) threads"
        Item 'Velocidade máxima' ('{0:N2} GHz' -f ($cpu.MaxClockSpeed / 1000))
        Item 'Uso agora' "$($cpu.LoadPercentage)%"
    }

    Passo 'memória'
    Sec 'MEMÓRIA RAM'
    $pentes = @(Get-CimInstance Win32_PhysicalMemory)
    $slots = (Get-CimInstance Win32_PhysicalMemoryArray | Measure-Object MemoryDevices -Sum).Sum
    $tipos = @{ 20 = 'DDR'; 21 = 'DDR2'; 24 = 'DDR3'; 26 = 'DDR4'; 30 = 'LPDDR4'; 34 = 'DDR5'; 35 = 'LPDDR5' }
    $livre = $so.FreePhysicalMemory * 1KB
    Item 'Total' (GB $pc.TotalPhysicalMemory)
    Item 'Em uso agora' ('{0} de {1} ({2:N0}%)' -f (GB ($pc.TotalPhysicalMemory - $livre)), (GB $pc.TotalPhysicalMemory), (100 * ($pc.TotalPhysicalMemory - $livre) / $pc.TotalPhysicalMemory))
    Item 'Slots usados' $(if ($slots) { "$($pentes.Count) de $slots" } else { "$($pentes.Count)" })
    $i = 0
    foreach ($p in $pentes) {
        $i++
        $tipo = if ($tipos.ContainsKey([int]$p.SMBIOSMemoryType)) { $tipos[[int]$p.SMBIOSMemoryType] } else { 'tipo ?' }
        $velocidade = if ($p.ConfiguredClockSpeed) { $p.ConfiguredClockSpeed } else { $p.Speed }
        Item "Pente $i" ('{0} {1} {2} MHz - {3} {4} ({5})' -f (GB $p.Capacity), $tipo, $velocidade, $p.Manufacturer, "$($p.PartNumber)".Trim(), $p.DeviceLocator)
    }

    Passo 'discos'
    Sec 'ARMAZENAMENTO'
    $saudes = @{ 'Healthy' = 'boa'; 'Warning' = 'ATENÇÃO'; 'Unhealthy' = 'RUIM'; 'Unknown' = 'não informada' }
    foreach ($d in Get-PhysicalDisk -ErrorAction SilentlyContinue) {
        $saude = if ($saudes.ContainsKey("$($d.HealthStatus)")) { $saudes["$($d.HealthStatus)"] } else { "$($d.HealthStatus)" }
        Item 'Disco' ('{0} | {1} {2} | {3} | saúde: {4}' -f $d.FriendlyName, $d.MediaType, $d.BusType, (GB $d.Size), $saude)
        if ("$($d.HealthStatus)" -in 'Warning', 'Unhealthy') { $linhas.Add('  [!] Disco com problema de saúde: faça backup e avalie a troca.') }
    }
    foreach ($v in Get-Volume -ErrorAction SilentlyContinue | Where-Object { $_.DriveLetter -and $_.DriveType -eq 'Fixed' -and $_.Size -gt 0 }) {
        $pct = 100 * [double]$v.SizeRemaining / [double]$v.Size
        Item "Unidade $($v.DriveLetter):" ('{0} livres de {1} ({2:N0}% livre)' -f (GB $v.SizeRemaining), (GB $v.Size), $pct)
        if ($pct -lt 10) { $linhas.Add("  [!] Pouco espaço livre em $($v.DriveLetter): (menos de 10%).") }
    }

    Passo 'placa de vídeo'
    Sec 'PLACA DE VÍDEO'
    foreach ($g in Get-CimInstance Win32_VideoController) {
        Item 'Modelo' $g.Name
        Item 'Driver' "$($g.DriverVersion) ($('{0:dd/MM/yyyy}' -f $g.DriverDate))"
        if ($g.CurrentHorizontalResolution) { Item 'Resolução' "$($g.CurrentHorizontalResolution) x $($g.CurrentVerticalResolution)" }
    }

    Passo 'monitores'
    Sec 'MONITORES'
    try {
        $monitores = Get-CimInstance -Namespace root\wmi -ClassName WmiMonitorID -ErrorAction Stop
        foreach ($m in $monitores) {
            $nome = -join ($m.UserFriendlyName | Where-Object { $_ } | ForEach-Object { [char]$_ })
            $fab = -join ($m.ManufacturerName | Where-Object { $_ } | ForEach-Object { [char]$_ })
            Item 'Monitor' $(if ($nome) { "$fab $nome" } else { "$fab (tela integrada)" })
        }
    } catch { Item 'Monitor' 'não foi possível ler' }

    Passo 'rede'
    Sec 'REDE'
    foreach ($a in Get-NetAdapter -Physical -ErrorAction SilentlyContinue | Sort-Object Status -Descending) {
        if ($a.Status -eq 'Up') {
            $ip = (Get-NetIPAddress -InterfaceIndex $a.ifIndex -AddressFamily IPv4 -ErrorAction SilentlyContinue | Select-Object -First 1).IPAddress
            Item $a.Name ('{0} | conectado, {1} | IP {2} | MAC {3}' -f $a.InterfaceDescription, $a.LinkSpeed, $ip, $a.MacAddress)
        } else {
            Item $a.Name ('{0} | desconectado | MAC {1}' -f $a.InterfaceDescription, $a.MacAddress)
        }
    }

    if ($notebook) {
        Passo 'bateria'
        Sec 'BATERIA'
        $bat = Get-CimInstance Win32_Battery -ErrorAction SilentlyContinue | Select-Object -First 1
        if ($bat) {
            Item 'Carga atual' "$($bat.EstimatedChargeRemaining)%"
            try {
                $projeto = (Get-CimInstance -Namespace root\wmi -ClassName BatteryStaticData -ErrorAction Stop | Select-Object -First 1).DesignedCapacity
                $atual = (Get-CimInstance -Namespace root\wmi -ClassName BatteryFullChargedCapacity -ErrorAction Stop | Select-Object -First 1).FullChargedCapacity
                if ($projeto -and $atual) {
                    $saude = 100 * $atual / $projeto
                    Item 'Saúde da bateria' ('{0:N0}% da capacidade original' -f $saude)
                    if ($saude -lt 60) { $linhas.Add('  [!] Bateria bem desgastada: avaliar troca.') }
                }
            } catch { Item 'Saúde da bateria' 'não foi possível ler (o painel precisa estar como administrador)' }
        } else { Item 'Bateria' 'não encontrada' }
    }

    Limpar-Linha
    foreach ($l in $linhas) {
        if ($l -like '---*') { Write-Host $l -ForegroundColor DarkCyan } elseif ($l.StartsWith('  [!]')) { Write-Host $l -ForegroundColor Yellow } else { Write-Host $l }
    }
    Write-Host ''
    if (Confirmar 'Salvar esta ficha em arquivo .txt?') {
        $arquivo = Join-Path $PastaTI ("Ficha_{0}_{1:yyyy-MM-dd}.txt" -f $env:COMPUTERNAME, (Get-Date))
        $cab = @("FICHA DO COMPUTADOR", ("Gerada em {0:dd/MM/yyyy HH:mm}" -f (Get-Date)))
        ($cab + $linhas) | Set-Content -Path $arquivo -Encoding UTF8
        ($cab + $linhas) -join "`r`n" | Set-Clipboard -ErrorAction SilentlyContinue
        Ok "Ficha salva em $arquivo (e copiada para a área de transferência)."
        Start-Process explorer.exe -ArgumentList "/select,`"$arquivo`""
    }
    Escrever-Log 'Consultou as especificações completas do computador'
}

# Processos que costumam pesar e o que significam (nome sem .exe, minúsculo).
$ProcessosConhecidos = @{
    'msmpeng' = 'antivírus (Defender) verificando o PC'; 'mpdefendercoreservice' = 'antivírus (Defender)'
    'tiworker' = 'Windows Update instalando atualizações'; 'trustedinstaller' = 'Windows Update instalando atualizações'
    'wuauclt' = 'Windows Update'; 'usoclient' = 'Windows Update'; 'searchindexer' = 'pesquisa do Windows indexando arquivos'
    'searchprotocolhost' = 'pesquisa do Windows indexando arquivos'; 'onedrive' = 'OneDrive sincronizando arquivos'
    'ms-teams' = 'Teams'; 'teams' = 'Teams'; 'msedge' = 'navegador Edge (muitas abas?)'; 'chrome' = 'navegador Chrome (muitas abas?)'
    'firefox' = 'navegador Firefox (muitas abas?)'; 'outlook' = 'Outlook (caixa grande ou sincronizando)'
    'compattelrunner' = 'telemetria do Windows (passa sozinho)'; 'sppsvc' = 'ativação do Windows'
    'dwm' = 'desenho da tela (driver de vídeo?)'; 'system' = 'Windows/drivers (se alto por muito tempo: driver ou disco)'
    'svchost' = 'serviços do Windows'; 'wmiprvse' = 'consultas WMI (programa de gerenciamento/antivírus)'
}

# Mede CPU, memória, disco e configurações que mais deixam o PC lento e aponta as causas prováveis.
function Diagnostico-Lentidao {
    Titulo 'Diagnóstico de lentidão'
    Aviso 'Leva cerca de 15 segundos. Não abra programas durante a medição.'
    $linhas = New-Object System.Collections.Generic.List[string]
    $causas = New-Object System.Collections.Generic.List[string]
    function Resultado([bool]$problema, [string]$texto, [string]$causa) {
        $linhas.Add($(if ($problema) { "  [!]  $texto" } else { "  [OK] $texto" }))
        if ($problema -and $causa -and -not $causas.Contains($causa)) { $causas.Add($causa) }
    }
    Iniciar-Etapas 8

    # 1. Processador: média de 5 leituras + quanto cada processo usou nesse intervalo.
    Etapa 'Medindo o processador (5 s)...'
    # Primeira leitura descartada: o contador devolve a média desde a última consulta (pode ser de minutos atrás).
    $null = Get-CimInstance Win32_PerfFormattedData_PerfOS_Processor -Filter "Name='_Total'" -ErrorAction SilentlyContinue
    $null = Get-CimInstance Win32_PerfFormattedData_PerfDisk_PhysicalDisk -Filter "Name='_Total'" -ErrorAction SilentlyContinue
    $null = Get-CimInstance Win32_PerfFormattedData_Counters_ProcessorInformation -Filter "Name='_Total'" -ErrorAction SilentlyContinue
    $antes = @{}; Get-Process | ForEach-Object { if ($null -ne $_.CPU) { $antes[$_.Id] = $_.CPU } }
    $relogio = [Diagnostics.Stopwatch]::StartNew()
    $amostras = foreach ($i in 1..5) {
        (Get-CimInstance Win32_PerfFormattedData_PerfOS_Processor -Filter "Name='_Total'").PercentProcessorTime
        Start-Sleep -Seconds 1
    }
    $segundos = [math]::Max(1, $relogio.Elapsed.TotalSeconds)
    $nucleos = [Environment]::ProcessorCount
    $cpu = [math]::Round(($amostras | Measure-Object -Average).Average)
    $topCpu = @(Get-Process | Where-Object { $antes.ContainsKey($_.Id) -and $null -ne $_.CPU } | ForEach-Object {
            [pscustomobject]@{ Nome = $_.ProcessName; Uso = ($_.CPU - $antes[$_.Id]) / $segundos / $nucleos * 100 }
        } | Group-Object Nome | ForEach-Object {
            [pscustomobject]@{ Nome = $_.Name; Uso = [math]::Round(($_.Group | Measure-Object Uso -Sum).Sum) }
        } | Where-Object { $_.Nome -ne 'Idle' } | Sort-Object Uso -Descending | Select-Object -First 5)
    Resultado ($cpu -ge 80) "Processador em uso: $cpu% (média de 5 s, $nucleos núcleos)" 'Processador sobrecarregado: veja abaixo quais programas mais usam.'
    foreach ($p in $topCpu | Where-Object { $_.Uso -ge 1 }) {
        $o = $ProcessosConhecidos[$p.Nome.ToLower()]
        $linhas.Add(('         {0,3}%  {1}{2}' -f $p.Uso, $p.Nome, $(if ($o) { "  ($o)" } else { '' })))
        if ($p.Uso -ge 25) { $causas.Add("$($p.Nome) usando $($p.Uso)% do processador$(if ($o) { " - $o" })." ) }
    }

    # 2. Velocidade do processador: abaixo do normal com uso alto = calor ou limite de energia.
    Etapa 'Conferindo a velocidade do processador...'
    try {
        $perf = (Get-CimInstance Win32_PerfFormattedData_Counters_ProcessorInformation -Filter "Name='_Total'" -ErrorAction Stop).PercentProcessorPerformance
        if ($null -ne $perf) {
            Resultado ($cpu -ge 50 -and $perf -lt 60) "Velocidade do processador: $perf% da normal" 'Processador lento sob carga: provável aquecimento (limpar ventoinha/trocar pasta térmica) ou limite de energia.'
        }
    } catch {}

    # 3. Memória.
    Etapa 'Medindo a memória...'
    $os = Get-CimInstance Win32_OperatingSystem
    $totalGB = $os.TotalVisibleMemorySize / 1MB
    $usoMem = [math]::Round(100 * (1 - $os.FreePhysicalMemory / $os.TotalVisibleMemorySize))
    $topMem = (Get-Process | Sort-Object WorkingSet64 -Descending | Select-Object -First 3 | ForEach-Object { "$($_.ProcessName) ($(MB $_.WorkingSet64))" }) -join ', '
    Resultado ($usoMem -ge 85) ("Memória em uso: {0}% de {1:N1} GB  (maiores: {2})" -f $usoMem, $totalGB, $topMem) 'Memória quase cheia: feche programas/abas; se for sempre assim, aumente a memória RAM.'
    Resultado ($totalGB -lt 7.5) ("Memória instalada: {0:N1} GB" -f $totalGB) 'Pouca memória RAM (menos de 8 GB) para Windows, navegador e Teams: considere aumentar.'

    # 4. Disco: ocupação, tipo (HD/SSD), saúde e espaço livre.
    Etapa 'Medindo o disco (3 s)...'
    $ocupado = foreach ($i in 1..3) {
        100 - (Get-CimInstance Win32_PerfFormattedData_PerfDisk_PhysicalDisk -Filter "Name='_Total'").PercentIdleTime
        Start-Sleep -Seconds 1
    }
    $ocupado = [math]::Max(0, [math]::Round(($ocupado | Measure-Object -Average).Average))
    Resultado ($ocupado -ge 80) "Disco ocupado: $ocupado% do tempo" 'Disco trabalhando no limite: comum em HD mecânico, Windows Update ou antivírus verificando.'
    try {
        $letra = $env:SystemDrive.TrimEnd(':')
        $num = (Get-Partition -DriveLetter $letra -ErrorAction Stop).DiskNumber
        $fisico = Get-PhysicalDisk | Where-Object { $_.DeviceId -eq "$num" }
        if ($fisico) {
            $tipo = switch ("$($fisico.MediaType)") { 'HDD' { 'HD mecânico' } 'SSD' { 'SSD' } default { 'não informado' } }
            Resultado ("$($fisico.MediaType)" -eq 'HDD') "Disco do Windows: $tipo ($($fisico.FriendlyName))" 'Windows num HD mecânico: trocar por SSD é o que mais acelera o PC.'
            Resultado ("$($fisico.HealthStatus)" -in 'Warning', 'Unhealthy') "Saúde do disco: $($fisico.HealthStatus)" 'Disco com problema de saúde: faça backup e veja "Saúde do disco (HD/SSD)".'
        }
    } catch {}
    $vol = Get-Volume -DriveLetter $env:SystemDrive.TrimEnd(':') -ErrorAction SilentlyContinue
    if ($vol -and $vol.Size -gt 0) {
        $livrePct = [math]::Round(100 * $vol.SizeRemaining / $vol.Size)
        Resultado ($livrePct -lt 10 -or $vol.SizeRemaining -lt 15GB) ("Espaço livre no {0}: {1:N1} GB ({2}%)" -f $env:SystemDrive, ($vol.SizeRemaining / 1GB), $livrePct) "Pouco espaço no $($env:SystemDrive): use as limpezas e veja ""O que mais ocupa espaço no disco""."
    }

    # 5. Tempo ligado e reinício pendente.
    Etapa 'Conferindo reinicializações...'
    $dias = [math]::Floor(((Get-Date) - $os.LastBootUpTime).TotalDays)
    Resultado ($dias -ge 7) "Ligado há $dias dia(s) sem reiniciar" 'PC sem reiniciar há dias: reinicie (desligar com a "Inicialização rápida" ativa não zera a memória).'
    $pendente = (Test-Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\WindowsUpdate\Auto Update\RebootRequired') -or
        (Test-Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Component Based Servicing\RebootPending')
    Resultado $pendente "Reinicialização pendente de atualizações: $(if ($pendente) { 'sim' } else { 'não' })" 'Atualização esperando reinício: reinicie o PC.'

    # 6. Programas que abrem com o Windows.
    Etapa 'Contando os programas de inicialização...'
    # Listar-Inicializacao devolve a lista como um objeto só: guardar antes de filtrar.
    $inicializacao = Listar-Inicializacao (Obter-UsuarioLogado)
    $ativos = @($inicializacao | Where-Object { Item-Ativo $_ }).Count
    Resultado ($ativos -ge 10) "Programas que abrem com o Windows: $ativos" 'Muitos programas abrindo com o Windows: desative os desnecessários em "Programas que abrem com o Windows".'

    # 7. Energia: plano "Economia de energia" ou notebook na bateria.
    Etapa 'Conferindo a energia...'
    $economia = "$(powercfg /getactivescheme)" -match 'a1841308-3541-4fab-bc81-f71556f20b4a'
    Resultado $economia "Plano de energia: $(if ($economia) { 'Economia de energia' } else { 'normal' })" 'Plano de energia em "Economia": mude para "Equilibrado" ou "Alto desempenho" (powercfg.cpl).'
    $bateria = Get-CimInstance Win32_Battery -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($bateria) {
        $naBateria = $bateria.BatteryStatus -eq 1
        Resultado $naBateria "Notebook: $(if ($naBateria) { 'na bateria' } else { 'na tomada' }) ($($bateria.EstimatedChargeRemaining)%)" 'Notebook na bateria: o Windows reduz o desempenho; teste ligado na tomada.'
    }

    # 8. Arquivos temporários.
    Etapa 'Medindo os arquivos temporários...'
    $usuario = Obter-UsuarioLogado
    $temp = Tamanho-Pasta (Join-Path $env:SystemRoot 'Temp')
    if ($usuario -and $usuario.Perfil) { $temp += Tamanho-Pasta (Join-Path $usuario.Perfil 'AppData\Local\Temp') }
    Resultado ($temp -ge 2GB) "Arquivos temporários: $(MB $temp)" 'Muitos arquivos temporários: use "Limpeza de arquivos temporários".'

    Limpar-Linha
    Write-Host ''
    foreach ($l in $linhas) { Write-Host $l -ForegroundColor $(if ($l.StartsWith('  [!]')) { 'Yellow' } elseif ($l.StartsWith('  [OK]')) { 'Green' } else { 'Gray' }) }
    Write-Host ''
    if ($causas.Count) {
        Write-Host 'POSSÍVEIS CAUSAS DA LENTIDÃO' -ForegroundColor Cyan
        $n = 0; foreach ($c in $causas) { $n++; Write-Host " $n. $c" }
    } else {
        Ok 'Nada fora do normal agora. Se a lentidão vai e volta, rode de novo no momento em que estiver lento.'
    }
    Escrever-Log "Diagnóstico de lentidão: CPU $cpu%, memória $usoMem%, disco $ocupado%, $($causas.Count) causa(s)"

    Write-Host ''
    if (Confirmar 'Salvar o resultado em arquivo .txt?') {
        $arquivo = Join-Path $PastaTI ('Lentidao_{0}_{1:yyyy-MM-dd_HHmm}.txt' -f $env:COMPUTERNAME, (Get-Date))
        $texto = @('DIAGNÓSTICO DE LENTIDÃO', ('PC {0} - {1:dd/MM/yyyy HH:mm}' -f $env:COMPUTERNAME, (Get-Date)), '') + $linhas +
            @('', 'POSSÍVEIS CAUSAS') + $(if ($causas.Count) { $causas | ForEach-Object { " - $_" } } else { ' - nada fora do normal' })
        $texto | Set-Content -Path $arquivo -Encoding UTF8
        $texto -join "`r`n" | Set-Clipboard -ErrorAction SilentlyContinue
        Ok "Resultado salvo em $arquivo (e copiado para a área de transferência)."
    }
}

function Monitor-Recursos {
    Titulo 'Processos que mais usam memória'
    Iniciar-Etapas 2
    Etapa 'Lendo os processos...'
    $processos = Get-Process | Sort-Object WorkingSet64 -Descending | Select-Object -First 10 Name,
        @{n = 'Memoria'; e = { MB $_.WorkingSet64 } }
    Etapa 'Abrindo o Monitor de Recursos...'
    Start-Process resmon.exe
    Limpar-Linha
    $processos | Format-Table -AutoSize | Out-Host
    Escrever-Log 'Abriu o Monitor de Recursos'
}

# Eventos de um provedor no log; lista vazia se não houver nenhum (Get-WinEvent dá erro nesse caso).
function Buscar-Eventos([string]$log, [string[]]$provedores, [int[]]$ids, [datetime]$desde) {
    foreach ($p in $provedores) {
        # -MaxEvents: um programa travando em loop gera milhares de eventos e deixaria o relatório lento.
        try { Get-WinEvent -FilterHashtable @{ LogName = $log; ProviderName = $p; Id = $ids; StartTime = $desde } -MaxEvents 500 -ErrorAction Stop }
        catch {}
    }
}

function Eventos-Criticos {
    $dias = 7
    Titulo "Eventos críticos dos últimos $dias dias"
    $desde = (Get-Date).AddDays(-$dias)
    $buscas = @(
        @{ Tipo = 'Tela azul';                   Log = 'System';      Prov = 'Microsoft-Windows-WER-SystemErrorReporting'; Ids = 1001 },
        @{ Tipo = 'Desligou sem aviso';          Log = 'System';      Prov = 'Microsoft-Windows-Kernel-Power';             Ids = 41 },
        @{ Tipo = 'Erro de disco';               Log = 'System';      Prov = 'disk';                                       Ids = 7, 51, 153 },
        @{ Tipo = 'Erro no sistema de arquivos'; Log = 'System';      Prov = 'Ntfs', 'Microsoft-Windows-Ntfs';             Ids = 55 },
        @{ Tipo = 'Erro de hardware';            Log = 'System';      Prov = 'Microsoft-Windows-WHEA-Logger';              Ids = 1, 17, 18, 19, 47 },
        @{ Tipo = 'Programa travou';             Log = 'Application'; Prov = 'Application Error';                          Ids = 1000 },
        @{ Tipo = 'Programa não respondeu';      Log = 'Application'; Prov = 'Application Hang';                           Ids = 1002 }
    )
    Iniciar-Etapas $buscas.Count
    $achados = foreach ($b in $buscas) {
        Etapa "Procurando: $($b.Tipo)..."
        foreach ($e in (Buscar-Eventos $b.Log $b.Prov $b.Ids $desde)) {
            # Nos travamentos de programa o 1º campo é o nome do .exe; nos demais, a 1ª linha da mensagem.
            # A mensagem é lenta de montar: lida uma vez só.
            $mensagem = "$($e.Message)"
            $detalhe = if ($b.Log -eq 'Application' -and $e.Properties.Count) { "$($e.Properties[0].Value)" }
                       else { ($mensagem -split "`r?`n")[0] }
            [pscustomobject]@{ Data = $e.TimeCreated; Tipo = $b.Tipo; Detalhe = $detalhe; Mensagem = $mensagem }
        }
    }
    Limpar-Linha
    $achados = @($achados | Sort-Object Data -Descending)
    if (-not $achados.Count) {
        Ok "Nenhum evento crítico nos últimos $dias dias."
        Escrever-Log 'Eventos críticos: nenhum'
        return
    }

    Write-Host 'Resumo:'
    $achados | Group-Object Tipo | Sort-Object Count -Descending |
        ForEach-Object { Write-Host ('  {0,-28} {1}' -f $_.Name, $_.Count) }
    Write-Host ''
    Write-Host 'Mais recentes:'
    $achados | Select-Object -First 15 | ForEach-Object {
        $d = $_.Detalhe
        if ($d.Length -gt 45) { $d = $d.Substring(0, 42) + '...' }
        Write-Host ('  {0:dd/MM HH:mm}  {1,-28} {2}' -f $_.Data, $_.Tipo, $d)
    }

    $arquivo = Join-Path $PastaTI ('Eventos_{0}_{1:yyyy-MM-dd_HHmm}.txt' -f $env:COMPUTERNAME, (Get-Date))
    $achados | ForEach-Object { "[{0:dd/MM/yyyy HH:mm:ss}] {1}`r`n{2}`r`n" -f $_.Data, $_.Tipo, $_.Mensagem } |
        Out-File $arquivo -Encoding UTF8
    Write-Host ''
    Write-Host 'Leitura: tela azul ou "desligou sem aviso" repetidos = driver, memória, fonte ou bateria;'
    Write-Host 'erro de disco = rode "Saúde do disco" e faça backup; o mesmo programa travando = atualize ou reinstale.'
    Ok "Relatório completo salvo em $arquivo"
    Escrever-Log "Eventos críticos: $($achados.Count) em $dias dias ($arquivo)"
}

function Dispositivos-ComErro {
    Titulo 'Dispositivos com problema'
    Iniciar-Etapas 1
    Etapa 'Lendo os dispositivos...'
    $erros = Get-PnpDevice -PresentOnly | Where-Object { $_.Status -notin 'OK', 'Unknown' }
    Limpar-Linha
    if ($erros) {
        $erros | Group-Object Status, Class, FriendlyName | ForEach-Object {
            [pscustomobject]@{
                Status      = $_.Group[0].Status
                Tipo        = $_.Group[0].Class
                Dispositivo = $_.Group[0].FriendlyName
                Qtde        = $_.Count
            }
        } | Format-Table -AutoSize | Out-Host
        Write-Host 'Dica: "Degraded" em componentes de software (ex.: Intel XTU) costuma ser inofensivo.'
        if (-not $script:Automatico) {
            Write-Host ''
            Write-Host 'Procurar drivers novos no Windows Update?'
            if (Confirmar-Internet '5 a 30 minutos') { Atualizar-Drivers; return }
        }
    } else { Ok 'Nenhum dispositivo com erro.' }
    if (Confirmar 'Abrir o Gerenciador de Dispositivos?') { Start-Process devmgmt.msc }
    Escrever-Log 'Verificou dispositivos com erro'
}

# ---------- Drivers desconhecidos ----------
# Tabelas para "adivinhar" o aparelho pelo ID de hardware, sem internet.
# PCI\VEN_xxxx / USB\VID_xxxx = fabricante; PCI\CC_xxyy = tipo; ACPI\XXXX = componente da placa-mãe.
$FabricantesPci = @{
    '8086' = 'Intel'; '8087' = 'Intel'; '10DE' = 'NVIDIA'; '1002' = 'AMD'; '1022' = 'AMD'
    '10EC' = 'Realtek'; '0BDA' = 'Realtek'; '14E4' = 'Broadcom'; '0A5C' = 'Broadcom'
    '168C' = 'Qualcomm Atheros'; '1969' = 'Qualcomm Atheros (Killer)'; '17CB' = 'Qualcomm'; '0CF3' = 'Qualcomm Atheros'
    '14C3' = 'MediaTek'; '0E8D' = 'MediaTek'; '1B21' = 'ASMedia'; '1217' = 'O2 Micro'; '1180' = 'Ricoh'
    '144D' = 'Samsung'; '04E8' = 'Samsung'; '15B7' = 'SanDisk/WD'; '1C5C' = 'SK hynix'; '1E0F' = 'KIOXIA'
    '126F' = 'Silicon Motion'; '1179' = 'Toshiba'; '1106' = 'VIA'; '1912' = 'Renesas'; '104C' = 'Texas Instruments'
    '13D3' = 'IMC Networks/AzureWave'; '04CA' = 'Lite-On'; '0489' = 'Foxconn'; '138A' = 'Synaptics/Validity (leitor biométrico)'
    '06CB' = 'Synaptics'; '27C6' = 'Goodix (leitor biométrico)'; '1C7A' = 'EgisTec (leitor biométrico)'; '04F3' = 'ELAN'
    '046D' = 'Logitech'; '045E' = 'Microsoft'; '04F2' = 'Chicony (webcam)'; '5986' = 'Bison (webcam)'; '0C45' = 'Microdia (webcam)'
    '1BCF' = 'Sunplus (webcam)'; '174F' = 'Syntek (webcam)'; '30C9' = 'Luxvisions (webcam)'; '0408' = 'Quanta (webcam)'
    '03F0' = 'HP'; '04A9' = 'Canon'; '04B8' = 'Epson'; '04F9' = 'Brother'; '0924' = 'Xerox'; '043D' = 'Lexmark'
    '0B05' = 'ASUS'; '1043' = 'ASUS'; '17AA' = 'Lenovo'; '1028' = 'Dell'; '413C' = 'Dell'; '103C' = 'HP'; '1025' = 'Acer'
    '10B5' = 'PLX'; '1B4B' = 'Marvell'; '11AB' = 'Marvell'; '1D6B' = 'Linux Foundation'; '2109' = 'VIA Labs (hub USB)'; '05E3' = 'Genesys Logic (hub/leitor de cartão)'
}
$TiposPci = @{
    '0100' = 'controlador SCSI'; '0104' = 'controlador RAID'; '0106' = 'controlador SATA/AHCI'; '0108' = 'controlador NVMe (SSD)'
    '0200' = 'placa de rede cabeada (Ethernet)'; '0280' = 'placa de rede sem fio (Wi-Fi)'; '0300' = 'placa de vídeo'; '0302' = 'placa de vídeo 3D'
    '0380' = 'placa de vídeo'; '0401' = 'áudio'; '0403' = 'áudio HD (som)'; '0480' = 'multimídia/câmera'
    '0500' = 'controlador de memória'; '0580' = 'controlador de memória'; '0600' = 'ponte do chipset'; '0604' = 'ponte PCI do chipset'
    '0700' = 'porta serial'; '0780' = 'comunicação (Intel Management Engine / MEI)'; '0805' = 'leitor de cartão SD'
    '0880' = 'periférico do chipset'; '0C03' = 'controlador USB'; '0C05' = 'controlador SMBus do chipset'; '0C80' = 'controlador serial do chipset'
    '0D11' = 'Bluetooth'; '1180' = 'processamento de sinais (controle térmico/sensores do chipset)'; '1300' = 'instrumentação'
}
$TiposUsb = @{
    '01' = 'áudio USB'; '02' = 'modem/rede USB'; '03' = 'teclado/mouse/controle (HID)'; '06' = 'câmera/scanner'
    '07' = 'impressora'; '08' = 'pendrive/HD externo'; '09' = 'hub USB'; '0A' = 'modem/celular'; '0B' = 'leitor de smart card'
    '0E' = 'webcam'; 'E0' = 'Bluetooth/adaptador sem fio'; 'EF' = 'dispositivo composto'; 'FF' = 'específico do fabricante'
}
$ComponentesAcpi = @{
    'INT33A1' = 'Intel Power Engine Plug-in (chipset)'; 'INT3400' = 'Intel Dynamic Platform and Thermal Framework (DPTF)'
    'INT3403' = 'Intel DPTF (sensor térmico)'; 'INT33D5' = 'Intel Virtual Buttons (botões do notebook)'; 'INT33D6' = 'Intel Virtual Buttons'
    'INT3472' = 'Intel controle da câmera (IPU)'; 'INT0E0C' = 'Intel HID Event Filter (teclas de função)'; 'INT33A0' = 'Intel Smart Connect'
    'INT3F0D' = 'Intel watchdog do chipset'; 'INT34BB' = 'Intel controlador de GPIO (Serial IO)'; 'INTC1051' = 'Intel HID Event Filter (teclas de função)'
    'SMO8800' = 'Dell sensor de queda (proteção do HD)'; 'SMO8810' = 'Dell sensor de queda (proteção do HD)'
    'HPQ6001' = 'HP botão do Wi-Fi (Wireless Button)'; 'HPQ6007' = 'HP botão do Wi-Fi (Wireless Button)'; 'HPQ0004' = 'HP sensor de queda (3D DriveGuard)'
    'ATK0100' = 'ASUS ATK (teclas de atalho)'; 'ATK4001' = 'ASUS controle do teclado/ventoinha'; 'ASUS2018' = 'ASUS teclas de atalho'
    'IBM0068' = 'Lenovo teclas de atalho/energia'; 'LEN0068' = 'Lenovo teclas de atalho/energia'; 'LEN0078' = 'Lenovo controle de energia'
    'MSFT0101' = 'chip de segurança TPM'; 'PNP0C14' = 'interface WMI do fabricante (teclas/energia do notebook)'
    'ACPI000E' = 'relógio de ativação (Time and Alarm)'; 'ACPI0010' = 'processador'; 'AMDI0010' = 'AMD controlador I2C'
    'AMDI0030' = 'AMD controlador de GPIO'; 'AMDI0052' = 'AMD controle de energia'; 'NVDA0820' = 'NVIDIA controle de energia (Optimus)'
}
$PrefixosAcpi = @{
    'INT' = 'componente Intel do chipset'; 'AMDI' = 'componente AMD do chipset'; 'ELAN' = 'touchpad/tela touch ELAN'
    'SYNA' = 'touchpad Synaptics'; 'MSFT' = 'componente Microsoft'; 'HPQ' = 'componente HP'; 'DELL' = 'componente Dell'
    'LEN' = 'componente Lenovo'; 'ASUS' = 'componente ASUS'; 'ATK' = 'componente ASUS'; 'SMO' = 'sensor (acelerômetro)'
    'ALPS' = 'touchpad ALPS'; 'GXTP' = 'tela touch Goodix'; 'WCOM' = 'caneta/tela Wacom'; 'BOSC' = 'sensor Bosch (acelerômetro)'
}

# Fabricante, tipo e dica prováveis a partir dos IDs de hardware e compatíveis.
function Identificar-Dispositivo($ids) {
    $fab = $null; $tipo = $null
    foreach ($id in $ids) {
        if (-not $fab -and $id -match '(?:VEN|VID)_([0-9A-F]{4})') { $fab = $FabricantesPci[$Matches[1].ToUpper()]; if (-not $fab) { $fab = "código $($Matches[1].ToUpper())" } }
        if (-not $tipo) {
            if ($id -match '^PCI\\(?:.*[\\&])?CC_([0-9A-F]{4})') { $tipo = $TiposPci[$Matches[1].ToUpper()] }
            elseif ($id -match '^USB\\Class_([0-9A-F]{2})') { $tipo = $TiposUsb[$Matches[1].ToUpper()] }
            elseif ($id -match '^HDAUDIO\\FUNC_01') { $tipo = 'som (áudio HD)' }
            elseif ($id -match '^HDAUDIO\\FUNC_02') { $tipo = 'modem no chip de som' }
            elseif ($id -match '^INTELAUDIO\\') { $tipo = 'som Intel (Smart Sound)' }
            elseif ($id -match '^BTH') { $tipo = 'aparelho Bluetooth' }
            elseif ($id -match '^HID\\') { $tipo = 'teclado/mouse/touchpad/sensor (HID)' }
            elseif ($id -match '^(?:ACPI|\*)\\?([A-Z0-9]{4,8})') {
                $cod = $Matches[1].ToUpper()
                $tipo = $ComponentesAcpi[$cod]
                if (-not $tipo) { foreach ($p in $PrefixosAcpi.Keys) { if ($cod.StartsWith($p)) { $tipo = $PrefixosAcpi[$p]; break } } }
            }
        }
    }
    $dica = if ($tipo -match 'chipset|Management Engine|SMBus|Serial IO|GPIO|térmico|energia|botões|teclas|sensor(?! \(HID\))|WMI|TPM') {
        'Driver do chipset/utilitários do fabricante do PC (site de suporte do modelo).'
    } elseif ($tipo -match 'vídeo') { 'Driver de vídeo do fabricante (Intel/NVIDIA/AMD) ou do site do PC.' }
    elseif ($tipo -match 'rede|Wi-Fi|Bluetooth') { 'Driver de rede/Wi-Fi/Bluetooth; sem internet, baixe em outro PC e traga no pendrive.' }
    elseif ($tipo -match 'som|áudio') { 'Driver de áudio (ex.: Realtek) do site do fabricante do PC.' }
    else { 'Tente o Windows Update ou pesquise o ID de hardware.' }
    [pscustomobject]@{ Fabricante = $(if ($fab) { $fab } else { 'não identificado' }); Tipo = $(if ($tipo) { $tipo } else { 'não identificado' }); Dica = $dica }
}

function Drivers-Desconhecidos {
    Titulo 'Dispositivos sem driver (desconhecidos)'
    Iniciar-Etapas 1
    Etapa 'Procurando dispositivos sem driver...'
    # 28 = driver não instalado; 1 = não configurado; 18 = reinstalar driver; sem classe = "Dispositivo desconhecido".
    $sem = @(Get-CimInstance Win32_PnPEntity | Where-Object {
        $_.Present -ne $false -and ($_.ConfigManagerErrorCode -in 1, 18, 28 -or -not $_.PNPClass)
    })
    Limpar-Linha
    if (-not $sem.Count) {
        Ok 'Nenhum dispositivo sem driver. Tudo identificado.'
        Escrever-Log 'Drivers desconhecidos: nenhum'
        return
    }

    $linhas = @(); $lista = @(); $n = 0
    foreach ($d in $sem) {
        $n++
        $ids = @($d.HardwareID) + @($d.CompatibleID) | Where-Object { $_ }
        $p = Identificar-Dispositivo $ids
        $principal = if ($d.HardwareID) { @($d.HardwareID)[0] } else { $d.DeviceID }
        $lista += [pscustomobject]@{ Id = $principal }
        $linhas += ('{0}. {1}' -f $n, $(if ($d.Name) { $d.Name } else { 'Dispositivo desconhecido' }))
        $linhas += "   Provável:   $($p.Tipo) - $($p.Fabricante)"
        $linhas += "   ID:         $principal"
        $linhas += "   O que fazer: $($p.Dica)"
        $linhas += ''
    }
    Aviso "$($sem.Count) dispositivo(s) sem driver:"
    Write-Host ''
    $linhas | ForEach-Object { Write-Host $_ }
    Write-Host '"código XXXX" = fabricante fora da lista do painel: pesquise o ID para descobrir.'
    Escrever-Log "Drivers desconhecidos: $($sem.Count) encontrado(s)"
    if ($script:Automatico) { return }

    while ($true) {
        Write-Host ''
        Write-Host '  Número = pesquisar o ID na internet   S = salvar em .txt   W = procurar no Windows Update   Enter = voltar'
        $r = (Read-Host 'Escolha').Trim()
        if (-not $r) { return }
        if ($r -match '^\d+$' -and [int]$r -ge 1 -and [int]$r -le $lista.Count) {
            # Só o ID de hardware vai na busca (ex.: PCI\VEN_8086&DEV_A0E8), nada do PC ou do usuário.
            $id = ($lista[[int]$r - 1].Id -split '&REV_|&SUBSYS_')[0]
            Start-Process ('https://www.google.com/search?q=' + [uri]::EscapeDataString("`"$id`" driver"))
            Ok "Pesquisa aberta no navegador: $id"
        } elseif ($r -match '^[sS]$') {
            $arquivo = Join-Path $PastaTI ('DriversDesconhecidos_{0}_{1:yyyy-MM-dd}.txt' -f $env:COMPUTERNAME, (Get-Date))
            $cab = @('DISPOSITIVOS SEM DRIVER', ('PC {0} - {1:dd/MM/yyyy HH:mm}' -f $env:COMPUTERNAME, (Get-Date)), '')
            ($cab + $linhas) | Set-Content -Path $arquivo -Encoding UTF8
            ($cab + $linhas) -join "`r`n" | Set-Clipboard -ErrorAction SilentlyContinue
            Ok "Lista salva em $arquivo (e copiada para a área de transferência)."
        } elseif ($r -match '^[wW]$') { if (Confirmar-Internet '5 a 30 minutos') { Atualizar-Drivers }; return }
        else { Aviso 'Opção inválida.' }
    }
}

function Atualizar-Drivers {
    Titulo 'Atualizar drivers pelo Windows Update'
    Iniciar-Etapas 1
    Etapa 'Procurando drivers no Windows Update...'
    $wu = Get-Service wuauserv -ErrorAction SilentlyContinue
    if (-not $wu -or $wu.StartType -eq 'Disabled') { Limpar-Linha; Erro 'O serviço do Windows Update está desativado neste PC.'; return }
    $politica = Get-ItemProperty 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate' -ErrorAction SilentlyContinue
    $sessao = New-Object -ComObject Microsoft.Update.Session
    $busca = $sessao.CreateUpdateSearcher()
    try { $resultado = $busca.Search("IsInstalled=0 and Type='Driver' and IsHidden=0") }
    catch { Erro "Não foi possível consultar o Windows Update: $($_.Exception.Message)"; return }
    if ($resultado.Updates.Count -eq 0) {
        if ($politica.ExcludeWUDriversInQualityUpdate -eq 1) { Aviso 'Uma política da empresa (GPO/Intune) bloqueia drivers pelo Windows Update: a busca sempre vem vazia.' }
        else { Ok 'Nenhum driver novo disponível. Todos os drivers estão em dia pelo Windows Update.' }
        Escrever-Log 'Drivers: nenhum disponível'
        return
    }
    Limpar-Linha
    $i = 0
    foreach ($u in $resultado.Updates) {
        $i++
        $data = if ($u.DriverVerDate) { '{0:dd/MM/yyyy}' -f $u.DriverVerDate } else { '-' }
        Write-Host (' {0,2}. {1}  [{2}, {3}]' -f $i, $u.Title, $u.DriverClass, $data)
    }
    Write-Host ''
    if (-not (Confirmar "Instalar os $i driver(s)?")) { return }
    $lista = New-Object -ComObject Microsoft.Update.UpdateColl
    foreach ($u in $resultado.Updates) {
        if (-not $u.EulaAccepted) { $u.AcceptEula() }
        [void]$lista.Add($u)
    }
    Iniciar-Etapas 2
    Etapa "Baixando $i driver(s)..."
    try {
        $baixar = $sessao.CreateUpdateDownloader(); $baixar.Updates = $lista; [void]$baixar.Download()
        Etapa "Instalando $i driver(s)..."
        $instalar = $sessao.CreateUpdateInstaller(); $instalar.Updates = $lista
        $fim = $instalar.Install()
    } catch {
        Erro "O Windows Update falhou: $($_.Exception.Message)"
        Escrever-Log "Drivers: falha no Windows Update ($($_.Exception.Message))"
        return
    }
    Limpar-Linha
    $codigos = @{ 2 = 'instalado'; 3 = 'instalado com avisos'; 4 = 'falhou'; 5 = 'cancelado' }
    for ($n = 0; $n -lt $lista.Count; $n++) {
        $r = $fim.GetUpdateResult($n).ResultCode
        $texto = if ($codigos.ContainsKey([int]$r)) { $codigos[[int]$r] } else { "código $r" }
        Write-Host (' - {0}: {1}' -f $lista.Item($n).Title, $texto)
    }
    if ($fim.RebootRequired) { Aviso 'Reinicie o computador para concluir.' }
    Ok 'Atualização de drivers concluída.'
    Escrever-Log "Drivers: $i atualização(ões) instaladas (resultado $($fim.ResultCode))"
}

# Pendrives, HDs externos e outras partições (tudo menos o disco do Windows, que some na formatação).
function Listar-UnidadesExternas {
    @(Get-CimInstance Win32_LogicalDisk -Filter 'DriveType=2 OR DriveType=3' |
        Where-Object { $_.DeviceID -ne $env:SystemDrive })
}

# Pergunta onde salvar um backup: neste PC, num pendrive/HD da lista ou numa pasta escolhida na janela.
# Devolve a pasta-base (o backup cria a própria subpasta dentro dela) ou $null se cancelar.
function Escolher-DestinoBackup([string]$oque) {
    $unidades = Listar-UnidadesExternas
    Aviso "Backup salvo em $env:SystemDrive é apagado se o Windows for formatado. Antes de formatar, salve num pendrive ou HD externo."
    if (-not $unidades.Count) { Aviso 'Nenhum pendrive/HD externo conectado.' }
    Write-Host ''
    Write-Host '  0. Neste PC' ("($PastaTI)")
    $i = 0
    foreach ($u in $unidades) {
        $i++
        $tipo = if ($u.DriveType -eq 2) { 'removível' } else { 'disco' }
        Write-Host ('  {0}. {1} {2}  ({3}, {4} livres)' -f $i, $u.DeviceID, $u.VolumeName, $tipo, (MB $u.FreeSpace))
    }
    Write-Host '  P. Escolher outra pasta (abre a janela do Windows)'
    $r = (Read-Host 'Onde salvar? (Enter cancela)').Trim()
    if (-not $r) { return $null }
    if ($r -eq '0') { return $PastaTI }
    if ($r -match '^\d+$' -and [int]$r -ge 1 -and [int]$r -le $unidades.Count) {
        return Join-Path ($unidades[[int]$r - 1].DeviceID + '\') 'PainelTI'
    }
    if ($r -match '^[pP]$') {
        $base = Escolher-Pasta "Escolha onde salvar o backup $oque (uma subpasta será criada dentro dela)" $true
        if (-not $base) { Aviso 'Nenhuma pasta escolhida.'; return $null }
        if ($base.StartsWith($env:SystemDrive, [StringComparison]::OrdinalIgnoreCase)) {
            Aviso "Pasta no $env:SystemDrive: será apagada se o Windows for formatado."
        }
        return $base
    }
    Aviso 'Opção inválida.'
    return $null
}

function Backup-Drivers {
    Titulo 'Backup dos drivers instalados'
    $base = Escolher-DestinoBackup 'dos drivers'
    if (-not $base) { return }

    $destino = Join-Path $base ("Drivers_{0}_{1:yyyy-MM-dd}" -f $env:COMPUTERNAME, (Get-Date))
    New-Item -ItemType Directory -Path $destino -Force | Out-Null
    Iniciar-Etapas 1
    Etapa 'Copiando os drivers (pode levar alguns minutos)...'
    try { Export-WindowsDriver -Online -Destination $destino -ErrorAction Stop | Out-Null }
    catch { Erro "Falha no backup: $($_.Exception.Message)"; return }
    $total = @(Get-ChildItem -LiteralPath $destino -Filter *.inf -Recurse -File -ErrorAction SilentlyContinue).Count
    Ok "$total driver(s) salvos em $destino"
    Registrar-Backup $destino
    Write-Host 'Para colocar de volta depois de formatar: opção "Restaurar drivers de um backup".'
    Escrever-Log "Backup de $total drivers em $destino"
}

# Índice de backups de cada disco: X:\PainelTI\backups.txt, com o caminho SEM a letra da unidade
# (ex.: \Backups\Clientes\Drivers_PC_2026-12-17), porque a letra do pendrive pode mudar depois de formatar.
function Registrar-Backup([string]$pasta) {
    $raiz = [IO.Path]::GetPathRoot($pasta)
    if ($raiz -notmatch '^[A-Za-z]:\\$') { return }   # pasta de rede: não dá para achar depois pela letra
    $indice = Join-Path $raiz 'PainelTI\backups.txt'
    $pai = (Split-Path $pasta).TrimEnd('\')
    $jaProcurados = $PastaTI, (Split-Path $indice), $raiz.TrimEnd('\')
    if ($jaProcurados -contains $pai) { return }        # a busca normal já olha nesses lugares
    try {
        New-Item -ItemType Directory -Path (Split-Path $indice) -Force | Out-Null
        # UTF-8 sem BOM: o Add-Content do PS 5.1 pode inserir BOM no meio do arquivo.
        [IO.File]::AppendAllText($indice, $pasta.Substring(2) + "`r`n", (New-Object Text.UTF8Encoding $false))
    } catch { Aviso "Não foi possível registrar o backup em $indice; na restauração, use P para achar a pasta." }
}

# Backups (pastas que começam com $prefixo, ex.: Drivers_ ou Dados_) em C:\ProgramData\PainelTI,
# em X:\PainelTI e na raiz de cada disco/pendrive, mais as pastas listadas no índice (backups.txt) de cada disco.
function Procurar-Backups([string]$prefixo) {
    $raizes = @($PastaTI)
    $registrados = @()
    foreach ($d in Get-CimInstance Win32_LogicalDisk -Filter 'DriveType=2 OR DriveType=3') {
        $raizes += (Join-Path ($d.DeviceID + '\') 'PainelTI'), ($d.DeviceID + '\')
        $indice = Join-Path ($d.DeviceID + '\') 'PainelTI\backups.txt'
        if (Test-Path -LiteralPath $indice) {
            foreach ($linha in Get-Content -LiteralPath $indice -Encoding UTF8 -ErrorAction SilentlyContinue) {
                $rel = $linha.Trim([char]0xFEFF, ' ', "`t")
                $caminho = $d.DeviceID + $rel
                if ($rel -and (Split-Path $caminho -Leaf) -like "$prefixo*" -and (Test-Path -LiteralPath $caminho -PathType Container)) {
                    $registrados += Get-Item -LiteralPath $caminho
                }
            }
        }
    }
    $achados = $raizes | Where-Object { Test-Path -LiteralPath $_ } | ForEach-Object {
        Get-ChildItem -LiteralPath $_ -Directory -Filter "$prefixo*" -ErrorAction SilentlyContinue
    }
    @($achados) + $registrados | Where-Object { $_ } |
        Sort-Object FullName -Unique | Sort-Object LastWriteTime -Descending
}

# Abre a janela "Procurar Pasta" do Windows. Devolve o caminho escolhido ou $null se cancelar.
# A janela-dona fica "sempre no topo" para o diálogo não abrir escondido atrás do console.
function Escolher-Pasta([string]$descricao, [bool]$novaPasta = $false) {
    Add-Type -AssemblyName System.Windows.Forms
    $dono = New-Object System.Windows.Forms.Form -Property @{ TopMost = $true; ShowInTaskbar = $false }
    $janela = New-Object System.Windows.Forms.FolderBrowserDialog
    $janela.Description = $descricao
    $janela.ShowNewFolderButton = $novaPasta
    try {
        if ($janela.ShowDialog($dono) -eq [System.Windows.Forms.DialogResult]::OK) { return $janela.SelectedPath }
        return $null
    } finally { $janela.Dispose(); $dono.Dispose() }
}

# Lista os backups encontrados ($prefixo = Drivers_ ou Dados_) e deixa escolher por número, pela janela (P)
# ou digitando o caminho. Uma pasta "de cima" (ex.: E:\Backups) é varrida até 3 níveis abaixo.
# Devolve o caminho do backup ou $null se cancelar.
function Escolher-Backup([string]$prefixo) {
    Iniciar-Etapas 1
    Etapa 'Procurando backups nos discos e pendrives...'
    $backups = @(Procurar-Backups $prefixo)
    Limpar-Linha
    if ($backups.Count) {
        $i = 0
        foreach ($b in $backups) { $i++; Write-Host ('  {0}. {1}  ({2:dd/MM/yyyy})' -f $i, $b.FullName, $b.LastWriteTime) }
    } else {
        Aviso 'Nenhum backup encontrado. Conecte o pendrive/HD do backup, procure a pasta ou digite o caminho.'
    }
    Write-Host '  P. Procurar a pasta (abre a janela do Windows)'
    $r = (Read-Host 'Número do backup, P ou caminho da pasta (Enter cancela)').Trim().Trim('"')
    if (-not $r) { return $null }
    if ($r -match '^[pP]$') {
        $origem = Escolher-Pasta "Escolha a pasta do backup ($prefixo...) ou a pasta onde ele está guardado"
        if (-not $origem) { Aviso 'Nenhuma pasta escolhida.'; return $null }
    } elseif ($r -match '^\d+$' -and [int]$r -ge 1 -and [int]$r -le $backups.Count) { $origem = $backups[[int]$r - 1].FullName }
    else { $origem = $r }
    if (-not (Test-Path -LiteralPath $origem -PathType Container)) { Erro "Pasta não encontrada: $origem"; return $null }

    if ((Split-Path $origem -Leaf) -notlike "$prefixo*") {
        Iniciar-Etapas 1
        Etapa "Procurando backups em $origem..."
        $dentro = @(Get-ChildItem -LiteralPath $origem -Directory -Filter "$prefixo*" -Recurse -Depth 3 -ErrorAction SilentlyContinue |
            Sort-Object LastWriteTime -Descending)
        Limpar-Linha
        if ($dentro.Count -eq 1) {
            $origem = $dentro[0].FullName
            Ok "Backup encontrado: $origem"
        } elseif ($dentro.Count -gt 1) {
            $i = 0
            foreach ($b in $dentro) { $i++; Write-Host ('  {0}. {1}  ({2:dd/MM/yyyy})' -f $i, $b.FullName, $b.LastWriteTime) }
            $r = (Read-Host 'Número do backup (Enter cancela)').Trim()
            if (-not ($r -match '^\d+$' -and [int]$r -ge 1 -and [int]$r -le $dentro.Count)) { return $null }
            $origem = $dentro[[int]$r - 1].FullName
        }
        # Nenhuma pasta com o prefixo dentro: usa a própria pasta (backup renomeado ou feito por outra ferramenta).
    }
    return $origem
}

function Restaurar-Drivers {
    Titulo 'Restaurar drivers de um backup'
    $origem = Escolher-Backup 'Drivers_'
    if (-not $origem) { return }
    # Raiz de disco (ex.: E:\) pegaria todo .inf do disco, inclusive de outras instalações do Windows.
    if ($origem.TrimEnd('\') -match '^[A-Za-z]:$') { Erro 'Escolha a pasta do backup (Drivers_...), não a raiz do disco.'; return }

    $infs = @(Get-ChildItem -LiteralPath $origem -Filter *.inf -Recurse -File -ErrorAction SilentlyContinue)
    if (-not $infs.Count) { Erro "Nenhum driver (.inf) em $origem"; return }
    if ((Split-Path $origem -Leaf) -match '^Drivers_(.+)_\d{4}-\d{2}-\d{2}$' -and $Matches[1] -ne $env:COMPUTERNAME) {
        Aviso "Backup feito no PC $($Matches[1]). Só restaure se for o mesmo modelo de computador."
    }
    Write-Host "$($infs.Count) driver(s) em $origem"
    Write-Host 'O Windows instala só os que servem para aparelhos deste PC; os demais ficam guardados para uso futuro.'
    if (-not (Confirmar 'Instalar os drivers do backup?')) { return }

    # Um pnputil por .inf: dá para mostrar o progresso e contar o resultado de cada driver.
    # 0 = instalado; 3010 = instalado, precisa reiniciar; 259 = já em dia ou sem aparelho correspondente.
    $instalados = 0; $semUso = 0; $falhas = @(); $reiniciar = $false; $n = 0
    foreach ($inf in $infs) {
        $n++
        Barra-Progresso $n $infs.Count "Instalando $($inf.Name)..."
        & pnputil.exe /add-driver $inf.FullName /install | Out-Null
        switch ($LASTEXITCODE) {
            0       { $instalados++ }
            3010    { $instalados++; $reiniciar = $true }
            259     { $semUso++ }
            default { $falhas += "$($inf.Directory.Name) (código $LASTEXITCODE)" }
        }
    }
    Limpar-Linha
    Ok "$instalados driver(s) instalados/adicionados."
    if ($semUso) { Write-Host "$semUso já estavam em dia ou não têm aparelho neste PC." }
    if ($falhas.Count) { Aviso "$($falhas.Count) não instalados:"; $falhas | ForEach-Object { Write-Host "  - $_" } }
    if ($reiniciar) { Aviso 'Reinicie o computador para concluir.' }
    Write-Host 'Confira depois na opção "Dispositivos com erro".'
    Escrever-Log "Restaurou drivers de $origem ($instalados instalados, $semUso sem uso, $($falhas.Count) falhas)"
}

function Atualizacoes-Windows {
    Titulo 'Windows Update'
    Start-Process 'ms-settings:windowsupdate'
    try { Start-Process UsoClient.exe -ArgumentList 'StartScan' -WindowStyle Hidden } catch {}
    Ok 'Procura de atualizações iniciada; a tela do Windows Update foi aberta.'
    Escrever-Log 'Iniciou o Windows Update'
}

# ---------- Dados do usuário (backup e restauração) ----------

# Pastas pessoais: nome no backup, valor em "User Shell Folders" e pasta padrão dentro do perfil.
# O Windows guarda o caminho real no registro, inclusive quando o OneDrive move a pasta para a nuvem.
$PastasUsuario = @(
    @{ Nome = 'Área de Trabalho'; Valor = 'Desktop';                                 Padrao = 'Desktop' },
    @{ Nome = 'Documentos';       Valor = 'Personal';                                Padrao = 'Documents' },
    @{ Nome = 'Downloads';        Valor = '{374DE290-123F-4565-9164-39C4925E467B}';  Padrao = 'Downloads' },
    @{ Nome = 'Imagens';          Valor = 'My Pictures';                             Padrao = 'Pictures' },
    @{ Nome = 'Vídeos';           Valor = 'My Video';                                Padrao = 'Videos' },
    @{ Nome = 'Músicas';          Valor = 'My Music';                                Padrao = 'Music' }
)
# Navegadores: só o arquivo de favoritos (Bookmarks). Senhas e cookies NÃO são copiados.
$Navegadores = @(
    @{ Nome = 'Edge';   Pasta = 'Microsoft\Edge\User Data';  Processo = 'msedge' },
    @{ Nome = 'Chrome'; Pasta = 'Google\Chrome\User Data';   Processo = 'chrome' }
)
$PrintBrm = Join-Path $env:SystemRoot 'System32\spool\tools\PrintBrm.exe'

# Lista os perfis de usuário do PC e deixa escolher (Enter = usuário logado).
function Escolher-Usuario {
    $logado = Obter-UsuarioLogado
    $perfis = @(Get-CimInstance Win32_UserProfile | Where-Object { -not $_.Special -and $_.LocalPath -like "$env:SystemDrive\Users\*" } |
        Sort-Object LastUseTime -Descending | ForEach-Object {
            # Dentro do catch, $_ vira o erro: guarda o perfil antes.
            $perfil = $_
            $nome = try { (New-Object Security.Principal.SecurityIdentifier $perfil.SID).Translate([Security.Principal.NTAccount]).Value } catch { Split-Path $perfil.LocalPath -Leaf }
            [pscustomobject]@{ Nome = $nome; Sid = $perfil.SID; Perfil = $perfil.LocalPath }
        })
    if (-not $perfis.Count) { Erro 'Nenhum perfil de usuário encontrado neste PC.'; return $null }
    $i = 0
    foreach ($p in $perfis) {
        $i++
        $marca = if ($logado -and $p.Sid -eq $logado.Sid) { '  <- logado agora' } else { '' }
        Write-Host ('  {0}. {1}  ({2}){3}' -f $i, $p.Nome, $p.Perfil, $marca)
    }
    $padrao = if ($logado -and $logado.Sid) { $logado.Nome } else { $null }
    $pergunta = if ($padrao) { "Número do usuário (Enter = $padrao)" } else { 'Número do usuário (Enter cancela)' }
    $r = (Read-Host $pergunta).Trim()
    if (-not $r) { if ($padrao) { return ($perfis | Where-Object Sid -eq $logado.Sid | Select-Object -First 1) } else { return $null } }
    if ($r -match '^\d+$' -and [int]$r -ge 1 -and [int]$r -le $perfis.Count) { return $perfis[[int]$r - 1] }
    Aviso 'Opção inválida.'
    return $null
}

# Caminho real de uma pasta pessoal do usuário (lê o registro dele se estiver carregado; senão, a pasta padrão).
function Pasta-DoUsuario($usuario, $pasta) {
    $caminho = $null
    $chave = "Registry::HKEY_USERS\$($usuario.Sid)\Software\Microsoft\Windows\CurrentVersion\Explorer\User Shell Folders"
    if ($usuario.Sid -and (Test-Path -LiteralPath $chave)) { $caminho = (Get-ItemProperty $chave -ErrorAction SilentlyContinue).($pasta.Valor) }
    if (-not $caminho) { return Join-Path $usuario.Perfil $pasta.Padrao }
    $caminho = $caminho -replace '%USERPROFILE%', $usuario.Perfil
    [Environment]::ExpandEnvironmentVariables($caminho)
}

# Pastas de perfil do navegador (Default, Profile 1...) que têm favoritos.
function Perfis-Navegador([string]$userData) {
    if (-not (Test-Path -LiteralPath $userData)) { return @() }
    @(Get-ChildItem -LiteralPath $userData -Directory -ErrorAction SilentlyContinue |
        Where-Object { ($_.Name -eq 'Default' -or $_.Name -like 'Profile *') -and (Test-Path -LiteralPath (Join-Path $_.FullName 'Bookmarks')) })
}

# Copia uma pasta com o robocopy. /XO = não sobrescreve arquivo mais novo no destino (usado na restauração).
# Devolve $true se copiou (códigos do robocopy abaixo de 8 = sucesso).
function Copiar-Pasta([string]$origem, [string]$destino, [string]$log, [switch]$ManterMaisNovos) {
    $parametros = @($origem, $destino, '/E', '/R:1', '/W:1', '/XJ', '/NP', '/NFL', '/NDL', "/LOG+:$log")
    if ($ManterMaisNovos) { $parametros += '/XO' }
    & robocopy.exe @parametros | Out-Null
    return ($LASTEXITCODE -lt 8)
}

# Programas instalados (para saber o que reinstalar depois de formatar).
function Listar-ProgramasInstalados($usuario) {
    $chaves = @('HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*',
                'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*')
    if ($usuario.Sid) { $chaves += "Registry::HKEY_USERS\$($usuario.Sid)\Software\Microsoft\Windows\CurrentVersion\Uninstall\*" }
    Get-ItemProperty $chaves -ErrorAction SilentlyContinue |
        Where-Object { $_.DisplayName -and $_.SystemComponent -ne 1 -and -not $_.ParentKeyName } |
        Sort-Object DisplayName -Unique |
        ForEach-Object { '{0}  {1}  ({2})' -f $_.DisplayName, $_.DisplayVersion, $_.Publisher }
}

function Backup-DadosUsuario {
    Titulo 'Backup dos dados do usuário'
    Write-Host 'De qual usuário?'
    $usuario = Escolher-Usuario
    if (-not $usuario) { return }

    # O que será copiado.
    Iniciar-Etapas ($PastasUsuario.Count + 2)
    $itens = New-Object System.Collections.Generic.List[object]
    $naNuvem = @()
    foreach ($p in $PastasUsuario) {
        Etapa "Medindo $($p.Nome)..."
        $caminho = Pasta-DoUsuario $usuario $p
        if (-not (Test-Path -LiteralPath $caminho)) { Aviso "$($p.Nome): pasta não encontrada ($caminho)"; continue }
        if ($caminho -match '\\OneDrive') { $naNuvem += [pscustomobject]@{ Nome = $p.Nome; Origem = $caminho }; continue }
        $itens.Add([pscustomobject]@{ Tipo = 'Pasta'; Nome = $p.Nome; Origem = $caminho; Tamanho = (Tamanho-Pasta $caminho) })
    }
    Etapa 'Procurando favoritos dos navegadores...'
    # @(...) em volta: sem nenhum perfil, fica lista vazia (e não um item nulo).
    $favoritos = @(foreach ($n in $Navegadores) {
        foreach ($perfil in Perfis-Navegador (Join-Path $usuario.Perfil "AppData\Local\$($n.Pasta)")) {
            [pscustomobject]@{ Navegador = $n.Nome; Perfil = $perfil.Name; Arquivo = (Join-Path $perfil.FullName 'Bookmarks') }
        }
    })
    Etapa 'Procurando assinaturas do Outlook...'
    $assinaturas = Join-Path $usuario.Perfil 'AppData\Roaming\Microsoft\Signatures'
    $temAssinaturas = Test-Path -LiteralPath $assinaturas
    Limpar-Linha

    Write-Host ''
    Write-Host "Usuário: $($usuario.Nome)"
    foreach ($i in $itens) { Write-Host ('  {0,-18} {1,10}   {2}' -f $i.Nome, (MB $i.Tamanho), $i.Origem) }
    foreach ($i in $naNuvem) { Write-Host ('  {0,-18} {1,10}   {2}' -f $i.Nome, 'OneDrive', $i.Origem) -ForegroundColor DarkGray }
    Write-Host ('  {0,-18} {1}' -f 'Favoritos', $(if ($favoritos.Count) { ($favoritos | ForEach-Object { "$($_.Navegador) ($($_.Perfil))" }) -join ', ' } else { 'nenhum' }))
    Write-Host ('  {0,-18} {1}' -f 'Assinaturas', $(if ($temAssinaturas) { 'Outlook clássico' } else { 'nenhuma' }))
    Write-Host '  Também vão: lista de programas instalados; opcionalmente redes Wi-Fi e impressoras.'

    if ($naNuvem.Count) {
        Write-Host ''
        Aviso "$($naNuvem.Count) pasta(s) estão no OneDrive e já ficam salvas na nuvem."
        if (Confirmar 'Copiar mesmo assim? (baixa da nuvem os arquivos que estiverem só online)') {
            foreach ($i in $naNuvem) { $itens.Add([pscustomobject]@{ Tipo = 'Pasta'; Nome = $i.Nome; Origem = $i.Origem; Tamanho = (Tamanho-Pasta $i.Origem) }) }
        }
    }
    Write-Host ''
    $wifi = (Get-Service WlanSvc -ErrorAction SilentlyContinue) -and
        (Confirmar 'Incluir as redes Wi-Fi salvas? (as senhas ficam em texto no backup: guarde o pendrive com cuidado)')
    $impressoras = (Test-Path -LiteralPath $PrintBrm) -and (Confirmar 'Incluir as impressoras instaladas (com drivers)?')

    $total = ($itens | Measure-Object Tamanho -Sum).Sum
    Write-Host ''
    Write-Host ("Total aproximado: {0}" -f (MB $total))
    $base = Escolher-DestinoBackup 'dos dados do usuário'
    if (-not $base) { return }
    $raiz = [IO.Path]::GetPathRoot($base)
    $livre = try { (Get-PSDrive ($raiz.Substring(0, 1)) -ErrorAction Stop).Free } catch { $null }
    if ($livre -and $livre -lt $total * 1.05) { Erro ("Espaço insuficiente em {0}: {1} livres para {2}." -f $raiz, (MB $livre), (MB $total)); return }

    $nomeUsuario = Split-Path $usuario.Perfil -Leaf
    $destino = Join-Path $base ("Dados_{0}_{1}_{2:yyyy-MM-dd}" -f $nomeUsuario, $env:COMPUTERNAME, (Get-Date))
    # O backup não pode ficar dentro de uma pasta que está sendo copiada (o robocopy copiaria o próprio backup).
    $dentro = $itens | Where-Object { $destino.StartsWith($_.Origem.TrimEnd('\') + '\', [StringComparison]::OrdinalIgnoreCase) } | Select-Object -First 1
    if ($dentro) { Erro "O destino fica dentro de $($dentro.Nome) ($($dentro.Origem)). Escolha outra pasta."; return }
    New-Item -ItemType Directory -Path $destino -Force | Out-Null
    $log = Join-Path $destino 'copia.log'
    $falhas = @()

    Iniciar-Etapas ($itens.Count + 5)
    foreach ($i in $itens) {
        Etapa "Copiando $($i.Nome) ($(MB $i.Tamanho))..."
        if (-not (Copiar-Pasta $i.Origem (Join-Path $destino "Pastas\$($i.Nome)") $log)) { $falhas += $i.Nome }
    }
    Etapa 'Copiando favoritos e assinaturas...'
    $favoritosOk = @()
    foreach ($f in $favoritos) {
        $pasta = Join-Path $destino "Navegadores\$($f.Navegador)\$($f.Perfil)"
        New-Item -ItemType Directory -Path $pasta -Force | Out-Null
        try { Copy-Item -LiteralPath $f.Arquivo -Destination $pasta -Force -ErrorAction Stop; $favoritosOk += $f }
        catch { $falhas += "Favoritos $($f.Navegador)\$($f.Perfil)" }
    }
    if ($temAssinaturas -and -not (Copiar-Pasta $assinaturas (Join-Path $destino 'Assinaturas') $log)) { $falhas += 'Assinaturas' }
    Etapa 'Salvando a lista de programas instalados...'
    Listar-ProgramasInstalados $usuario | Set-Content (Join-Path $destino 'Programas instalados.txt') -Encoding UTF8
    Etapa 'Exportando redes Wi-Fi...'
    if ($wifi) {
        $pastaWifi = Join-Path $destino 'WiFi'
        New-Item -ItemType Directory -Path $pastaWifi -Force | Out-Null
        # Start-Process com a linha pronta: o netsh precisa de folder="..." com as aspas literais.
        Start-Process netsh.exe -ArgumentList "wlan export profile key=clear folder=`"$pastaWifi`"" -Wait -WindowStyle Hidden
        $wifi = @(Get-ChildItem -LiteralPath $pastaWifi -Filter *.xml -ErrorAction SilentlyContinue).Count -gt 0
    }
    Etapa 'Exportando impressoras (pode demorar)...'
    if ($impressoras) {
        # O PrintBrm não sobrescreve: um backup repetido no mesmo dia falharia.
        $arqImp = Join-Path $destino 'Impressoras.printerExport'
        Remove-Item -LiteralPath $arqImp -Force -ErrorAction SilentlyContinue
        & $PrintBrm -b -f $arqImp | Out-Null
        if ($LASTEXITCODE -ne 0) { $falhas += 'Impressoras'; $impressoras = $false }
    }
    Etapa 'Gravando o resumo do backup...'
    [pscustomobject]@{
        Versao       = $VersaoPainel
        Usuario      = $usuario.Nome
        PC           = $env:COMPUTERNAME
        Data         = (Get-Date).ToString('yyyy-MM-dd HH:mm')
        Pastas       = @($itens | Where-Object { $falhas -notcontains $_.Nome } | ForEach-Object Nome)
        Favoritos    = @($favoritosOk | ForEach-Object { "$($_.Navegador)\$($_.Perfil)" })
        Assinaturas  = [bool]($temAssinaturas -and $falhas -notcontains 'Assinaturas')
        WiFi         = [bool]$wifi
        Impressoras  = [bool]$impressoras
    } | ConvertTo-Json | Set-Content (Join-Path $destino 'backup.json') -Encoding UTF8
    Limpar-Linha

    Registrar-Backup $destino
    if ($falhas.Count) { Aviso "Com problema: $($falhas -join ', '). Detalhes em $log" }
    Ok "Backup salvo em $destino"
    Write-Host 'Para colocar de volta: opção "Restaurar dados do usuário".'
    Escrever-Log "Backup dos dados de $($usuario.Nome) em $destino ($(MB $total); falhas: $($falhas.Count))"
}

function Restaurar-DadosUsuario {
    Titulo 'Restaurar dados do usuário'
    $origem = Escolher-Backup 'Dados_'
    if (-not $origem) { return }
    $resumo = Join-Path $origem 'backup.json'
    if (-not (Test-Path -LiteralPath $resumo)) { Erro "Não é um backup de dados do painel (falta backup.json em $origem)."; return }
    $b = Get-Content -LiteralPath $resumo -Raw -Encoding UTF8 | ConvertFrom-Json
    Write-Host ''
    Write-Host "Backup de $($b.Usuario), PC $($b.PC), feito em $($b.Data)"
    Write-Host "  Pastas: $(@($b.Pastas) -join ', ')"
    if (@($b.Favoritos).Count) { Write-Host "  Favoritos: $(@($b.Favoritos) -join ', ')" }
    if ($b.Assinaturas) { Write-Host '  Assinaturas do Outlook' }
    if ($b.WiFi) { Write-Host '  Redes Wi-Fi' }
    if ($b.Impressoras) { Write-Host '  Impressoras' }

    Write-Host ''
    Write-Host 'Para qual usuário? (ele precisa ter entrado no PC pelo menos uma vez)'
    $usuario = Escolher-Usuario
    if (-not $usuario) { return }
    $logado = Obter-UsuarioLogado
    if (-not ($logado -and $logado.Sid -eq $usuario.Sid)) {
        Aviso 'Esse usuário não está logado: as pastas vão para os locais padrão do perfil (sem redirecionamento do OneDrive).'
    }
    Write-Host 'Nada é apagado: arquivos que já existem no PC e são mais novos que os do backup são mantidos.'
    if (-not (Confirmar "Restaurar para $($usuario.Nome)?")) { return }

    $log = Join-Path $PastaTI ('RestauracaoDados_{0:yyyy-MM-dd_HHmm}.log' -f (Get-Date))
    $falhas = @(); $feitos = @()
    $pastas = @($b.Pastas)
    Iniciar-Etapas ($pastas.Count + 1)
    foreach ($nome in $pastas) {
        Etapa "Restaurando $nome..."
        $def = $PastasUsuario | Where-Object { $_.Nome -eq $nome } | Select-Object -First 1
        $de = Join-Path $origem "Pastas\$nome"
        if (-not $def -or -not (Test-Path -LiteralPath $de)) { $falhas += $nome; continue }
        if (Copiar-Pasta $de (Pasta-DoUsuario $usuario $def) $log -ManterMaisNovos) { $feitos += $nome } else { $falhas += $nome }
    }
    Etapa 'Restaurando assinaturas do Outlook...'
    $deAssin = Join-Path $origem 'Assinaturas'
    if ($b.Assinaturas -and (Test-Path -LiteralPath $deAssin)) {
        if (Copiar-Pasta $deAssin (Join-Path $usuario.Perfil 'AppData\Roaming\Microsoft\Signatures') $log -ManterMaisNovos) { $feitos += 'Assinaturas' }
        else { $falhas += 'Assinaturas' }
    }
    Limpar-Linha

    # Favoritos: o navegador precisa estar fechado, senão regrava o arquivo antigo por cima.
    if (@($b.Favoritos).Count) {
        $abertos = @($Navegadores | Where-Object { Get-Process $_.Processo -ErrorAction SilentlyContinue } | ForEach-Object Nome)
        $seguir = $true
        if ($abertos.Count) {
            Aviso "Feche o $($abertos -join ' e ') para restaurar os favoritos."
            $seguir = (Read-Host 'Enter depois de fechar (N pula os favoritos)').Trim() -notmatch '^[nN]$'
            # O Edge/Chrome continuam em segundo plano depois de fechar a janela: encerra o que sobrou do usuário.
            if ($seguir) {
                $exes = @($Navegadores | ForEach-Object { "$($_.Processo).exe" })
                Fechar-ProgramasDoUsuario $usuario $exes | Out-Null
                $donoAberto = @(Get-CimInstance Win32_Process -Filter (($exes | ForEach-Object { "Name = '$_'" }) -join ' OR ') -ErrorAction SilentlyContinue |
                    Where-Object { (Invoke-CimMethod -InputObject $_ -MethodName GetOwnerSid -ErrorAction SilentlyContinue).Sid -eq $usuario.Sid })
                if ($donoAberto.Count) { Aviso 'O navegador continua aberto: favoritos pulados (restaure de novo com ele fechado).'; $seguir = $false }
            }
        }
        if ($seguir) {
            foreach ($f in @($b.Favoritos)) {
                $nav, $perfil = $f -split '\\', 2
                $def = $Navegadores | Where-Object { $_.Nome -eq $nav } | Select-Object -First 1
                $de = Join-Path $origem "Navegadores\$f\Bookmarks"
                if (-not $def -or -not (Test-Path -LiteralPath $de)) { $falhas += "Favoritos $f"; continue }
                $para = Join-Path $usuario.Perfil "AppData\Local\$($def.Pasta)\$perfil"
                New-Item -ItemType Directory -Path $para -Force | Out-Null
                $atual = Join-Path $para 'Bookmarks'
                # Guarda os favoritos que já existiam, com data (uma 2ª restauração não apaga a cópia da 1ª).
                if (Test-Path -LiteralPath $atual) { Copy-Item -LiteralPath $atual -Destination ("$atual.antes_restauracao_{0:yyyyMMdd_HHmmss}" -f (Get-Date)) -Force }
                try { Copy-Item -LiteralPath $de -Destination $atual -Force -ErrorAction Stop; $feitos += "Favoritos $f" } catch { $falhas += "Favoritos $f" }
            }
            Write-Host 'Favoritos antigos deste PC (se havia) ficaram como "Bookmarks.antes_restauracao_<data>". Com a sincronização ligada, o navegador junta com os da conta.'
        }
    }

    $pastaWifi = Join-Path $origem 'WiFi'
    if ($b.WiFi -and (Test-Path -LiteralPath $pastaWifi) -and (Confirmar 'Adicionar as redes Wi-Fi do backup?')) {
        $ok = 0
        foreach ($x in Get-ChildItem -LiteralPath $pastaWifi -Filter *.xml) {
            $p = Start-Process netsh.exe -ArgumentList "wlan add profile filename=`"$($x.FullName)`" user=all" -Wait -PassThru -WindowStyle Hidden
            if ($p.ExitCode -eq 0) { $ok++ }
        }
        $feitos += "$ok rede(s) Wi-Fi"
    }
    $arqImp = Join-Path $origem 'Impressoras.printerExport'
    if ($b.Impressoras -and (Test-Path -LiteralPath $arqImp) -and (Test-Path -LiteralPath $PrintBrm) -and (Confirmar 'Instalar as impressoras do backup?')) {
        Iniciar-Etapas 1
        Etapa 'Instalando impressoras (pode demorar)...'
        & $PrintBrm -r -f $arqImp | Out-Null
        Limpar-Linha
        if ($LASTEXITCODE -eq 0) { $feitos += 'Impressoras' } else { $falhas += 'Impressoras' }
    }

    Write-Host ''
    if ($feitos.Count) { Ok "Restaurado: $($feitos -join ', ')" }
    if ($falhas.Count) { Aviso "Com problema: $($falhas -join ', '). Detalhes em $log" }
    $programas = Join-Path $origem 'Programas instalados.txt'
    if ((Test-Path -LiteralPath $programas) -and (Confirmar 'Abrir a lista de programas que estavam instalados (para reinstalar)?')) { Start-Process notepad.exe -ArgumentList "`"$programas`"" }
    Escrever-Log "Restaurou dados de $origem para $($usuario.Nome) (ok: $($feitos.Count); falhas: $($falhas.Count))"
}

# ---------- Ajudantes: agir como o usuário logado ----------

# Fecha programas (pelo nome do .exe) que pertencem ao usuário: num PC com várias sessões,
# não fecha o programa de outra pessoa. Sem usuário identificado, não fecha nada.
# Primeiro pede para fechar (o programa pergunta se quer salvar); só força depois de 20 s.
# Devolve quantos foram fechados.
function Fechar-ProgramasDoUsuario($usuario, [string[]]$executaveis) {
    if (-not ($usuario -and $usuario.Sid)) { return 0 }
    $filtro = ($executaveis | ForEach-Object { "Name = '$_'" }) -join ' OR '
    $ids = @(Get-CimInstance Win32_Process -Filter $filtro -ErrorAction SilentlyContinue |
        Where-Object { (Invoke-CimMethod -InputObject $_ -MethodName GetOwnerSid -ErrorAction SilentlyContinue).Sid -eq $usuario.Sid } |
        ForEach-Object { $_.ProcessId })
    if (-not $ids.Count) { return 0 }
    foreach ($id in $ids) { $pr = Get-Process -Id $id -ErrorAction SilentlyContinue; if ($pr) { [void]$pr.CloseMainWindow() } }
    $limite = (Get-Date).AddSeconds(20)
    while ((Get-Date) -lt $limite -and @(Get-Process -Id $ids -ErrorAction SilentlyContinue).Count) { Start-Sleep -Milliseconds 500 }
    $abertos = @(Get-Process -Id $ids -ErrorAction SilentlyContinue)
    if ($abertos.Count) {
        Limpar-Linha
        Aviso "Ainda aberto(s): $(($abertos.ProcessName | Select-Object -Unique) -join ', ') (talvez esperando salvar um documento)."
        if (-not $script:Automatico -and (Confirmar 'Forçar o fechamento? O que não foi salvo será perdido.')) {
            $abertos | Stop-Process -Force -ErrorAction SilentlyContinue
            foreach ($pr in $abertos) { Wait-Process -Id $pr.Id -Timeout 10 -ErrorAction SilentlyContinue }
        }
    }
    return ($ids.Count - @(Get-Process -Id $ids -ErrorAction SilentlyContinue).Count)
}

# Apaga o conteúdo de uma pasta sem seguir junções (Remove-Item -Recurse do PS 5.1 entra nelas).
# Devolve quantos arquivos sobraram (em uso).
function Esvaziar-Pasta([string]$pasta) {
    if (-not (Test-Path -LiteralPath $pasta)) { return 0 }
    # A própria pasta sendo uma junção: não mexe (apagaria o conteúdo do destino).
    if ((Get-Item -LiteralPath $pasta -Force).Attributes -band [IO.FileAttributes]::ReparsePoint) { return 0 }
    foreach ($f in @(Listar-Itens $pasta)) { Remove-Item -LiteralPath $f.FullName -Force -ErrorAction SilentlyContinue }
    # Pastas da mais funda para a mais rasa. Directory.Delete sem recursão: falha (sem perguntar nada)
    # se ainda houver arquivo em uso; numa junção, apaga só o atalho, não o destino.
    $juncoes = @(Get-ChildItem -LiteralPath $pasta -Directory -Force -ErrorAction SilentlyContinue | Where-Object { $_.Attributes -band [IO.FileAttributes]::ReparsePoint })
    $pastas = @(Listar-Itens $pasta -Pastas | Sort-Object { $_.FullName.Length } -Descending) + $juncoes
    foreach ($d in $pastas) { try { [IO.Directory]::Delete($d.FullName, $false) } catch {} }
    return @(Listar-Itens $pasta).Count
}

# Tarefas do painel rodam também na bateria (o padrão do Windows é não rodar em notebook desligado da tomada).
function Configuracao-Tarefa {
    New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -StartWhenAvailable -ExecutionTimeLimit (New-TimeSpan -Minutes 10)
}

# Roda um comando PowerShell NA SESSÃO DO USUÁRIO LOGADO (não como o admin do painel), por uma tarefa
# agendada temporária. Serve para o que é dele: credenciais salvas, abrir programas na tela dele.
# Devolve o código de saída do comando ($null se não rodou).
function Executar-ComoUsuario($usuario, [string]$comando, [int]$segundos = 60) {
    if (-not ($usuario -and $usuario.Nome)) { return $null }
    $nome = 'PainelTI - tarefa do usuário'
    $b64 = [Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes($comando))
    $acao = New-ScheduledTaskAction -Execute 'powershell.exe' -Argument "-NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -EncodedCommand $b64"
    try {
        $registrada = $false
        # Contas do Entra ID às vezes só são aceitas pelo SID.
        foreach ($id in @($usuario.Nome, $usuario.Sid) | Where-Object { $_ }) {
            try {
                $quem = New-ScheduledTaskPrincipal -UserId $id -LogonType Interactive -RunLevel Limited
                Register-ScheduledTask -TaskName $nome -Action $acao -Principal $quem -Settings (Configuracao-Tarefa) -Force -ErrorAction Stop | Out-Null
                $registrada = $true; break
            } catch {}
        }
        if (-not $registrada) { return $null }
        $inicio = Get-Date
        Start-ScheduledTask -TaskName $nome -ErrorAction Stop
        $limite = $inicio.AddSeconds($segundos)
        do {
            Start-Sleep -Milliseconds 500
            $estado = (Get-ScheduledTask -TaskName $nome -ErrorAction SilentlyContinue).State
            $info = Get-ScheduledTaskInfo -TaskName $nome -ErrorAction SilentlyContinue
            # 267009 = ainda rodando; 267011 = ainda não rodou.
            $terminou = $estado -notin 'Running', 'Queued' -and $info.LastRunTime -ge $inicio.AddSeconds(-1) -and $info.LastTaskResult -notin 267009, 267011
        } until ($terminou -or (Get-Date) -gt $limite)
        if ($terminou) { return $info.LastTaskResult } else { return $null }
    } catch { return $null }
    finally {
        Stop-ScheduledTask -TaskName $nome -ErrorAction SilentlyContinue
        Unregister-ScheduledTask -TaskName $nome -Confirm:$false -ErrorAction SilentlyContinue
    }
}

# ---------- Microsoft 365: login e Office ----------

$ExecutaveisOffice = 'WINWORD.EXE', 'EXCEL.EXE', 'POWERPNT.EXE', 'OUTLOOK.EXE', 'ONENOTE.EXE', 'MSACCESS.EXE',
    'MSPUB.EXE', 'lync.exe', 'ms-teams.exe', 'Teams.exe', 'olk.exe'

function Limpar-LoginOffice {
    Titulo 'Login do Office e do Teams travado'
    Write-Host 'Para quando pede senha toda hora, entra com a conta errada ou diz que não há licença.'
    Write-Host 'Fecha Office e Teams do usuário e apaga as contas salvas deles. Arquivos e e-mails não são apagados.'
    $usuario = Obter-UsuarioLogado
    if (-not ($usuario -and $usuario.Sid -and $usuario.Perfil)) { Erro 'Nenhum usuário logado identificado. Peça para a pessoa entrar no Windows.'; return }
    Aviso "Usuário: $($usuario.Nome). Peça para salvar os documentos abertos."
    if (-not (Confirmar 'Continuar?')) { return }

    Iniciar-Etapas 4
    Etapa 'Fechando Office e Teams...'
    $fechados = Fechar-ProgramasDoUsuario $usuario $ExecutaveisOffice

    Etapa 'Apagando as credenciais salvas do Office/Teams...'
    # Roda como o usuário: o Gerenciador de Credenciais é de cada pessoa. O total apagado vai para um arquivo
    # (o código de saída indica só sucesso/falha).
    $cmd = @'
$n = 0
$alvos = cmdkey /list | ForEach-Object { if ($_ -match ':\s+(\S*(MicrosoftOffice|msteams|OneAuth|ADAL|Microsoft_OC|SSO_POP|teams)\S*)\s*$') { $Matches[1] } } | Select-Object -Unique
foreach ($a in $alvos) {
    cmdkey "/delete:$a" | Out-Null
    if ($LASTEXITCODE -ne 0 -and $a -match 'target=(.+)$') { cmdkey "/delete:$($Matches[1])" | Out-Null }
    if ($LASTEXITCODE -eq 0) { $n++ }
}
Set-Content -LiteralPath 'ARQUIVO_TOTAL' -Value $n
exit 0
'@
    # O usuário (não admin) precisa poder gravar o arquivo: usa a pasta Temp pública do Windows.
    $arqTotal = Join-Path $env:SystemRoot ('Temp\PainelTI_cred_{0}.txt' -f [guid]::NewGuid())
    $cmd = $cmd.Replace('ARQUIVO_TOTAL', $arqTotal)
    $r = Executar-ComoUsuario $usuario $cmd 60
    $credenciais = $null
    if ($r -eq 0 -and (Test-Path -LiteralPath $arqTotal)) { $credenciais = [int]"$(Get-Content -LiteralPath $arqTotal -TotalCount 1)".Trim() }
    Remove-Item -LiteralPath $arqTotal -Force -ErrorAction SilentlyContinue

    Etapa 'Apagando o cache de contas e licença...'
    $pastas = 'AppData\Local\Microsoft\IdentityCache', 'AppData\Local\Microsoft\OneAuth', 'AppData\Local\Microsoft\Office\16.0\Licensing' |
        ForEach-Object { Join-Path $usuario.Perfil $_ }
    $restos = 0
    foreach ($p in $pastas) { $restos += Esvaziar-Pasta $p }
    Etapa 'Limpando as identidades do Office no registro...'
    $identidade = "Registry::HKEY_USERS\$($usuario.Sid)\Software\Microsoft\Office\16.0\Common\Identity"
    if (Test-Path -LiteralPath $identidade) {
        reg.exe export "HKU\$($usuario.Sid)\Software\Microsoft\Office\16.0\Common\Identity" (Join-Path $PastaTI ('OfficeIdentity_{0:yyyy-MM-dd_HHmm}.reg' -f (Get-Date))) /y | Out-Null
        if ($LASTEXITCODE -eq 0) { Remove-Item -LiteralPath $identidade -Recurse -Force -ErrorAction SilentlyContinue }
        else { Limpar-Linha; Aviso 'Não consegui fazer backup das identidades do Office: a chave foi mantida.' }
    }
    Limpar-Linha

    if ($fechados) { Write-Host "$fechados programa(s) do Office/Teams fechado(s)." }
    if ($null -eq $credenciais) { Aviso 'Não consegui apagar as credenciais salvas: apague à mão em Gerenciador de Credenciais > Credenciais do Windows (itens MicrosoftOffice, msteams, OneAuth).' }
    else { Write-Host "$credenciais credencial(is) salva(s) apagada(s)." }
    if ($restos) { Aviso "$restos arquivo(s) em uso não foram apagados: reinicie o PC e rode de novo se o problema continuar." }
    Ok 'Pronto. Peça para abrir o Word ou o Teams e entrar com a conta da empresa.'
    Write-Host 'Se continuar: Configurações > Contas > Acessar trabalho ou escola > desconectar e conectar a conta.'
    Escrever-Log "Login do Office limpo para $($usuario.Nome) (credenciais: $credenciais)"
}

function Reparar-Office {
    Titulo 'Reparar Office e Outlook'
    $c2r = Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Office\ClickToRun\Configuration' -ErrorAction SilentlyContinue
    $exeC2R = Join-Path $env:CommonProgramFiles 'Microsoft Shared\ClickToRun\OfficeClickToRun.exe'
    $usuario = Obter-UsuarioLogado
    if ($c2r) { Write-Host "Office: $($c2r.ProductReleaseIds) versão $($c2r.VersionToReport) ($($c2r.Platform))" }
    else { Aviso 'Office "Clique para Executar" (Microsoft 365) não encontrado: os reparos 1 e 2 não estão disponíveis.' }
    Write-Host ''
    Write-Host '  [1] Reparo rápido (offline, ~5 min)'
    Write-Host '  [2] Reparo online (reinstala o Office, precisa de internet, 20 min ou mais)'
    Write-Host '  [3] Recriar o cache do Outlook (OST): resolve pastas vazias, e-mails que não chegam, Outlook lento'
    Write-Host '  [4] Abrir o Outlook em modo de segurança (sem suplementos)'
    Write-Host '  [0] Voltar'
    $op = "$(Read-Host 'Escolha')".Trim()
    switch ($op) {
        { $_ -in '1', '2' } {
            if (-not ($c2r -and (Test-Path -LiteralPath $exeC2R))) { Erro 'Reparo indisponível neste Office.'; return }
            $tipo = if ($op -eq '1') { 'QuickRepair' } else { 'FullRepair' }
            if ($op -eq '2' -and -not (Testar-Internet)) { return }
            Aviso 'Os programas do Office serão fechados: peça para salvar os documentos.'
            if (-not (Confirmar "Iniciar o reparo? (tempo estimado: $(if ($op -eq '1') { 'cerca de 5 minutos' } else { '20 minutos ou mais' }))")) { return }
            $cultura = if ($c2r.ClientCulture) { $c2r.ClientCulture } else { 'pt-br' }
            Start-Process $exeC2R -ArgumentList "scenario=Repair platform=$($c2r.Platform) culture=$cultura RepairType=$tipo forceappshutdown=True DisplayLevel=True"
            Ok 'Reparo iniciado: acompanhe na janela do Office. Ao terminar, abra o Word/Outlook para testar.'
            Escrever-Log "Office: reparo $tipo iniciado"
        }
        '3' {
            if (-not ($usuario -and $usuario.Perfil -and $usuario.Sid)) { Erro 'Nenhum usuário logado identificado.'; return }
            $pasta = Join-Path $usuario.Perfil 'AppData\Local\Microsoft\Outlook'
            $osts = @(Get-ChildItem -LiteralPath $pasta -Filter *.ost -File -ErrorAction SilentlyContinue)
            if (-not $osts.Count) { Aviso "Nenhum arquivo .ost em $pasta (conta IMAP/POP ou Outlook novo?)."; return }
            foreach ($o in $osts) { Write-Host ('  {0}  ({1})' -f $o.Name, (MB $o.Length)) }
            Write-Host 'O Outlook baixa tudo de novo do servidor (pode levar horas em caixas grandes). O arquivo antigo é renomeado, não apagado.'
            if (-not (Confirmar 'Fechar o Outlook e recriar o cache?')) { return }
            Fechar-ProgramasDoUsuario $usuario 'OUTLOOK.EXE' | Out-Null
            $ok = 0
            foreach ($o in $osts) {
                try { Rename-Item -LiteralPath $o.FullName -NewName ('{0}.antigo_{1:yyyyMMdd_HHmm}' -f $o.Name, (Get-Date)) -ErrorAction Stop; $ok++ }
                catch { Erro "$($o.Name) em uso: $($_.Exception.Message)" }
            }
            if ($ok) { Ok "$ok cache(s) renomeado(s). Abra o Outlook: ele recria o cache. Depois que tudo voltar, os .antigo_* podem ser apagados." }
            Escrever-Log "Outlook: $ok OST renomeado(s) para $($usuario.Nome)"
        }
        '4' {
            if (-not ($usuario -and $usuario.Sid)) { Erro 'Nenhum usuário logado identificado.'; return }
            if (-not (Confirmar 'O Outlook do usuário será fechado e aberto em modo de segurança. Continuar?')) { return }
            Fechar-ProgramasDoUsuario $usuario 'OUTLOOK.EXE' | Out-Null
            $r = Executar-ComoUsuario $usuario 'try { Start-Process outlook.exe -ArgumentList "/safe" -ErrorAction Stop } catch { exit 1 }' 30
            if ($r -ne 0) { Aviso 'Não consegui abrir na sessão do usuário. Peça para ele: Win+R, digite  outlook /safe  e Enter.' }
            else { Ok 'Outlook aberto em modo de segurança na tela do usuário. Se funcionar assim, o problema é um suplemento (Arquivo > Opções > Suplementos).' }
            Escrever-Log 'Outlook: aberto em modo de segurança'
        }
    }
}

# ---------- Câmera, microfone e som ----------

function Audio-Camera {
    Titulo 'Câmera, microfone e som'
    $usuario = Obter-UsuarioLogado
    while ($true) {
        Iniciar-Etapas 2
        Etapa 'Lendo os aparelhos de som e câmera...'
        $aparelhos = @(Get-PnpDevice -PresentOnly -Class AudioEndpoint, Camera, Image -ErrorAction SilentlyContinue | Sort-Object Class, FriendlyName)
        Etapa 'Lendo as permissões de privacidade...'
        $permissoes = foreach ($cap in 'webcam', 'microphone') {
            $nomeCap = if ($cap -eq 'webcam') { 'Câmera' } else { 'Microfone' }
            $pc = (Get-ItemProperty "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\$cap" -ErrorAction SilentlyContinue).Value
            $usu = $null; $apps = $null; $teams = $null
            if ($usuario -and $usuario.Sid) {
                $base = "Registry::HKEY_USERS\$($usuario.Sid)\Software\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\$cap"
                $usu = (Get-ItemProperty -LiteralPath $base -ErrorAction SilentlyContinue).Value
                $apps = (Get-ItemProperty -LiteralPath "$base\NonPackaged" -ErrorAction SilentlyContinue).Value
                $teams = (Get-ItemProperty -LiteralPath "$base\MSTeams_8wekyb3d8bbwe" -ErrorAction SilentlyContinue).Value
            }
            [pscustomobject]@{ Cap = $cap; Nome = $nomeCap; PC = $pc; Usuario = $usu; Apps = $apps; Teams = $teams }
        }
        $permissoes = @($permissoes)
        $servico = Get-Service Audiosrv -ErrorAction SilentlyContinue
        Limpar-Linha

        Write-Host ''
        $problemas = 0
        foreach ($a in $aparelhos) {
            $tipo = switch ($a.Class) { 'AudioEndpoint' { 'Som' } default { 'Câmera' } }
            if ($a.Status -eq 'OK') { Write-Host ('  [OK] {0,-7} {1}' -f $tipo, $a.FriendlyName) -ForegroundColor Green }
            else { $problemas++; Write-Host ('  [!]  {0,-7} {1}  (situação: {2})' -f $tipo, $a.FriendlyName, $a.Status) -ForegroundColor Yellow }
        }
        $cameras = @($aparelhos | Where-Object { $_.Class -eq 'Camera' -or ($_.Class -eq 'Image' -and $_.FriendlyName -match 'cam|webcam|c.mera|video|vídeo|IR ') })
        if (-not $cameras.Count) { $problemas++; Aviso 'Nenhuma câmera encontrada (desligada na BIOS, botão/tampa de privacidade ou sem driver?).' }
        if (-not @($aparelhos | Where-Object { $_.Class -eq 'AudioEndpoint' -and $_.FriendlyName -match 'Micro|Mic' }).Count) { $problemas++; Aviso 'Nenhum microfone encontrado.' }
        foreach ($p in $permissoes) {
            $bloqueios = @()
            if ($p.PC -eq 'Deny') { $bloqueios += 'para todo o PC' }
            if ($p.Usuario -eq 'Deny') { $bloqueios += 'para o usuário' }
            if ($p.Apps -eq 'Deny') { $bloqueios += 'para programas da área de trabalho' }
            if ($p.Teams -eq 'Deny') { $bloqueios += 'para o Teams' }
            if ($bloqueios.Count) { $problemas++; Aviso "$($p.Nome) BLOQUEADO na privacidade do Windows: $($bloqueios -join ', ')." }
            else { Ok "$($p.Nome) liberado na privacidade do Windows." }
        }
        if ($servico.Status -ne 'Running') { $problemas++; Aviso "Serviço de áudio do Windows: $($servico.Status)." }
        if (-not $problemas) { Write-Host 'Tudo certo no Windows. Se o problema é só no Teams: Teams > Configurações > Dispositivos (aparelho escolhido).' }
        Escrever-Log "Câmera/microfone/som: $problemas problema(s)"
        if ($script:Automatico) { return }

        Write-Host ''
        Write-Host '  L = liberar câmera e microfone na privacidade   R = reiniciar o serviço de áudio   Enter = voltar'
        $op = (Read-Host 'Escolha').Trim().ToUpper()
        if (-not $op) { return }
        switch ($op) {
            'L' {
                foreach ($p in $permissoes) {
                    Set-ItemProperty "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\$($p.Cap)" -Name Value -Value 'Allow' -ErrorAction SilentlyContinue
                    if ($usuario -and $usuario.Sid) {
                        $base = "Registry::HKEY_USERS\$($usuario.Sid)\Software\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\$($p.Cap)"
                        foreach ($k in $base, "$base\NonPackaged", "$base\MSTeams_8wekyb3d8bbwe") {
                            if (Test-Path -LiteralPath $k) { Set-ItemProperty -LiteralPath $k -Name Value -Value 'Allow' -ErrorAction SilentlyContinue }
                        }
                    }
                }
                Ok 'Câmera e microfone liberados (se uma política da empresa bloquear, ela volta a valer). Feche e abra o Teams.'
                Escrever-Log 'Câmera/microfone: liberados na privacidade'
            }
            'R' {
                Iniciar-Etapas 2
                Etapa 'Reiniciando o serviço de áudio...'
                $ok1 = Reiniciar-Servico 'AudioEndpointBuilder'
                Etapa 'Reiniciando o áudio do Windows...'
                $ok2 = Reiniciar-Servico 'Audiosrv'
                if ($ok1 -and $ok2) { Ok 'Áudio reiniciado. Feche e abra o Teams.' } else { Erro 'O serviço de áudio não voltou: reinicie o PC.' }
                Escrever-Log 'Reiniciou o serviço de áudio'
            }
            default { Aviso 'Opção inválida.' }
        }
        Write-Host ''
        Read-Host 'Enter para atualizar a situação' | Out-Null
    }
}

# ---------- Maiores pastas do disco ----------

# Soma o tamanho de uma pasta (sem entrar em junções). Arquivos de 500 MB ou mais vão para $grandes.
# $medidas guarda pastas já medidas (caminho -> tamanho) para não medir duas vezes.
# Pastas sem acesso entram em $script:PastasIgnoradas.
function Medir-Pasta([string]$caminho, $grandes, $medidas) {
    $total = [long]0
    $pilha = New-Object System.Collections.Generic.Stack[string]
    $pilha.Push($caminho)
    while ($pilha.Count) {
        $atual = $pilha.Pop()
        if ($medidas -and $atual -ne $caminho -and $medidas.ContainsKey($atual)) { $total += $medidas[$atual]; continue }
        try { $d = New-Object IO.DirectoryInfo ($atual) } catch { $script:PastasIgnoradas++; continue }
        try { foreach ($f in $d.EnumerateFiles()) { $total += $f.Length; if ($null -ne $grandes -and $f.Length -ge 500MB) { $grandes.Add($f) } } } catch { $script:PastasIgnoradas++ }
        try { foreach ($s in $d.EnumerateDirectories()) { if (-not ($s.Attributes -band [IO.FileAttributes]::ReparsePoint)) { $pilha.Push($s.FullName) } } } catch {}
    }
    return $total
}

# Dicas para pastas que costumam ser grandes.
$DicasPastas = @{
    'SoftwareDistribution' = 'atualizações baixadas: "Limpeza de disco avançada" ou reset do Windows Update'
    'Installer'            = 'instaladores do Windows: NÃO apague à mão'
    'WinSxS'               = 'componentes do Windows: só pela "Limpeza de disco avançada" (arquivos de sistema)'
    'Downloads'            = 'veja com o usuário o que pode ser apagado'
    'Temp'                 = 'use a "Limpeza de arquivos temporários"'
    '$Recycle.Bin'         = 'lixeira: esvaziar'
    'OneDrive'             = 'arquivos do OneDrive: liberar espaço deixando "somente online"'
    'Windows.old'          = 'Windows anterior: "Limpeza de disco avançada" > Instalações anteriores do Windows'
}

function Maiores-Pastas {
    Titulo 'O que mais ocupa espaço no disco'
    $usuario = Obter-UsuarioLogado
    $raiz = "$env:SystemDrive\"
    $vol = Get-Volume -DriveLetter $env:SystemDrive.TrimEnd(':') -ErrorAction SilentlyContinue
    if ($vol) { Write-Host ('{0} {1:N1} GB livres de {2:N1} GB' -f $env:SystemDrive, ($vol.SizeRemaining / 1GB), ($vol.Size / 1GB)) }
    Aviso 'A medição percorre o disco inteiro: leva de 1 a 5 minutos.'

    $grandes = New-Object System.Collections.Generic.List[object]
    $alvos = @(Get-ChildItem -LiteralPath $raiz -Directory -Force -ErrorAction SilentlyContinue | Where-Object { -not ($_.Attributes -band [IO.FileAttributes]::ReparsePoint) })
    $noPerfil = @()
    if ($usuario -and $usuario.Perfil -and (Test-Path -LiteralPath $usuario.Perfil)) {
        $noPerfil = @(Get-ChildItem -LiteralPath $usuario.Perfil -Directory -Force -ErrorAction SilentlyContinue | Where-Object { -not ($_.Attributes -band [IO.FileAttributes]::ReparsePoint) })
        $noPerfil += @(Get-ChildItem -LiteralPath (Join-Path $usuario.Perfil 'AppData\Local') -Directory -Force -ErrorAction SilentlyContinue | Where-Object { -not ($_.Attributes -band [IO.FileAttributes]::ReparsePoint) })
    }
    $total = $alvos.Count + $noPerfil.Count
    $n = 0
    $script:PastasIgnoradas = 0
    $medidas = @{}
    # Perfil primeiro (AppData\Local antes de AppData): a medição do C: reaproveita esses totais.
    $noPerfil = @($noPerfil | Sort-Object { $_.FullName.Length } -Descending)
    $perfilRes = foreach ($a in $noPerfil) {
        $n++; Barra-Progresso $n $total "Medindo $($a.FullName)..."
        $t = Medir-Pasta $a.FullName $grandes $medidas
        $medidas[$a.FullName] = $t
        [pscustomobject]@{ Pasta = $a.FullName; Nome = $a.Name; Tamanho = $t }
    }
    $raizRes = foreach ($a in $alvos) {
        $n++; Barra-Progresso $n $total "Medindo $($a.FullName)..."
        [pscustomobject]@{ Pasta = $a.FullName; Nome = $a.Name; Tamanho = (Medir-Pasta $a.FullName $grandes $medidas) }
    }
    $arquivosRaiz = @(Get-ChildItem -LiteralPath $raiz -File -Force -ErrorAction SilentlyContinue)
    $raizRes = @($raizRes) + @($arquivosRaiz | Where-Object { $_.Length -ge 1GB } | ForEach-Object { [pscustomobject]@{ Pasta = $_.FullName; Nome = $_.Name; Tamanho = $_.Length } })
    Limpar-Linha

    function Mostrar($titulo, $lista, $quantos) {
        Write-Host ''
        Write-Host $titulo -ForegroundColor DarkCyan
        foreach ($i in @($lista) | Sort-Object Tamanho -Descending | Select-Object -First $quantos) {
            $dica = $DicasPastas[$i.Nome]
            if (-not $dica -and $i.Nome -eq 'hiberfil.sys') { $dica = 'hibernação: desligar com  powercfg /h off  libera esse espaço' }
            if (-not $dica -and $i.Nome -eq 'pagefile.sys') { $dica = 'memória virtual do Windows: não apagar' }
            Write-Host ('  {0,10}  {1}{2}' -f ('{0:N1} GB' -f ($i.Tamanho / 1GB)), $i.Pasta, $(if ($dica) { "  <- $dica" } else { '' }))
        }
    }
    Mostrar "Disco $env:SystemDrive (pastas e arquivos principais)" $raizRes 12
    if ($noPerfil.Count) { Mostrar "Perfil de $($usuario.Nome)" $perfilRes 12 }
    if ($grandes.Count) {
        Write-Host ''
        Write-Host 'Arquivos de 500 MB ou mais' -ForegroundColor DarkCyan
        foreach ($f in $grandes | Sort-Object Length -Descending | Select-Object -First 15) {
            Write-Host ('  {0,10}  {1}' -f ('{0:N1} GB' -f ($f.Length / 1GB)), $f.FullName)
        }
    }
    Write-Host ''
    if ($script:PastasIgnoradas) { Write-Host "$($script:PastasIgnoradas) pasta(s) sem acesso não foram medidas: os tamanhos podem estar um pouco abaixo do real." }
    Write-Host 'Pastas do sistema (Windows, Program Files) não devem ser apagadas à mão: use as limpezas do painel.'
    Escrever-Log 'Consultou as maiores pastas do disco'
}

# ---------- Wi-Fi ----------

function Diagnostico-WiFi {
    Titulo 'Diagnóstico de Wi-Fi'
    if (-not (Get-Service WlanSvc -ErrorAction SilentlyContinue)) { Aviso 'Este PC não tem Wi-Fi (serviço de rede sem fio ausente).'; return }
    Iniciar-Etapas 2
    Etapa 'Lendo a conexão Wi-Fi...'
    # A saída do netsh muda com o idioma: os campos são achados pelo formato do valor, não pelo nome.
    $saida = @(netsh wlan show interfaces)
    $valor = { param($padrao) $saida | Where-Object { $_ -match $padrao } | ForEach-Object { ($_ -split ':', 2)[1].Trim() } | Select-Object -First 1 }
    $ssid = & $valor '^\s*SSID\s*:'
    $sinal = & $valor ':\s*\d+%\s*$'
    $radio = & $valor '^\s*[^:]+:\s*802\.11\w*\s*$'
    $canal = & $valor '^\s*(Channel|Canal)\s*:'
    $taxas = @($saida | Where-Object { $_ -match '\(Mbps\)\s*:' } | ForEach-Object { ($_ -split ':', 2)[1].Trim() })
    Etapa 'Contando as quedas dos últimos 7 dias...'
    # 8003 = desconectado da rede sem fio.
    $quedas = @(); $semHistorico = $false
    try {
        $quedas = @(Get-WinEvent -FilterHashtable @{ LogName = 'Microsoft-Windows-WLAN-AutoConfig/Operational'; Id = 8003; StartTime = (Get-Date).AddDays(-7) } -MaxEvents 500 -ErrorAction Stop)
    } catch {
        # "Nenhum evento" é normal; qualquer outro erro = log desligado ou sem acesso.
        if ($_.FullyQualifiedErrorId -notlike 'NoMatchingEventsFound*') { $semHistorico = $true }
    }
    Limpar-Linha

    Write-Host ''
    if (-not $ssid) {
        Aviso 'Wi-Fi não conectado agora.'
    } else {
        $pct = [int]("$sinal" -replace '\D', '')
        $faixa = if ([int]("$canal" -replace '\D', '') -gt 14) { '5 GHz' } elseif ($canal) { '2,4 GHz' } else { '?' }
        Write-Host "  Rede:        $ssid"
        Write-Host "  Sinal:       $sinal"
        Write-Host "  Padrão:      $radio   Canal: $canal ($faixa)"
        if ($taxas.Count) { Write-Host "  Velocidade:  $($taxas -join ' / ') Mbps (recebe / envia)" }
        if (-not $sinal) { Write-Host '  Sinal: não informado pelo Windows.' }
        elseif ($pct -lt 40) { Aviso 'Sinal FRACO: aproxime do roteador, tire obstáculos ou use cabo/repetidor.' }
        elseif ($pct -lt 60) { Aviso 'Sinal médio: pode oscilar em chamadas de vídeo.' }
        else { Ok 'Sinal bom.' }
        if ($sinal -and $faixa -eq '2,4 GHz' -and $pct -ge 60) { Write-Host '  Dica: se o roteador tiver rede 5 GHz, ela costuma ser mais rápida e estável perto dele.' }
    }
    $nQ = $quedas.Count
    if ($semHistorico) { Aviso 'Não consegui ler o histórico de quedas do Wi-Fi (log do Windows desativado ou sem acesso).' }
    elseif ($nQ -ge 10) { Aviso "$nQ quedas do Wi-Fi nos últimos 7 dias: atualize o driver do Wi-Fi e confira o roteador." }
    elseif ($nQ) { Write-Host "  Quedas nos últimos 7 dias: $nQ (desligar/hibernar o PC também conta)." }
    else { Ok 'Nenhuma queda registrada nos últimos 7 dias.' }
    if ($nQ) {
        Write-Host '  Últimas quedas:'
        $quedas | Select-Object -First 5 | ForEach-Object { Write-Host ('    {0:dd/MM HH:mm}' -f $_.TimeCreated) }
    }
    Escrever-Log "Wi-Fi: sinal $sinal, $nQ queda(s) em 7 dias"
    if ($script:Automatico) { return }

    Write-Host ''
    if (Confirmar 'Gerar o relatório completo de Wi-Fi do Windows (últimos 3 dias, em HTML)?') {
        Iniciar-Etapas 1
        Etapa 'Gerando o relatório (até 1 minuto)...'
        netsh wlan show wlanreport | Out-Null
        Limpar-Linha
        $rel = Join-Path $env:ProgramData 'Microsoft\Windows\WlanReport\wlan-report-latest.html'
        if (Test-Path -LiteralPath $rel) {
            $copia = Join-Path $PastaTI ('WiFi_{0}_{1:yyyy-MM-dd_HHmm}.html' -f $env:COMPUTERNAME, (Get-Date))
            Copy-Item -LiteralPath $rel -Destination $copia -Force
            Ok "Relatório salvo em $copia"
            Start-Process explorer.exe -ArgumentList "/select,`"$copia`""
        } else { Erro 'O Windows não gerou o relatório.' }
    }
}

# ---------- Bateria ----------

function Saude-Bateria {
    Titulo 'Saúde da bateria'
    if (-not (Get-CimInstance Win32_Battery -ErrorAction SilentlyContinue)) { Ok 'Este PC não tem bateria (desktop).'; return }
    Iniciar-Etapas 1
    Etapa 'Lendo a bateria...'
    $projeto = @(Get-CimInstance -Namespace root\wmi -ClassName BatteryStaticData -ErrorAction SilentlyContinue)
    $cheia = @(Get-CimInstance -Namespace root\wmi -ClassName BatteryFullChargedCapacity -ErrorAction SilentlyContinue)
    $ciclos = @(Get-CimInstance -Namespace root\wmi -ClassName BatteryCycleCount -ErrorAction SilentlyContinue)
    $cargas = @(Get-CimInstance Win32_Battery -ErrorAction SilentlyContinue)
    Limpar-Linha
    Write-Host ''
    $saudes = @()
    # As três classes não vêm na mesma ordem: o par de cada bateria é achado pelo InstanceName.
    for ($i = 0; $i -lt [math]::Max(1, $projeto.Count); $i++) {
        $inst = if ($i -lt $projeto.Count) { $projeto[$i].InstanceName } else { $null }
        $p = if ($inst) { $projeto[$i].DesignedCapacity } else { $null }
        $c = $cheia | Where-Object { $_.InstanceName -eq $inst } | Select-Object -First 1 -ExpandProperty FullChargedCapacity
        $ci = $ciclos | Where-Object { $_.InstanceName -eq $inst } | Select-Object -First 1 -ExpandProperty CycleCount
        if ($projeto.Count -gt 1) { Write-Host "--- Bateria $($i + 1) ---" -ForegroundColor DarkCyan }
        if ($p -and $c) {
            $saude = [math]::Round(100 * $c / $p)
            $saudes += "$saude%"
            Write-Host ('  Capacidade de fábrica: {0:N0} mWh' -f $p)
            Write-Host ('  Capacidade atual:      {0:N0} mWh  ({1}% da original)' -f $c, $saude)
            if ($saude -lt 60) { Aviso 'Bateria desgastada (abaixo de 60%): recomendo trocar.' }
            elseif ($saude -lt 80) { Aviso 'Bateria com desgaste moderado (abaixo de 80%): dura menos que quando nova.' }
            else { Ok 'Bateria em bom estado.' }
        } else { Aviso 'O notebook não informa a capacidade da bateria ao Windows: veja o relatório da bateria (abaixo).' }
        if ($ci) { Write-Host "  Ciclos de carga: $ci" }
    }
    foreach ($carga in $cargas) {
        Write-Host "  Carga agora$(if ($cargas.Count -gt 1) { " ($($carga.DeviceID))" }): $($carga.EstimatedChargeRemaining)%$(if ($carga.BatteryStatus -eq 1) { ' (na bateria)' } else { ' (na tomada)' })"
    }
    Escrever-Log "Bateria: $(if ($saudes.Count) { ($saudes -join ', ') + ' da capacidade original' } else { 'capacidade não informada' })"
    if ($script:Automatico) { return }

    Write-Host ''
    if (Confirmar 'Gerar o relatório completo da bateria do Windows (HTML, com histórico de uso)?') {
        $rel = Join-Path $PastaTI ('Bateria_{0}_{1:yyyy-MM-dd}.html' -f $env:COMPUTERNAME, (Get-Date))
        powercfg /batteryreport /output "$rel" | Out-Null
        if (Test-Path -LiteralPath $rel) { Ok "Relatório salvo em $rel"; Start-Process explorer.exe -ArgumentList "/select,`"$rel`"" }
        else { Erro 'O Windows não gerou o relatório.' }
    }
}

# ---------- Programas ----------

function Programas-Instalados {
    Titulo 'Programas instalados e atualizações'
    $usuario = Obter-UsuarioLogado
    Iniciar-Etapas 1
    Etapa 'Lendo os programas instalados...'
    $lista = @(Listar-ProgramasInstalados $usuario)
    Limpar-Linha
    Write-Host "$($lista.Count) programa(s) instalado(s)."
    Write-Host ''
    Write-Host '  [1] Ver a lista (e salvar em .txt)'
    Write-Host '  [2] Ver o que tem atualização (winget)'
    Write-Host '  [3] Atualizar todos os programas (winget)'
    Write-Host '  [0] Voltar'
    $op = "$(Read-Host 'Escolha')".Trim()
    if ($op -eq '1') {
        $lista | Out-Host
        $arquivo = Join-Path $PastaTI ('Programas_{0}_{1:yyyy-MM-dd}.txt' -f $env:COMPUTERNAME, (Get-Date))
        $lista | Set-Content -Path $arquivo -Encoding UTF8
        Ok "Lista salva em $arquivo"
        Escrever-Log 'Listou os programas instalados'
        return
    }
    if ($op -notin '2', '3') { return }
    if (-not (Testar-Internet)) { return }
    # O winget é um app por usuário; o admin não consegue listar a pasta WindowsApps, então o caminho
    # vem do pacote instalado (Get-AppxPackage -AllUsers).
    $winget = Obter-Winget
    if (-not $winget) { Erro 'winget não encontrado. Instale/atualize o "Instalador de Aplicativo" pela Microsoft Store.'; return }
    $comum = '--accept-source-agreements', '--disable-interactivity'
    if ($op -eq '2') {
        & $winget upgrade --include-unknown @comum | Out-Host
        Escrever-Log 'winget: consultou atualizações'
    } else {
        Aviso 'Programas abertos podem ser fechados durante a atualização. Pode levar vários minutos.'
        if (-not (Confirmar 'Atualizar todos os programas agora? (tempo estimado: 5 a 30 minutos)')) { return }
        & $winget upgrade --all --silent --accept-package-agreements @comum | Out-Host
        # -1978335189 = nenhuma atualização disponível.
        if ($LASTEXITCODE -eq 0) { Ok 'Atualização concluída.' }
        elseif ($LASTEXITCODE -eq -1978335189) { Ok 'Nenhum programa precisava de atualização.' } else { Aviso "O winget terminou com código ${LASTEXITCODE}: veja acima quais programas falharam." }
        Write-Host 'Programas instalados só para o usuário (ex.: alguns Zoom, Spotify) são atualizados pelo próprio usuário.'
        Escrever-Log "winget: atualizou programas (código $LASTEXITCODE)"
    }
}

function Abrir-AssistenciaRapida {
    Titulo 'Assistência Rápida (acesso remoto da Microsoft)'
    Write-Host 'Quem ajuda: abre a Assistência Rápida, clica em "Ajudar alguém" e passa o código.'
    Write-Host 'Quem recebe: abre aqui, digita o código e permite o acesso.'
    $usuario = Obter-UsuarioLogado
    $abrir = 'try { Start-Process "ms-quick-assist:" -ErrorAction Stop } catch { try { Start-Process "$env:SystemRoot\System32\quickassist.exe" -ErrorAction Stop } catch { exit 1 } }'
    $r = Executar-ComoUsuario $usuario $abrir 30
    if ($r -eq 0) { Ok "Assistência Rápida aberta na tela de $($usuario.Nome)." }
    else {
        Aviso 'Não consegui abrir na sessão do usuário logado.'
        if (-not (Confirmar 'Abrir nesta janela (sessão de quem está usando o painel)?')) { return }
        try { Start-Process 'ms-quick-assist:' -ErrorAction Stop; Ok 'Assistência Rápida aberta.' }
        catch {
            if (Test-Path "$env:SystemRoot\System32\quickassist.exe") { Start-Process "$env:SystemRoot\System32\quickassist.exe"; Ok 'Assistência Rápida aberta.' }
            else { Start-Process 'ms-windows-store://pdp/?productid=9P7BP5VNWKX5'; Aviso 'Assistência Rápida não instalada: abri a Microsoft Store para instalar.' }
        }
    }
    Escrever-Log 'Abriu a Assistência Rápida'
}


# ---------- Ferramenta de emergência (Windows não inicia) ----------

# "Recuperar Windows.cmd" (ao lado deste script) é copiado para C:\PainelTI\RECUPERAR.cmd. Na tela de
# recuperação do Windows (Opções avançadas > Prompt de Comando) basta digitar C:\PainelTI\RECUPERAR.
# Fica na raiz e com nome curto porque é digitado à mão, numa tela sem PowerShell.
$PastaEmergencia = Join-Path $env:SystemDrive 'PainelTI'
$ArquivoEmergencia = Join-Path $PastaEmergencia 'RECUPERAR.cmd'
$LeiaMeEmergencia = @"
FERRAMENTA DE EMERGÊNCIA DO PAINEL TI
=====================================
Para quando o Windows não inicia.

1. Na tela azul "Escolha uma opção": Solucionar problemas > Opções avançadas > Prompt de Comando.
   (Se o Windows não mostrar essa tela, ligue e desligue o PC 3 vezes durante o logo do Windows.)
2. Se pedir a chave do BitLocker, digite a chave de recuperação.
3. Digite:   C:\PainelTI\RECUPERAR
   Se disser que não encontrou, tente:   D:\PainelTI\RECUPERAR   (a letra do disco muda nessa tela)
4. Escolha a opção pelo número. Comece salvando os arquivos do usuário (opção 1).

O que foi feito fica em C:\PainelTI\recuperacao.log.
Instalado pelo Painel TI. Não apague esta pasta.
"@

# Pasta da ferramenta: só administradores e o sistema alteram; usuários só leem e executam
# (senão um usuário poderia trocar o script que a TI roda como administrador na recuperação).
function Proteger-PastaEmergencia {
    # /T aplica também aos arquivos que já estavam lá.
    icacls.exe $PastaEmergencia /inheritance:r /grant:r '*S-1-5-32-544:(OI)(CI)F' '*S-1-5-18:(OI)(CI)F' '*S-1-5-32-545:(OI)(CI)RX' /T /C /Q 2>&1 | Out-Null
    return ($LASTEXITCODE -eq 0)
}

# Origem: o "Recuperar Windows.cmd" ao lado do PainelTI.ps1 (o .bat informa o caminho em $global:PainelArquivo).
function Origem-Emergencia {
    $script = if ($global:PainelArquivo) { $global:PainelArquivo } else { $PSCommandPath }
    if (-not $script) { return $null }
    $arq = Join-Path (Split-Path $script) 'Recuperar Windows.cmd'
    if (Test-Path -LiteralPath $arq) { return $arq }
    return $null
}

# Copia (ou atualiza) a ferramenta no PC. Roda sozinha ao abrir o painel. Devolve $true se a cópia está em dia.
function Instalar-Emergencia {
    try {
        $origem = Origem-Emergencia
        if (-not $origem) { return (Test-Path -LiteralPath $ArquivoEmergencia) }
        if (-not (Test-Path -LiteralPath $PastaEmergencia)) { New-Item -ItemType Directory -Path $PastaEmergencia -Force -ErrorAction Stop | Out-Null }
        # Permissões primeiro: o arquivo copiado já nasce protegido, mesmo se a pasta existia sem proteção.
        if (-not (Proteger-PastaEmergencia)) { Escrever-Log 'Ferramenta de emergência: não consegui restringir as permissões da pasta' }
        $igual = (Test-Path -LiteralPath $ArquivoEmergencia) -and
            ((Get-FileHash -LiteralPath $origem).Hash -eq (Get-FileHash -LiteralPath $ArquivoEmergencia).Hash)
        if (-not $igual) {
            Copy-Item -LiteralPath $origem -Destination $ArquivoEmergencia -Force -ErrorAction Stop
            Escrever-Log "Ferramenta de emergência instalada/atualizada em $ArquivoEmergencia"
        }
        $leiaMe = Join-Path $PastaEmergencia 'LEIA-ME.txt'
        if (-not (Test-Path -LiteralPath $leiaMe) -or -not $igual) { Set-Content -LiteralPath $leiaMe -Value $LeiaMeEmergencia -Encoding UTF8 -ErrorAction Stop }
        return $true
    } catch {
        Escrever-Log "Ferramenta de emergência: falha ao instalar ($($_.Exception.Message))"
        return $false
    }
}

function Ferramenta-Emergencia {
    Titulo 'Ferramenta de emergência (Windows não inicia)'
    $ok = Instalar-Emergencia
    if ($ok) { Ok "Instalada neste PC: $ArquivoEmergencia" }
    elseif (Origem-Emergencia) { Erro 'Não consegui copiar a ferramenta para este PC (veja o registro de ações).' }
    else { Erro 'Arquivo "Recuperar Windows.cmd" não encontrado na pasta Arquivos: copie a pasta completa do painel.' }
    Write-Host ''
    Write-Host 'Como usar quando o Windows não iniciar:' -ForegroundColor DarkCyan
    Write-Host '  1. Tela azul "Escolha uma opção" > Solucionar problemas > Opções avançadas > Prompt de Comando.'
    Write-Host '     (Se ela não aparecer, ligue e desligue o PC 3 vezes durante o logo do Windows.)'
    Write-Host '  2. Digite  C:\PainelTI\RECUPERAR   (se não achar:  D:\PainelTI\RECUPERAR)'
    Write-Host '  3. Comece salvando os arquivos do usuário (opção 1).'
    Write-Host ''
    Write-Host 'Opções: salvar arquivos, destravar BitLocker, reparar a inicialização, desfazer ou remover atualização,'
    Write-Host 'remover driver, ponto de restauração, modo de segurança, chkdsk, SFC e DISM.'
    $bl = try { Get-BitLockerVolume -MountPoint $env:SystemDrive -ErrorAction Stop } catch { $null }
    if ($bl -and "$($bl.ProtectionStatus)" -eq 'On') {
        Write-Host ''
        Aviso 'Este disco tem BitLocker: na recuperação vai ser pedida a chave de recuperação.'
        Write-Host '     Confira em "Situação do BitLocker" se a chave está guardada no Entra ID.'
    }
    Write-Host ''
    Write-Host 'Guarde também uma cópia no pendrive da TI (pasta completa do painel): se o disco estiver'
    Write-Host 'danificado ou com BitLocker sem a chave, a cópia do PC fica inacessível.'
    Escrever-Log 'Consultou a ferramenta de emergência'
}

# ---------- WMI, apps da Loja e menu Iniciar ----------

$WinMgmt = Join-Path $env:SystemRoot 'System32\wbem\WinMgmt.exe'

# Consultas básicas em partes diferentes do WMI. Devolve as que falharam (vazio = tudo funcionando).
function Testar-WMI {
    $testes = @(
        @('Sistema', { Get-CimInstance Win32_OperatingSystem -OperationTimeoutSec 20 -ErrorAction Stop }),
        @('Computador', { Get-CimInstance Win32_ComputerSystem -OperationTimeoutSec 20 -ErrorAction Stop }),
        @('Disco', { Get-CimInstance Win32_LogicalDisk -OperationTimeoutSec 20 -ErrorAction Stop }),
        @('Registro', { Get-CimClass -Namespace root\default -ClassName StdRegProv -OperationTimeoutSec 20 -ErrorAction Stop }),
        @('Rede', { Get-CimClass -Namespace root\StandardCimv2 -ClassName MSFT_NetAdapter -OperationTimeoutSec 20 -ErrorAction Stop })
    )
    foreach ($t in $testes) {
        $erro = $null
        try { if (-not (& $t[1])) { $erro = 'não devolveu nada' } } catch { $erro = $_.Exception.Message.Trim() }
        if ($erro) { [pscustomobject]@{ Nome = $t[0]; Erro = $erro } }
    }
}

# Roda o WinMgmt.exe com limite de tempo (com o WMI travado, ele pode não terminar nunca).
# O texto muda com o idioma do Windows: devolve o código e o texto.
function Executar-WinMgmt([string]$parametros, [int]$segundos = 120) {
    $info = New-Object Diagnostics.ProcessStartInfo $WinMgmt, $parametros
    $info.UseShellExecute = $false
    $info.CreateNoWindow = $true
    $info.RedirectStandardOutput = $true
    $info.RedirectStandardError = $true
    try { $proc = [Diagnostics.Process]::Start($info) } catch { return [pscustomobject]@{ Codigo = -1; Texto = $_.Exception.Message } }
    $saida = $proc.StandardOutput.ReadToEndAsync()
    $erros = $proc.StandardError.ReadToEndAsync()
    if (-not $proc.WaitForExit($segundos * 1000)) {
        try { $proc.Kill() } catch {}
        return [pscustomobject]@{ Codigo = -1; Texto = "sem resposta em $segundos segundos" }
    }
    return [pscustomobject]@{ Codigo = $proc.ExitCode; Texto = "$($saida.Result) $($erros.Result)".Trim() }
}

function Verificar-RepositorioWMI {
    $r = Executar-WinMgmt '/verifyrepository'
    $ok = $r.Codigo -eq 0 -and $r.Texto -notmatch 'inconsist|not consistent|n.o .{0,12}consistente|0x8'
    [pscustomobject]@{ Ok = $ok; Texto = $r.Texto }
}

# Para os serviços que dependem do WMI, roda o reparo e liga de volta os que estavam ligados.
function Reparar-RepositorioWMI([string]$modo) {
    $dependentes = @((Get-Service Winmgmt).DependentServices | Where-Object Status -eq 'Running')
    foreach ($d in $dependentes) { Stop-Service -Name $d.Name -Force -ErrorAction SilentlyContinue -WarningAction SilentlyContinue }
    try { return (Executar-WinMgmt $modo 600) }
    finally {
        Start-Service Winmgmt -ErrorAction SilentlyContinue
        foreach ($d in $dependentes) { Start-Service -Name $d.Name -ErrorAction SilentlyContinue -WarningAction SilentlyContinue }
    }
}

# Depois de mexer no serviço, o WMI demora alguns segundos para responder: tenta 3 vezes.
function Resultado-WMI {
    $falhas = @()
    foreach ($i in 1..3) {
        Start-Sleep -Seconds 5
        $falhas = @(Testar-WMI)
        if (-not $falhas.Count) { break }
    }
    $rep = Verificar-RepositorioWMI
    Limpar-Linha
    if (-not $falhas.Count -and $rep.Ok) { Ok 'WMI funcionando e repositório consistente.'; return $true }
    foreach ($f in $falhas) { Erro "$($f.Nome): $($f.Erro)" }
    if (-not $rep.Ok) { Aviso "Repositório: $($rep.Texto)" }
    return $false
}

function Reparar-WMI {
    Titulo 'Reparar o WMI'
    Write-Host 'O WMI é de onde o Windows e os programas tiram as informações do PC. Com defeito, falham o inventário,'
    Write-Host 'o antivírus, o Intune, as políticas da empresa e várias opções deste painel.'
    Iniciar-Etapas 2
    Etapa 'Testando as consultas do WMI...'
    $servico = Get-Service Winmgmt -ErrorAction SilentlyContinue
    if (-not $servico) { Erro 'O serviço do WMI (Winmgmt) não existe neste Windows: rode o DISM e depois o SFC.'; return }
    $falhas = @(Testar-WMI)
    Etapa 'Verificando o repositório...'
    $rep = Verificar-RepositorioWMI
    Limpar-Linha
    Write-Host ''
    Write-Host "  Serviço:     $(if ($servico.StartType -eq 'Disabled') { 'DESATIVADO' } elseif ($servico.Status -eq 'Running') { 'ligado' } else { "$($servico.Status)" })"
    Write-Host "  Consultas:   $(if ($falhas.Count) { "$($falhas.Count) com erro" } else { 'todas funcionando' })"
    Write-Host "  Repositório: $($rep.Texto)"
    foreach ($f in $falhas) { Erro "$($f.Nome): $($f.Erro)" }
    $bom = -not $falhas.Count -and $rep.Ok
    if ($bom) { Ok 'O WMI está respondendo bem: não precisa de reparo.' }
    else { Aviso 'O WMI tem problema. Comece pela opção 1 e só avance se não resolver.' }
    Escrever-Log "WMI: $($falhas.Count) consulta(s) com erro, repositório $(if ($rep.Ok) { 'consistente' } else { 'com problema' })"
    if ($script:Automatico) { return }

    Write-Host ''
    Write-Host '  [1] Reiniciar o WMI (menos de 1 minuto)'
    Write-Host '  [2] Reparar o repositório, mantendo os dados (1 a 5 minutos)'
    Write-Host '  [3] Zerar o repositório: último recurso (2 a 10 minutos)'
    Write-Host '  [0] Voltar'
    $op = "$(Read-Host 'Escolha')".Trim()
    if ($op -notin '1', '2', '3') { return }
    if ($servico.StartType -eq 'Disabled') {
        if (-not (Confirmar 'O serviço do WMI está desativado. Voltar para automático?')) { return }
        try { Set-Service Winmgmt -StartupType Automatic -ErrorAction Stop } catch { Erro "Não consegui: $($_.Exception.Message)"; return }
    }

    if ($op -eq '1') {
        Iniciar-Etapas 2
        Etapa 'Reiniciando o WMI e os serviços que dependem dele...'
        $dependentes = @((Get-Service Winmgmt).DependentServices | Where-Object Status -eq 'Running')
        $erroServico = $null
        try { Restart-Service Winmgmt -Force -ErrorAction Stop -WarningAction SilentlyContinue } catch { $erroServico = $_.Exception.Message }
        Start-Service Winmgmt -ErrorAction SilentlyContinue
        foreach ($d in $dependentes) { Start-Service -Name $d.Name -ErrorAction SilentlyContinue -WarningAction SilentlyContinue }
        Etapa 'Testando de novo...'
        $ok = Resultado-WMI
        if ($erroServico) { Aviso "O serviço não reiniciou: $erroServico" }
        if (-not $ok) { Write-Host 'Reinicie o PC. Se continuar, use a opção 2.' }
        Escrever-Log "WMI: serviço reiniciado (ok: $($ok -and -not $erroServico))"
        return
    }

    if ($op -eq '3') {
        # Em servidores, zerar o WMI pode derrubar Hyper-V, cluster e outros papéis.
        if ((Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\ProductOptions' -ErrorAction SilentlyContinue).ProductType -ne 'WinNT') {
            Erro 'Este PC é um servidor: zerar o WMI pode derrubar serviços dele. Opção bloqueada.'; return
        }
        Write-Host ''
        Write-Host 'ATENÇÃO: o WMI volta ao estado inicial do Windows. Programas que registram dados nele (antivírus,' -ForegroundColor Red
        Write-Host 'gerenciamento da empresa como SCCM, monitoramento) podem precisar ser reparados ou reinstalados.' -ForegroundColor Red
        if ($bom) { Aviso 'O WMI deste PC está respondendo bem: zerar não deve ajudar e pode causar problemas.' }
        if ((Read-Host 'Para confirmar, digite ZERAR').Trim() -cne 'ZERAR') { Aviso 'Cancelado.'; return }
    } elseif (-not (Confirmar 'Reparar o repositório do WMI?')) { return }

    Iniciar-Etapas 3
    Etapa 'Guardando uma cópia do repositório...'
    $copia = Join-Path $PastaTI ('WMI_{0:yyyy-MM-dd_HHmmss}.rep' -f (Get-Date))
    $b = Executar-WinMgmt "/backup `"$copia`""
    if ($b.Codigo -ne 0 -or -not (Test-Path -LiteralPath $copia)) {
        Aviso "Não consegui guardar a cópia: $($b.Texto)"
        if (-not (Confirmar 'Continuar sem cópia? (normal quando o repositório já está corrompido)')) { return }
        $copia = $null
    }
    Etapa $(if ($op -eq '2') { 'Reparando o repositório...' } else { 'Zerando o repositório...' })
    $r = Reparar-RepositorioWMI $(if ($op -eq '2') { '/salvagerepository' } else { '/resetrepository' })
    Etapa 'Testando de novo...'
    $ok = Resultado-WMI
    if ($r.Texto) { Write-Host "Resposta do Windows: $($r.Texto)" }
    if ($copia) { Write-Host "Cópia do repositório anterior: $copia" }
    if ($r.Codigo -ne 0) { Aviso 'O Windows não concluiu o reparo (costuma ser um serviço usando o WMI). Reinicie o PC e tente de novo logo ao entrar.' }
    elseif ($ok) { Write-Host 'Reinicie o PC para os programas voltarem a usar o WMI.' }
    elseif ($op -eq '2') { Write-Host 'Reinicie o PC e teste. Se continuar: rode o DISM e depois o SFC e, por último, a opção 3.' }
    else { Write-Host 'Reinicie o PC e rode o DISM e depois o SFC.' }
    Escrever-Log "WMI: $(if ($op -eq '2') { 'repositório reparado' } else { 'repositório zerado' }) (código $($r.Codigo), ok: $ok)"
}

# Usuário logado para os reparos que rodam na sessão dele. Sem o WMI não dá nem para saber quem é.
function Usuario-ParaReparo {
    try { $null = Get-CimInstance Win32_ComputerSystem -OperationTimeoutSec 20 -ErrorAction Stop }
    catch { Erro 'O WMI deste PC está com defeito, e este reparo depende dele. Use antes a opção "Reparar o WMI".'; return $null }
    $usuario = Obter-UsuarioLogado
    if ($usuario -and $usuario.Sid) { return $usuario }
    Erro 'Nenhum usuário logado identificado. Peça para a pessoa entrar no Windows.'
    return $null
}

# Roda um comando como o usuário logado e devolve as linhas que ele gravar com a função Dizer.
# Codigo = $null quando não rodou ou passou do tempo (as linhas gravadas até ali vêm mesmo assim).
function Executar-ComRelatorio($usuario, [string]$comando, [int]$segundos) {
    $arq = Join-Path $env:SystemRoot ('Temp\PainelTI_{0}.txt' -f [guid]::NewGuid())
    $inicio = '$ProgressPreference = "SilentlyContinue"; function Dizer($t) { [IO.File]::AppendAllText("ARQUIVO_SAIDA", "$t`r`n", (New-Object Text.UTF8Encoding $false)) }'.Replace('ARQUIVO_SAIDA', $arq)
    try {
        $codigo = Executar-ComoUsuario $usuario ($inicio + "`r`n" + $comando) $segundos
        $linhas = @(if (Test-Path -LiteralPath $arq) { Get-Content -LiteralPath $arq -Encoding UTF8 })
        return [pscustomobject]@{ Codigo = $codigo; Linhas = $linhas }
    } finally { Remove-Item -LiteralPath $arq -Force -ErrorAction SilentlyContinue }
}

# Apps que vêm com o Windows: nome, pacote, código na Loja e compilação mínima do Windows.
$AppsWindows = @(
    @('Microsoft Store', 'Microsoft.WindowsStore', '9WZDNCRFJBMP', 0),
    @('Instalador de Aplicativo (winget)', 'Microsoft.DesktopAppInstaller', '9NBLGGH4NNS1', 0),
    @('Calculadora', 'Microsoft.WindowsCalculator', '9WZDNCRFHVN5', 0),
    @('Fotos', 'Microsoft.Windows.Photos', '9WZDNCRFJBH4', 0),
    @('Câmera', 'Microsoft.WindowsCamera', '9WZDNCRFJBBG', 0),
    @('Ferramenta de Captura', 'Microsoft.ScreenSketch', '9MZ95KL8MR0L', 0),
    @('Notas Autoadesivas', 'Microsoft.MicrosoftStickyNotes', '9NBLGGH4QGHW', 0),
    @('Gravador de Som', 'Microsoft.WindowsSoundRecorder', '9WZDNCRFHWKN', 0),
    @('Relógio e Alarmes', 'Microsoft.WindowsAlarms', '9WZDNCRFJ3PR', 0),
    @('Bloco de Notas', 'Microsoft.WindowsNotepad', '9MSMLRH6LZF3', 22000),
    @('Paint', 'Microsoft.Paint', '9PCFS5B6T72H', 22000),
    @('Terminal', 'Microsoft.WindowsTerminal', '9N0DX20HK701', 22000)
)

# Apps da lista acima que o usuário não tem.
function Apps-Faltando($usuario) {
    $instalados = @(Get-AppxPackage -User $usuario.Sid -ErrorAction Stop | ForEach-Object Name)
    if (-not $instalados.Count) { throw 'o Windows não devolveu a lista de apps do usuário' }
    $compilacao = [Environment]::OSVersion.Version.Build
    foreach ($a in $AppsWindows) {
        if ($compilacao -ge $a[3] -and $a[1] -notin $instalados) { [pscustomobject]@{ Nome = $a[0]; Pacote = $a[1]; Loja = $a[2] } }
    }
}

function Reinstalar-AppsLoja {
    Titulo 'Reparar ou reinstalar os apps da Loja'
    $usuario = Usuario-ParaReparo
    if (-not $usuario) { return }
    Write-Host "Usuário: $($usuario.Nome)"
    Write-Host ''
    Write-Host '  [1] Limpar o cache da Loja: ela não abre ou não baixa (menos de 2 minutos)'
    Write-Host '  [2] Reparar todos os apps do usuário: apps que não abrem (2 a 8 minutos)'
    Write-Host '  [3] Reinstalar apps do Windows que faltam: Loja, Calculadora, Fotos, Captura... (1 a 15 minutos)'
    Write-Host '  [0] Voltar'
    switch ("$(Read-Host 'Escolha')".Trim()) {
        '1' {
            Aviso 'A Loja será fechada e abre sozinha no fim.'
            if (-not (Confirmar 'Começar agora')) { return }
            Iniciar-Etapas 1
            Etapa 'Limpando o cache da Loja...'
            $r = Executar-ComoUsuario $usuario 'try { $p = Start-Process wsreset.exe -PassThru -ErrorAction Stop; if (-not $p.WaitForExit(80000)) { exit 2 } } catch { exit 1 }' 100
            if ($r -eq 0) { Ok 'Cache da Loja limpo.' }
            else { Aviso 'Não consegui confirmar a limpeza. Se a Loja não abrir, aperte Win+R na tela da pessoa e digite wsreset.exe' }
            Escrever-Log "Loja: cache limpo para $($usuario.Nome) (código $r)"
        }
        '2' {
            Write-Host 'Registra de novo os apps já instalados. Dados e logins dos apps são mantidos.'
            Aviso 'Peça para fechar os apps abertos: os que estiverem em uso são pulados.'
            if (-not (Confirmar 'Começar agora')) { return }
            Iniciar-Etapas 1
            Etapa 'Reparando os apps (até 8 minutos, não feche a janela)...'
            $r = Executar-ComRelatorio $usuario @'
foreach ($p in @(Get-AppxPackage | Where-Object { $_.InstallLocation -and -not $_.IsFramework -and "$($_.SignatureKind)" -ne 'System' })) {
    try { Add-AppxPackage -DisableDevelopmentMode -Register "$($p.InstallLocation)\AppxManifest.xml" -ErrorAction Stop; Dizer "OK|$($p.Name)" }
    catch {
        $m = "$($_.Exception.Message)"
        if ($m -match '0x80073D02') { Dizer "USO|$($p.Name)" }
        elseif ($m -match '0x80073D06') { Dizer "OK|$($p.Name)" }
        else { Dizer "ERRO|$($p.Name)|$(($m -split "`n")[0].Trim())" }
    }
}
Dizer 'FIM'
'@ 500
            Limpar-Linha
            $feitos = @($r.Linhas -like 'OK|*').Count
            $emUso = @($r.Linhas -like 'USO|*' | ForEach-Object { $_.Split('|')[1] })
            $erros = @($r.Linhas -like 'ERRO|*')
            if (-not $r.Linhas.Count) { Erro 'Não consegui rodar na sessão do usuário. Confira se a pessoa está com a conta aberta.'; return }
            Ok "$feitos app(s) reparado(s)."
            if ($emUso.Count) { Aviso "Em uso, não reparados: $($emUso -join ', '). Feche e rode de novo se algum deles for o problema." }
            foreach ($e in $erros | Select-Object -First 10) { $c = $e.Split('|', 3); Erro "$($c[1]): $($c[2])" }
            if ('FIM' -notin $r.Linhas) { Aviso 'O tempo acabou no meio do reparo: rode de novo até o fim, para nenhum app ficar pela metade.' }
            Escrever-Log "Apps da Loja: $feitos reparado(s), $($emUso.Count) em uso, $($erros.Count) com erro ($($usuario.Nome))"
        }
        '3' {
            $paginaAberta = $false
            $faltam = @(Apps-Faltando $usuario)
            if (-not $faltam.Count) { Ok 'Nenhum app básico do Windows está faltando.'; return }
            Write-Host ''
            Write-Host 'Faltando para este usuário (a empresa pode ter removido alguns de propósito):'
            $i = 0
            foreach ($f in $faltam) { $i++; Write-Host ('  {0,2}. {1}' -f $i, $f.Nome) }
            $r = "$(Read-Host 'Números a reinstalar, separados por vírgula (T = todos, Enter volta)')".Trim()
            if (-not $r) { return }
            $escolhidos = if ($r -match '^[tT]$') { $faltam } else {
                @($r -split '[,; ]+' | Where-Object { $_ -match '^\d{1,3}$' -and [int]$_ -ge 1 -and [int]$_ -le $faltam.Count } | Select-Object -Unique | ForEach-Object { $faltam[[int]$_ - 1] })
            }
            $escolhidos = @($escolhidos)
            if (-not $escolhidos.Count) { Aviso 'Nenhum número válido.'; return }

            # 1ª tentativa, sem internet: o app pode estar no PC (outro usuário tem) e só faltar o registro.
            Iniciar-Etapas 1
            Etapa 'Procurando os apps neste PC...'
            $nomes = ($escolhidos | ForEach-Object { "'$($_.Pacote)_8wekyb3d8bbwe'" }) -join ', '
            Executar-ComoUsuario $usuario "foreach (`$f in $nomes) { try { Add-AppxPackage -RegisterByFamilyName -MainPackage `$f -ErrorAction Stop } catch {} }" 120 | Out-Null
            Limpar-Linha
            $restam = @(Apps-Faltando $usuario | Where-Object { $_.Pacote -in $escolhidos.Pacote })

            # 2ª tentativa: baixar da Loja. A própria Loja volta pelo "wsreset -i"; os outros, pelo winget.
            if ($restam.Count) {
                Write-Host "Precisa baixar: $($restam.Nome -join ', ')"
                if (Confirmar-Internet '1 a 10 minutos') {
                    Iniciar-Etapas $restam.Count
                    foreach ($a in $restam) {
                        Etapa "Baixando $($a.Nome)..."
                        if ($a.Pacote -eq 'Microsoft.WindowsStore') {
                            Executar-ComoUsuario $usuario 'Start-Process wsreset.exe -ArgumentList "-i"' 30 | Out-Null
                            # Instala em segundo plano: espera aparecer.
                            $limite = (Get-Date).AddMinutes(3)
                            while ((Get-Date) -lt $limite) {
                                Start-Sleep -Seconds 5
                                try { if (-not @(Apps-Faltando $usuario | Where-Object Pacote -eq $a.Pacote).Count) { break } } catch {}
                            }
                        } elseif ($a.Pacote -eq 'Microsoft.DesktopAppInstaller') {
                            # O winget faz parte deste app e não instala a si mesmo: abre a página dele na Loja.
                            Executar-ComoUsuario $usuario "Start-Process 'ms-windows-store://pdp/?ProductId=$($a.Loja)'" 30 | Out-Null
                            $paginaAberta = $true
                        } else {
                            $cmd = "& winget.exe install --id $($a.Loja) --source msstore --accept-package-agreements --accept-source-agreements --disable-interactivity --silent; exit `$LASTEXITCODE"
                            Executar-ComoUsuario $usuario $cmd 300 | Out-Null
                        }
                    }
                    Limpar-Linha
                }
            }
            $restam = @(Apps-Faltando $usuario | Where-Object { $_.Pacote -in $escolhidos.Pacote })
            $voltaram = @($escolhidos | Where-Object { $_.Pacote -notin $restam.Pacote })
            if ($voltaram.Count) { Ok "Reinstalado(s): $($voltaram.Nome -join ', ')" }
            if ($restam.Count) {
                Aviso "Ainda faltando: $($restam.Nome -join ', ')"
                if ($paginaAberta) { Write-Host 'A página do Instalador de Aplicativo foi aberta na Loja: clique em Instalar e depois rode esta opção de novo para os outros.' }
                Write-Host 'Pode ser bloqueio da Loja pela empresa, ou o download ainda em andamento. Espere alguns minutos e confira,'
                Write-Host 'ou procure o app pelo nome na Microsoft Store.'
            }
            Escrever-Log "Apps da Loja: $($voltaram.Count) reinstalado(s), $($restam.Count) ainda faltando ($($usuario.Nome))"
        }
    }
}

# Encerra processos do usuário pelo nome, sem tocar nos de outras pessoas conectadas.
function Encerrar-ProcessosDoUsuario($usuario, [string[]]$executaveis) {
    $filtro = ($executaveis | ForEach-Object { "Name = '$_'" }) -join ' OR '
    foreach ($p in @(Get-CimInstance Win32_Process -Filter $filtro -OperationTimeoutSec 20 -ErrorAction SilentlyContinue)) {
        if ((Invoke-CimMethod -InputObject $p -MethodName GetOwnerSid -ErrorAction SilentlyContinue).Sid -eq $usuario.Sid) {
            Stop-Process -Id $p.ProcessId -Force -ErrorAction SilentlyContinue
        }
    }
}

function Explorer-Aberto($usuario) {
    @(Get-CimInstance Win32_Process -Filter "Name = 'explorer.exe'" -OperationTimeoutSec 20 -ErrorAction SilentlyContinue |
        Where-Object { (Invoke-CimMethod -InputObject $_ -MethodName GetOwnerSid -ErrorAction SilentlyContinue).Sid -eq $usuario.Sid }).Count -gt 0
}

# Reinicia barra de tarefas, menu Iniciar e pesquisa do usuário. Devolve $true se o Explorer voltou.
function Reiniciar-Explorer($usuario) {
    Encerrar-ProcessosDoUsuario $usuario 'StartMenuExperienceHost.exe', 'ShellExperienceHost.exe', 'SearchHost.exe', 'SearchApp.exe', 'explorer.exe'
    # O Windows reabre o Explorer sozinho; se não reabrir em 10 s, abre na sessão do usuário.
    $limite = (Get-Date).AddSeconds(10)
    do { Start-Sleep -Seconds 1 } until ((Explorer-Aberto $usuario) -or (Get-Date) -gt $limite)
    if (-not (Explorer-Aberto $usuario)) {
        Executar-ComoUsuario $usuario 'Start-Process explorer.exe' 30 | Out-Null
        Start-Sleep -Seconds 3
    }
    return (Explorer-Aberto $usuario)
}

function Reparar-MenuIniciar {
    Titulo 'Reparar o menu Iniciar'
    $usuario = Usuario-ParaReparo
    if (-not $usuario) { return }
    Write-Host "Usuário: $($usuario.Nome). Comece pela opção 1 e só avance se não resolver."
    Write-Host ''
    Write-Host '  [1] Reiniciar menu Iniciar, pesquisa e barra de tarefas (menos de 1 minuto)'
    Write-Host '  [2] Registrar de novo o menu Iniciar e a pesquisa (1 a 3 minutos)'
    Write-Host '  [3] Voltar os itens fixados ao padrão, só no Windows 11 (menos de 1 minuto)'
    Write-Host '  [0] Voltar'
    $op = "$(Read-Host 'Escolha')".Trim()
    if ($op -notin '1', '2', '3') { return }
    if ($op -eq '3') {
        if ([Environment]::OSVersion.Version.Build -lt 22000) { Aviso 'Esta opção é só para o Windows 11.'; return }
        Aviso 'Os itens fixados no menu Iniciar voltam ao padrão. A lista atual é guardada, não apagada.'
    }
    Aviso 'A barra de tarefas some por alguns segundos e as janelas de pastas abertas são fechadas.'
    if (-not (Confirmar 'Começar agora')) { return }

    Iniciar-Etapas $(if ($op -eq '1') { 1 } else { 2 })
    $linhas = @()
    if ($op -eq '2') {
        Etapa 'Registrando o menu Iniciar e a pesquisa...'
        $r = Executar-ComRelatorio $usuario @'
foreach ($n in 'Microsoft.Windows.StartMenuExperienceHost', 'Microsoft.Windows.ShellExperienceHost', 'Microsoft.Windows.Search', 'MicrosoftWindows.Client.CBS', 'MicrosoftWindows.Client.Core') {
    foreach ($p in @(Get-AppxPackage -Name $n | Where-Object InstallLocation)) {
        try { Add-AppxPackage -DisableDevelopmentMode -ForceTargetApplicationShutdown -Register "$($p.InstallLocation)\AppxManifest.xml" -ErrorAction Stop; Dizer "OK|$n" }
        catch { Dizer "ERRO|$n|$(("$($_.Exception.Message)" -split "`n")[0].Trim())" }
    }
}
Dizer 'FIM'
'@ 180
        $linhas = @($r.Linhas)
    } elseif ($op -eq '3') {
        Etapa 'Guardando a lista de itens fixados...'
        # Renomeia como o próprio usuário. O menu Iniciar reabre sozinho e pode segurar o arquivo: tenta algumas vezes.
        $r = Executar-ComRelatorio $usuario @'
$pasta = Join-Path $env:LOCALAPPDATA 'Packages\Microsoft.Windows.StartMenuExperienceHost_cw5n1h2txyewy\LocalState'
$arq = @('start2.bin', 'start.bin' | ForEach-Object { Join-Path $pasta $_ } | Where-Object { Test-Path -LiteralPath $_ })
if (-not $arq.Count) { Dizer 'NADA'; exit 0 }
$sessao = (Get-Process -Id $PID).SessionId
foreach ($a in $arq) {
    $novo = '{0}.antigo_{1:yyyyMMdd_HHmmss}' -f (Split-Path $a -Leaf), (Get-Date)
    $feito = $false
    foreach ($i in 1..10) {
        Get-Process StartMenuExperienceHost -ErrorAction SilentlyContinue | Where-Object SessionId -eq $sessao | Stop-Process -Force -ErrorAction SilentlyContinue
        try { Rename-Item -LiteralPath $a -NewName $novo -ErrorAction Stop; $feito = $true; break } catch { Start-Sleep -Milliseconds 300 }
    }
    if ($feito) { Dizer "OK|$novo" } else { Dizer "ERRO|$(Split-Path $a -Leaf)|arquivo em uso" }
}
Dizer "PASTA|$pasta"
'@ 60
        $linhas = @($r.Linhas)
    }
    Etapa 'Reiniciando a barra de tarefas...'
    $voltou = Reiniciar-Explorer $usuario
    Limpar-Linha

    $feitos = @($linhas -like 'OK|*')
    $erros = @($linhas -like 'ERRO|*')
    foreach ($e in $erros) { $c = $e.Split('|', 3); Erro "$($c[1]): $($c[2])" }
    if ($op -ne '1' -and -not $linhas.Count) { Erro 'Não consegui rodar na sessão do usuário: só reiniciei a barra de tarefas.' }
    elseif ($op -eq '2' -and 'FIM' -notin $linhas) { Aviso 'O registro não terminou a tempo: rode de novo.' }
    elseif ($op -eq '3' -and 'NADA' -in $linhas) { Aviso 'Não havia lista de itens fixados para trocar.' }
    elseif ($feitos.Count) {
        Ok $(if ($op -eq '2') { "$($feitos.Count) componente(s) registrado(s) de novo." } else { 'Itens fixados voltaram ao padrão.' })
        if ($op -eq '3') { Write-Host "Lista antiga guardada em: $(@($linhas -like 'PASTA|*' | ForEach-Object { $_.Split('|', 2)[1] }) -join '')" }
    }
    if ($voltou) { Ok 'Barra de tarefas reiniciada. Peça para testar o menu Iniciar.' }
    else { Erro 'A barra de tarefas não voltou. Na tela da pessoa: Ctrl+Shift+Esc > Executar nova tarefa > explorer.exe' }
    Write-Host $(switch ($op) {
        '1' { 'Se continuar, use a opção 2.' }
        default { 'Se continuar: reinicie o PC e rode o DISM e depois o SFC. Se for só com esta pessoa, use "Perfis de usuário" > Recriar perfil.' }
    })
    Escrever-Log "Menu Iniciar: opção $op para $($usuario.Nome) ($($feitos.Count) ok, $($erros.Count) com erro, explorer: $voltou)"
}

# ---------- Tela azul ----------

# Códigos de tela azul mais comuns: nome técnico e causa provável (em ordem de frequência).
$CodigosTelaAzul = @{
    '0x0000000A' = @('IRQL_NOT_LESS_OR_EQUAL', 'Driver com defeito ou memória RAM com problema.')
    '0x00000019' = @('BAD_POOL_HEADER', 'Driver ou antivírus de terceiros.')
    '0x0000001A' = @('MEMORY_MANAGEMENT', 'Memória RAM com defeito (teste a memória) ou driver.')
    '0x0000001E' = @('KMODE_EXCEPTION_NOT_HANDLED', 'Driver com defeito.')
    '0x00000024' = @('NTFS_FILE_SYSTEM', 'Disco com erro: rode o chkdsk e veja a saúde do disco.')
    '0x0000003B' = @('SYSTEM_SERVICE_EXCEPTION', 'Driver (vídeo, antivírus ou VPN) ou arquivo do Windows corrompido.')
    '0x00000050' = @('PAGE_FAULT_IN_NONPAGED_AREA', 'Memória RAM, driver ou antivírus de terceiros.')
    '0x0000007A' = @('KERNEL_DATA_INPAGE_ERROR', 'Disco ou cabo do disco com problema.')
    '0x0000007B' = @('INACCESSIBLE_BOOT_DEVICE', 'Windows não acha o disco: modo do disco na BIOS (AHCI/RAID/VMD) ou driver de armazenamento.')
    '0x0000007E' = @('SYSTEM_THREAD_EXCEPTION_NOT_HANDLED', 'Driver com defeito (muito comum com vídeo).')
    '0x0000008E' = @('KERNEL_MODE_EXCEPTION_NOT_HANDLED', 'Driver com defeito ou memória RAM.')
    '0x0000009C' = @('MACHINE_CHECK_EXCEPTION', 'Hardware: processador, memória, temperatura ou fonte.')
    '0x0000009F' = @('DRIVER_POWER_STATE_FAILURE', 'Driver que falha ao suspender/hibernar (rede, Wi-Fi, vídeo, USB, dock).')
    '0x000000A0' = @('INTERNAL_POWER_ERROR', 'Gerenciamento de energia: BIOS ou driver de chipset desatualizado.')
    '0x000000BE' = @('ATTEMPTED_WRITE_TO_READONLY_MEMORY', 'Driver com defeito.')
    '0x000000C2' = @('BAD_POOL_CALLER', 'Driver ou antivírus de terceiros.')
    '0x000000C4' = @('DRIVER_VERIFIER_DETECTED_VIOLATION', 'O Verificador de Drivers está ligado e pegou um driver com defeito.')
    '0x000000C5' = @('DRIVER_CORRUPTED_EXPOOL', 'Driver com defeito.')
    '0x000000D1' = @('DRIVER_IRQL_NOT_LESS_OR_EQUAL', 'Driver com defeito (muito comum: rede/Wi-Fi, VPN, antivírus).')
    '0x000000E2' = @('MANUALLY_INITIATED_CRASH', 'Tela azul provocada de propósito (teclado ou ferramenta).')
    '0x000000EF' = @('CRITICAL_PROCESS_DIED', 'Arquivos do Windows ou disco: rode DISM, SFC e chkdsk.')
    '0x000000F4' = @('CRITICAL_OBJECT_TERMINATION', 'Disco ou cabo com problema.')
    '0x000000FC' = @('ATTEMPTED_EXECUTE_OF_NOEXECUTE_MEMORY', 'Driver com defeito.')
    '0x00000101' = @('CLOCK_WATCHDOG_TIMEOUT', 'Processador ou BIOS: atualize a BIOS e desfaça overclock.')
    '0x00000109' = @('CRITICAL_STRUCTURE_CORRUPTION', 'Memória RAM ou driver.')
    '0x00000116' = @('VIDEO_TDR_FAILURE', 'Placa ou driver de vídeo.')
    '0x00000117' = @('VIDEO_TDR_TIMEOUT_DETECTED', 'Placa ou driver de vídeo.')
    '0x00000119' = @('VIDEO_SCHEDULER_INTERNAL_ERROR', 'Driver de vídeo.')
    '0x00000124' = @('WHEA_UNCORRECTABLE_ERROR', 'Hardware: processador, memória, temperatura, fonte ou BIOS.')
    '0x00000133' = @('DPC_WATCHDOG_VIOLATION', 'Driver de armazenamento ou firmware do SSD desatualizado.')
    '0x00000139' = @('KERNEL_SECURITY_CHECK_FAILURE', 'Driver com defeito ou memória RAM.')
    '0x0000013A' = @('KERNEL_MODE_HEAP_CORRUPTION', 'Driver com defeito.')
    '0x00000154' = @('UNEXPECTED_STORE_EXCEPTION', 'Disco/SSD com problema ou antivírus de terceiros.')
    '0x000001CA' = @('SYNTHETIC_WATCHDOG_TIMEOUT', 'Sistema travado: driver ou hardware.')
}

# Lê o código e os parâmetros da tela azul no cabeçalho do arquivo .dmp (sem depurador).
function Ler-Dump([string]$arquivo) {
    try {
        $fs = [IO.File]::Open($arquivo, 'Open', 'Read', 'ReadWrite')
        try { $buf = New-Object byte[] 0x60; $lidos = $fs.Read($buf, 0, $buf.Length) } finally { $fs.Close() }
        if ($lidos -lt 0x60) { return $null }
        $assinatura = [Text.Encoding]::ASCII.GetString($buf, 0, 8)
        if ($assinatura -eq 'PAGEDU64') {
            $codigo = [BitConverter]::ToUInt32($buf, 0x38)
            $params = 0..3 | ForEach-Object { '0x{0:X}' -f [BitConverter]::ToUInt64($buf, 0x40 + 8 * $_) }
        } elseif ($assinatura -eq 'PAGEDUMP') {
            $codigo = [BitConverter]::ToUInt32($buf, 0x28)
            $params = 0..3 | ForEach-Object { '0x{0:X}' -f [BitConverter]::ToUInt32($buf, 0x2C + 4 * $_) }
        } else { return $null }
        return [pscustomobject]@{ Codigo = Nome-CodigoTelaAzul $codigo; Parametros = ($params -join ', ') }
    } catch { return $null }
}

# 0x1000007E e similares são o mesmo erro que 0x7E: tira o bit 0x10000000.
function Nome-CodigoTelaAzul($codigo) {
    $n = [uint32]$codigo
    if ($n -band 0x10000000) { $n = $n -bxor 0x10000000 }
    return ('0x{0:X8}' -f $n)
}

function Descrever-CodigoTelaAzul([string]$codigo) {
    $info = $CodigosTelaAzul[$codigo]
    if ($info) { return [pscustomobject]@{ Nome = $info[0]; Causa = $info[1] } }
    return [pscustomobject]@{ Nome = 'código pouco comum'; Causa = "Pesquise o código $codigo junto com o modelo do PC." }
}

# Depurador da Microsoft (kd.exe): vem no WinDbg (winget install Microsoft.WinDbg) ou no SDK do Windows.
function Obter-Depurador {
    $arq = if ($env:PROCESSOR_ARCHITECTURE -eq 'ARM64') { 'arm64' } else { 'amd64' }
    $candidatos = @()
    try {
        $pacote = Get-AppxPackage -AllUsers -Name Microsoft.WinDbg -ErrorAction Stop | Sort-Object { [version]$_.Version } -Descending | Select-Object -First 1
        if ($pacote -and $pacote.InstallLocation) { $candidatos += Join-Path $pacote.InstallLocation "$arq\kd.exe" }
    } catch {}
    $kits = if ($arq -eq 'arm64') { 'arm64' } else { 'x64' }
    $candidatos += "${env:ProgramFiles(x86)}\Windows Kits\10\Debuggers\$kits\kd.exe", "$env:ProgramFiles\Windows Kits\10\Debuggers\$kits\kd.exe"
    foreach ($c in $candidatos) { if ($c -and (Test-Path -LiteralPath $c)) { return $c } }
    return $null
}

# winget instalado para todo o PC (o admin não lista a pasta WindowsApps: confirma rodando --version).
function Obter-Winget {
    $candidatos = @()
    try {
        $pacotes = Get-AppxPackage -AllUsers -Name Microsoft.DesktopAppInstaller -ErrorAction Stop | Sort-Object { [version]$_.Version } -Descending
        $candidatos += @($pacotes | Where-Object InstallLocation | ForEach-Object { Join-Path $_.InstallLocation 'winget.exe' })
    } catch {}
    $candidatos += @(Get-Command winget.exe -ErrorAction SilentlyContinue | ForEach-Object Source)
    foreach ($c in $candidatos) {
        try { $null = & $c --version 2>$null; if ($LASTEXITCODE -eq 0) { return $c } } catch {}
    }
    return $null
}

# Analisa um .dmp com o kd.exe (!analyze -v). Devolve o texto completo e o driver culpado.
function Analisar-ComDepurador([string]$kd, [string]$dump) {
    $simbolos = Join-Path $PastaTI 'Simbolos'
    $saida = (& $kd -z $dump -y "srv*$simbolos*https://msdl.microsoft.com/download/symbols" -c '!analyze -v; q' 2>&1 | Out-String)
    $campos = @{}
    foreach ($m in [regex]::Matches($saida, '(?m)^\s*(MODULE_NAME|IMAGE_NAME|PROCESS_NAME|BUGCHECK_CODE|FAILURE_BUCKET_ID)\s*:\s*(\S.*?)\s*$')) {
        if (-not $campos.ContainsKey($m.Groups[1].Value)) { $campos[$m.Groups[1].Value] = $m.Groups[2].Value }
    }
    return [pscustomobject]@{ Texto = $saida; Campos = $campos }
}

# Quem fez um driver (.sys) e qual a versão, para saber o que atualizar.
function Descrever-Driver([string]$imagem) {
    $nome = [IO.Path]::GetFileName($imagem)
    $caminho = Join-Path $env:SystemRoot "System32\drivers\$nome"
    if (-not (Test-Path -LiteralPath $caminho)) {
        $d = Get-CimInstance Win32_SystemDriver -ErrorAction SilentlyContinue | Where-Object { $_.PathName -like "*\$nome" } | Select-Object -First 1
        if ($d) { $caminho = $d.PathName -replace '^\\\?\?\\', '' -replace '^\\SystemRoot', $env:SystemRoot }
    }
    if (-not (Test-Path -LiteralPath $caminho)) { return "$nome (arquivo não encontrado neste PC)" }
    $v = (Get-Item -LiteralPath $caminho).VersionInfo
    return ('{0} - {1} {2}, versão {3}' -f $nome, $v.CompanyName, $v.FileDescription, $v.FileVersion)
}

function Analise-TelaAzul {
    Titulo 'Análise de tela azul'
    Iniciar-Etapas 3
    Etapa 'Conferindo a gravação de relatórios de tela azul...'
    $controle = Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\CrashControl' -ErrorAction SilentlyContinue
    $gravaDump = $controle -and $controle.CrashDumpEnabled -ne 0
    Etapa 'Procurando os relatórios (.dmp)...'
    $pastaMini = if ($controle.MinidumpDir) { [Environment]::ExpandEnvironmentVariables($controle.MinidumpDir) } else { Join-Path $env:SystemRoot 'Minidump' }
    $dumps = @(Get-ChildItem -LiteralPath $pastaMini -Filter *.dmp -File -ErrorAction SilentlyContinue)
    $memoria = Join-Path $env:SystemRoot 'MEMORY.DMP'
    if (Test-Path -LiteralPath $memoria) { $dumps += Get-Item -LiteralPath $memoria }
    $dumps = @($dumps | Sort-Object LastWriteTime -Descending)
    Etapa 'Lendo o histórico de telas azuis (90 dias)...'
    $eventos = @(Get-WinEvent -FilterHashtable @{ LogName = 'System'; ProviderName = 'Microsoft-Windows-WER-SystemErrorReporting'; Id = 1001; StartTime = (Get-Date).AddDays(-90) } -MaxEvents 100 -ErrorAction SilentlyContinue)
    Limpar-Linha

    if (-not $gravaDump) { Aviso 'O Windows está configurado para NÃO gravar relatório de tela azul: a causa não fica registrada.' }
    $ocorrencias = New-Object System.Collections.Generic.List[object]
    foreach ($d in $dumps) {
        $info = Ler-Dump $d.FullName
        $codigo = if ($info) { $info.Codigo } else { '?' }
        $ocorrencias.Add([pscustomobject]@{ Data = $d.LastWriteTime; Codigo = $codigo; Arquivo = $d.FullName; Parametros = $(if ($info) { $info.Parametros }) })
    }
    # Telas azuis sem .dmp (apagado ou não gravado) ficam só no histórico.
    foreach ($e in $eventos) {
        $texto = "$($e.Properties[0].Value)"
        if ($texto -notmatch '0x([0-9A-Fa-f]{1,8})') { continue }
        $codigo = Nome-CodigoTelaAzul ([Convert]::ToUInt32($Matches[1], 16))
        $jaTem = @($ocorrencias | Where-Object { $_.Codigo -eq $codigo -and [math]::Abs(($_.Data - $e.TimeCreated).TotalMinutes) -lt 30 }).Count
        if (-not $jaTem) { $ocorrencias.Add([pscustomobject]@{ Data = $e.TimeCreated; Codigo = $codigo; Arquivo = '(sem relatório .dmp)'; Parametros = '' }) }
    }
    $ocorrencias = @($ocorrencias | Sort-Object Data -Descending)

    if (-not $ocorrencias.Count) {
        Ok 'Nenhuma tela azul registrada nos últimos 90 dias.'
        Write-Host 'Se o PC desliga ou reinicia sozinho sem tela azul, veja "Eventos críticos" (pode ser fonte, bateria ou temperatura).'
        Escrever-Log 'Tela azul: nenhuma registrada'
        if ($script:Automatico -or $gravaDump) { return }
    } else {
        Write-Host ''
        Write-Host ("{0} tela(s) azul(is) encontrada(s):" -f $ocorrencias.Count)
        foreach ($o in $ocorrencias | Select-Object -First 10) {
            $desc = if ($o.Codigo -eq '?') { [pscustomobject]@{ Nome = 'código não lido (relatório ilegível)' } } else { Descrever-CodigoTelaAzul $o.Codigo }
            Write-Host ('  {0:dd/MM/yyyy HH:mm}  {1}  {2}' -f $o.Data, $o.Codigo, $desc.Nome) -ForegroundColor Yellow
        }
        $porCodigo = @($ocorrencias | Where-Object Codigo -ne '?' | Group-Object Codigo | Sort-Object Count -Descending)
        Write-Host ''
        Write-Host 'Causas prováveis:' -ForegroundColor DarkCyan
        foreach ($g in $porCodigo | Select-Object -First 3) {
            $desc = Descrever-CodigoTelaAzul $g.Name
            Write-Host ("  {0}x {1} ({2}): {3}" -f $g.Count, $desc.Nome, $g.Name, $desc.Causa)
        }
        if ($porCodigo.Count -gt 2) { Write-Host '  Códigos diferentes a cada vez costumam indicar hardware (memória RAM, temperatura ou fonte).' }
        Escrever-Log ("Tela azul: {0} ocorrência(s), mais comum {1}" -f $ocorrencias.Count, $(if ($porCodigo.Count) { $porCodigo[0].Name } else { '?' }))
    }
    if ($script:Automatico) { return }

    $kd = Obter-Depurador
    while ($true) {
        Write-Host ''
        $opcoes = @()
        if ($dumps.Count) { $opcoes += 'A = descobrir o driver culpado (analisa o relatório mais recente)'; $opcoes += 'C = copiar os relatórios para o chamado (.zip)' }
        if (-not $gravaDump) { $opcoes += 'G = ligar a gravação de relatórios de tela azul' }
        if (-not $opcoes.Count) { return }
        foreach ($o in $opcoes) { Write-Host "  $o" }
        $op = (Read-Host 'Escolha (Enter volta)').Trim().ToUpper()
        if (-not $op) { return }
        switch ($op) {
            'A' {
                if (-not $dumps.Count) { Aviso 'Não há relatório .dmp para analisar.'; break }
                if (-not $kd) {
                    Aviso 'Para achar o driver culpado é preciso o depurador da Microsoft (WinDbg, cerca de 100 MB).'
                    if (-not (Confirmar-Internet '2 a 5 minutos para instalar')) { break }
                    $winget = Obter-Winget
                    if (-not $winget) { Erro 'winget não encontrado: instale o WinDbg pela Microsoft Store.'; break }
                    & $winget install --id Microsoft.WinDbg -e --accept-package-agreements --accept-source-agreements --disable-interactivity | Out-Host
                    $kd = Obter-Depurador
                    if (-not $kd) { Erro 'O WinDbg não foi instalado (veja a mensagem acima).'; break }
                    Escrever-Log 'Instalou o WinDbg para analisar tela azul'
                }
                $alvo = $dumps | Where-Object { $_.Name -ne 'MEMORY.DMP' } | Select-Object -First 1
                if (-not $alvo) { $alvo = $dumps[0] }
                Write-Host "Relatório: $($alvo.FullName)"
                if (-not (Confirmar-Internet '1 a 5 minutos (baixa os símbolos da Microsoft na primeira vez)')) { break }
                Iniciar-Etapas 1
                Etapa 'Analisando o relatório com o depurador...'
                $r = Analisar-ComDepurador $kd $alvo.FullName
                Limpar-Linha
                $txt = Join-Path $PastaTI ('TelaAzul_Analise_{0}_{1:yyyy-MM-dd_HHmm}.txt' -f $env:COMPUTERNAME, (Get-Date))
                $r.Texto | Set-Content -LiteralPath $txt -Encoding UTF8
                $imagem = $r.Campos['IMAGE_NAME']
                if ($r.Texto -notmatch 'Bugcheck Analysis') {
                    Erro "O depurador não conseguiu abrir o relatório. Saída em $txt"
                    Write-Host 'Alternativa: abra o WinDbg pelo menu Iniciar, File > Open dump file, e digite !analyze -v'
                    break
                }
                if (-not $imagem) { Aviso "O depurador não apontou um driver. Análise completa em $txt"; break }
                Write-Host ''
                Write-Host 'Resultado da análise:' -ForegroundColor DarkCyan
                Write-Host "  Arquivo culpado: $imagem"
                if ($r.Campos['PROCESS_NAME']) { Write-Host "  Programa em uso na hora: $($r.Campos['PROCESS_NAME'])" }
                if ($r.Campos['FAILURE_BUCKET_ID']) { Write-Host "  Assinatura do erro: $($r.Campos['FAILURE_BUCKET_ID'])" }
                if ($imagem -match '^(ntoskrnl|ntkrnlmp|ntkrnlpa|ntkrpamp|hal|ntfs|memory_corruption)\b') {
                    Write-Host '  O culpado apontado é o próprio Windows: costuma ser memória RAM, disco ou outro driver. Rode o DISM, o SFC e teste a memória.'
                } else {
                    if ($imagem -match '\.sys$') { Write-Host "  Driver: $(Descrever-Driver $imagem)" }
                    Write-Host '  O que fazer: atualize esse driver/programa pelo site do fabricante do PC (ou volte a versão anterior no Gerenciador de Dispositivos).'
                }
                Write-Host "Análise completa salva em $txt"
                Escrever-Log "Tela azul: análise com depurador apontou $imagem"
            }
            'C' {
                $zip = Join-Path $PastaTI ('TelaAzul_{0}_{1:yyyy-MM-dd_HHmm}.zip' -f $env:COMPUTERNAME, (Get-Date))
                # O MEMORY.DMP pode ter vários GB: vai só se não houver minidumps.
                $arquivos = @($dumps | Where-Object { $_.Name -ne 'MEMORY.DMP' })
                if (-not $arquivos.Count) { $arquivos = $dumps }
                $temp = Join-Path $env:TEMP ('PainelTI_dumps_{0}' -f [guid]::NewGuid())
                try {
                    New-Item -ItemType Directory -Path $temp -Force | Out-Null
                    $arquivos | Select-Object -First 10 | ForEach-Object { Copy-Item -LiteralPath $_.FullName -Destination $temp -ErrorAction Stop }
                    Compress-Archive -Path (Join-Path $temp '*') -DestinationPath $zip -Force -ErrorAction Stop
                    Ok "Relatórios compactados em $zip"
                    Start-Process explorer.exe -ArgumentList "/select,`"$zip`""
                    Escrever-Log "Tela azul: relatórios copiados para $zip"
                } catch { Erro "Não consegui compactar: $($_.Exception.Message)" }
                finally { Remove-Item -LiteralPath $temp -Recurse -Force -ErrorAction SilentlyContinue }
            }
            'G' {
                # 7 = despejo automático (padrão do Windows): grava o minidump na próxima tela azul.
                try {
                    Set-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\CrashControl' -Name CrashDumpEnabled -Value 7 -Type DWord -ErrorAction Stop
                    $gravaDump = $true
                    Ok 'Gravação ligada: a próxima tela azul vai gerar o relatório (precisa de arquivo de paginação no C:).'
                    Escrever-Log 'Tela azul: ligou a gravação de relatórios'
                } catch { Erro "Não consegui ligar: $($_.Exception.Message)" }
            }
            default { Aviso 'Opção inválida.' }
        }
    }
}

# ---------- Perfis e contas de usuário ----------

$ChavePerfis = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\ProfileList'

# Perfis do PC com a situação de cada um.
function Listar-Perfis {
    $eu = [Security.Principal.WindowsIdentity]::GetCurrent().User.Value
    foreach ($p in @(Get-CimInstance Win32_UserProfile -ErrorAction SilentlyContinue | Where-Object { -not $_.Special -and $_.SID -like 'S-1-*' })) {
        $nome = try { (New-Object Security.Principal.SecurityIdentifier $p.SID).Translate([Security.Principal.NTAccount]).Value } catch { Split-Path $p.LocalPath -Leaf }
        $problemas = @()
        # Status: 1 = temporário, 8 = corrompido (bits do Win32_UserProfile).
        if ($p.Status -band 1 -or $p.LocalPath -match '\\TEMP(\.\w+)?$') { $problemas += 'TEMPORÁRIO' }
        if ($p.Status -band 8) { $problemas += 'CORROMPIDO' }
        if (Test-Path -LiteralPath "$ChavePerfis\$($p.SID).bak") { $problemas += 'com .bak no registro' }
        if (-not (Test-Path -LiteralPath $p.LocalPath)) { $problemas += 'pasta não existe' }
        [pscustomobject]@{
            Nome = $nome; Sid = $p.SID; Pasta = $p.LocalPath; Carregado = [bool]$p.Loaded
            UltimoUso = $p.LastUseTime; EuMesmo = ($p.SID -eq $eu); Problemas = $problemas
        }
    }
}

function Mostrar-Perfis($perfis) {
    $i = 0
    foreach ($p in $perfis) {
        $i++
        $uso = if ($p.Carregado) { 'em uso agora' } elseif ($p.UltimoUso) { 'último uso {0:dd/MM/yyyy}' -f $p.UltimoUso } else { 'sem data de uso' }
        $cor = if ($p.Problemas.Count) { 'Yellow' } else { 'Gray' }
        Write-Host ('  {0,2}. {1}  ({2}, {3}){4}' -f $i, $p.Nome, $p.Pasta, $uso, $(if ($p.Problemas.Count) { '  <- ' + ($p.Problemas -join ', ') } else { '' })) -ForegroundColor $cor
    }
}

function Escolher-Perfil($perfis, [string]$pergunta) {
    $r = (Read-Host $pergunta).Trim()
    if ($r -match '^\d+$' -and [int]$r -ge 1 -and [int]$r -le @($perfis).Count) { return @($perfis)[[int]$r - 1] }
    if ($r) { Aviso 'Opção inválida.' }
    return $null
}

# Volta o perfil verdadeiro quando o Windows entra com perfil temporário (chave SID.bak no registro).
function Corrigir-PerfilTemporario {
    $baks = @(Get-ChildItem -LiteralPath $ChavePerfis -ErrorAction SilentlyContinue | Where-Object { $_.PSChildName -like 'S-1-*.bak' })
    if (-not $baks.Count) { Ok 'Nenhum perfil com ".bak" no registro: o problema de perfil temporário não é esse.'; return }
    foreach ($b in $baks) {
        $sid = $b.PSChildName -replace '\.bak$', ''
        $pasta = [Environment]::ExpandEnvironmentVariables("$((Get-ItemProperty -LiteralPath $b.PSPath -ErrorAction SilentlyContinue).ProfileImagePath)")
        $nome = try { (New-Object Security.Principal.SecurityIdentifier $sid).Translate([Security.Principal.NTAccount]).Value } catch { $sid }
        Write-Host ''
        Write-Host "Perfil de $nome ($pasta)"
        $carregado = Get-CimInstance Win32_UserProfile -Filter "SID = '$sid'" -ErrorAction SilentlyContinue | Where-Object Loaded
        if ($carregado) { Aviso 'Essa pessoa está conectada agora: peça para sair da conta (Sair, não só bloquear) e rode de novo.'; continue }
        $principal = [Environment]::ExpandEnvironmentVariables("$((Get-ItemProperty -LiteralPath "$ChavePerfis\$sid" -ErrorAction SilentlyContinue).ProfileImagePath)")
        $temporaria = { param($c) -not $c -or $c -match '\\TEMP(\.\w+)?$' -or -not (Test-Path -LiteralPath $c) }
        # Caso invertido: a chave principal já é o perfil verdadeiro e a .bak é que sobrou: só tira a .bak.
        $soApagarBak = $principal -and -not (& $temporaria $principal) -and (& $temporaria $pasta)
        if (-not $soApagarBak -and (& $temporaria $pasta)) { Erro "A pasta do perfil ($pasta) não existe: use Recriar perfil."; continue }
        if (-not $soApagarBak -and $principal -and -not (& $temporaria $principal)) {
            Erro "As duas entradas do registro apontam para pastas reais ($principal e $pasta). Não dá para saber qual é a certa: corrija à mão."
            continue
        }
        if (-not (Confirmar 'Corrigir este perfil? (é feito backup do registro antes)')) { continue }
        $backup = Join-Path $PastaTI ('PerfilRegistro_{0}_{1:yyyy-MM-dd_HHmmss}.reg' -f $sid, (Get-Date))
        reg.exe export (Chave-ParaRegExe $ChavePerfis) $backup /y | Out-Null
        if ($LASTEXITCODE -ne 0) { Erro 'Não consegui fazer o backup do registro: nada foi alterado.'; continue }
        try {
            if ($soApagarBak) {
                Remove-Item -LiteralPath $b.PSPath -Recurse -Force -ErrorAction Stop
                Ok "Corrigido (sobra .bak removida). Peça para $nome entrar de novo. Backup do registro: $backup"
                Escrever-Log "Perfil temporário corrigido para $nome ($sid): .bak removida"
                continue
            }
            # A chave sem .bak aponta para o perfil temporário: sai. A .bak (perfil verdadeiro) volta a ser a principal.
            if (Test-Path -LiteralPath "$ChavePerfis\$sid") { Remove-Item -LiteralPath "$ChavePerfis\$sid" -Recurse -Force -ErrorAction Stop }
            Rename-Item -LiteralPath $b.PSPath -NewName $sid -ErrorAction Stop
            Set-ItemProperty -LiteralPath "$ChavePerfis\$sid" -Name RefCount -Value 0 -Type DWord -ErrorAction SilentlyContinue
            Set-ItemProperty -LiteralPath "$ChavePerfis\$sid" -Name State -Value 0 -Type DWord -ErrorAction SilentlyContinue
            Ok "Corrigido. Peça para $nome entrar de novo. Backup do registro: $backup"
            Escrever-Log "Perfil temporário corrigido para $nome ($sid)"
        } catch {
            Erro "Falhou: $($_.Exception.Message). Voltando o registro do backup..."
            reg.exe import $backup 2>&1 | Out-Null
            if ($LASTEXITCODE -eq 0) { Ok 'Registro restaurado: nada mudou.' } else { Erro "Não consegui restaurar: abra o arquivo $backup para desfazer." }
        }
    }
}

# Perfil corrompido: renomeia a pasta (dados preservados) e tira o perfil do registro.
# No próximo login o Windows cria um perfil novo; depois, "Copiar dados do perfil antigo".
function Recriar-Perfil($perfis) {
    Write-Host ''
    Write-Host 'Recriar o perfil resolve: menu Iniciar/pesquisa quebrados, área de trabalho que não carrega,'
    Write-Host 'erros ao entrar na conta. Os arquivos ficam na pasta antiga e são copiados depois.'
    $p = Escolher-Perfil $perfis 'Número do perfil a recriar (Enter volta)'
    if (-not $p) { return }
    if ($p.EuMesmo) { Erro 'Não dá para recriar o perfil da conta que está usando o painel.'; return }
    if ($p.Carregado) { Erro "$($p.Nome) está conectado agora: peça para sair da conta (ou reinicie o PC) e rode de novo."; return }
    if (Test-Path -LiteralPath "$ChavePerfis\$($p.Sid).bak") { Erro 'Este perfil tem ".bak" no registro: use primeiro a opção 1 (Corrigir perfil temporário).'; return }
    if (-not (Test-Path -LiteralPath $p.Pasta)) { Erro "A pasta $($p.Pasta) não existe: não há o que recriar."; return }
    $novaPasta = '{0}.antigo_{1:yyyyMMdd_HHmm}' -f $p.Pasta, (Get-Date)
    Aviso "A pasta $($p.Pasta) vira $novaPasta e o perfil sai do registro."
    Aviso 'Depois do novo login, Outlook, OneDrive, Teams e impressoras precisam ser configurados de novo.'
    if (-not (Confirmar "Recriar o perfil de $($p.Nome)?")) { return }
    $backup = Join-Path $PastaTI ('PerfilRegistro_{0}_{1:yyyy-MM-dd_HHmmss}.reg' -f $p.Sid, (Get-Date))
    reg.exe export (Chave-ParaRegExe $ChavePerfis) $backup /y | Out-Null
    if ($LASTEXITCODE -ne 0) { Erro 'Não consegui fazer o backup do registro: nada foi alterado.'; return }
    try {
        Rename-Item -LiteralPath $p.Pasta -NewName (Split-Path $novaPasta -Leaf) -ErrorAction Stop
    } catch { Erro "Não consegui renomear a pasta (arquivo em uso? reinicie o PC e tente de novo): $($_.Exception.Message)"; return }
    try {
        foreach ($k in "$ChavePerfis\$($p.Sid)", "$ChavePerfis\$($p.Sid).bak") {
            if (Test-Path -LiteralPath $k) { Remove-Item -LiteralPath $k -Recurse -Force -ErrorAction Stop }
        }
    } catch {
        Erro "Não consegui tirar o perfil do registro: $($_.Exception.Message)"
        Write-Host "A pasta já foi renomeada para $novaPasta. Para desfazer, volte o nome dela para $(Split-Path $p.Pasta -Leaf)."
        return
    }
    Ok "Perfil removido do registro; arquivos preservados em $novaPasta"
    Write-Host 'Agora: peça para a pessoa entrar na conta (o Windows cria o perfil novo) e depois use'
    Write-Host '"Copiar dados do perfil antigo" nesta mesma opção.'
    Escrever-Log "Perfil recriado: $($p.Nome), pasta antiga $novaPasta"
}

# Copia Área de Trabalho, Documentos etc. do perfil antigo (.antigo_*) para o perfil novo.
function Copiar-PerfilAntigo($perfis) {
    $antigos = @(Get-ChildItem -LiteralPath (Join-Path $env:SystemDrive 'Users') -Directory -Force -ErrorAction SilentlyContinue | Where-Object Name -like '*.antigo_*')
    if (-not $antigos.Count) { Aviso 'Nenhuma pasta de perfil antigo (*.antigo_*) encontrada.'; return }
    $i = 0
    foreach ($a in $antigos) { $i++; Write-Host ('  {0}. {1}' -f $i, $a.FullName) }
    $r = (Read-Host 'Número da pasta antiga (Enter volta)').Trim()
    if (-not ($r -match '^\d+$' -and [int]$r -ge 1 -and [int]$r -le $antigos.Count)) { return }
    $antigo = $antigos[[int]$r - 1]
    $base = $antigo.Name -replace '\.antigo_.*$', ''
    $possiveis = @($perfis | Where-Object { (Split-Path $_.Pasta -Leaf) -match ('^' + [regex]::Escape($base) + '(\.\d+|\.[^.]+\.\d+)?$') -and $_.Pasta -notlike '*.antigo_*' })
    $novo = if ($possiveis.Count -eq 1) { $possiveis[0] } else { $null }
    if (-not $novo) {
        Write-Host 'Perfil novo não identificado pelo nome. Escolha o perfil de destino:'
        Mostrar-Perfis $perfis
        $novo = Escolher-Perfil $perfis 'Número do perfil de destino (Enter volta)'
        if (-not $novo) { return }
    }
    if ($novo.Pasta -eq $antigo.FullName) { Erro 'Origem e destino são a mesma pasta.'; return }
    if (-not (Test-Path -LiteralPath $novo.Pasta)) { Erro 'O perfil novo ainda não existe: peça para a pessoa entrar na conta primeiro.'; return }
    $pastas = 'Desktop', 'Documents', 'Downloads', 'Pictures', 'Videos', 'Music', 'Favorites', 'Links', 'Contacts'
    Write-Host "De:   $($antigo.FullName)"
    Write-Host "Para: $($novo.Pasta)  ($($novo.Nome))"
    Write-Host 'Pastas: Área de Trabalho, Documentos, Downloads, Imagens, Vídeos, Músicas, Favoritos, favoritos do Edge/Chrome e assinaturas do Outlook.'
    Write-Host 'Pastas no OneDrive voltam sozinhas pela sincronização e não são copiadas.'
    if (-not (Confirmar 'Copiar? (nada é apagado; arquivos mais novos no destino são mantidos)')) { return }
    $log = Join-Path $PastaTI ('CopiaPerfil_{0:yyyy-MM-dd_HHmm}.log' -f (Get-Date))
    $extras = @(
        @('AppData\Roaming\Microsoft\Signatures', 'Assinaturas do Outlook'),
        @('AppData\Local\Microsoft\Edge\User Data\Default', 'Favoritos do Edge', 'Bookmarks'),
        @('AppData\Local\Google\Chrome\User Data\Default', 'Favoritos do Chrome', 'Bookmarks'),
        @('AppData\Local\Packages\Microsoft.MicrosoftStickyNotes_8wekyb3d8bbwe\LocalState', 'Notas autoadesivas')
    )
    Iniciar-Etapas ($pastas.Count + $extras.Count)
    $falhas = @()
    foreach ($nomePasta in $pastas) {
        Etapa "Copiando $nomePasta..."
        $de = Join-Path $antigo.FullName $nomePasta
        if (-not (Test-Path -LiteralPath $de)) { continue }
        if (-not (Copiar-Pasta $de (Join-Path $novo.Pasta $nomePasta) $log -ManterMaisNovos)) { $falhas += $nomePasta }
    }
    foreach ($x in $extras) {
        Etapa "Copiando $($x[1])..."
        $de = Join-Path $antigo.FullName $x[0]
        if (-not (Test-Path -LiteralPath $de)) { continue }
        $para = Join-Path $novo.Pasta $x[0]
        if ($x.Count -gt 2) {
            # Só o arquivo de favoritos, com o navegador fechado (senão ele regrava o antigo).
            $arq = Join-Path $de $x[2]
            if (-not (Test-Path -LiteralPath $arq)) { continue }
            if (Get-Process msedge, chrome -ErrorAction SilentlyContinue) { $falhas += "$($x[1]) (feche o navegador e rode de novo)"; continue }
            New-Item -ItemType Directory -Path $para -Force -ErrorAction SilentlyContinue | Out-Null
            $destinoArq = Join-Path $para $x[2]
            try {
                if (Test-Path -LiteralPath $destinoArq) { Copy-Item -LiteralPath $destinoArq -Destination ('{0}.antes_copia_{1:yyyyMMdd_HHmm}' -f $destinoArq, (Get-Date)) -ErrorAction Stop }
                Copy-Item -LiteralPath $arq -Destination $destinoArq -Force -ErrorAction Stop
            } catch { $falhas += $x[1] }
        } elseif (-not (Copiar-Pasta $de $para $log -ManterMaisNovos)) { $falhas += $x[1] }
    }
    Limpar-Linha
    if ($falhas.Count) { Aviso "Não copiado: $($falhas -join ', '). Detalhes em $log" } else { Ok "Dados copiados. Log: $log" }
    Write-Host "Quando a pessoa confirmar que está tudo certo, a pasta $($antigo.FullName) pode ser apagada."
    Escrever-Log "Copiou dados de $($antigo.FullName) para $($novo.Pasta)"
}

# Apaga perfis sem uso (conta que saiu da empresa, PC compartilhado) para liberar espaço.
function Remover-PerfisAntigos($perfis) {
    $logado = Obter-UsuarioLogado
    $candidatos = @($perfis | Where-Object { -not $_.Carregado -and -not $_.EuMesmo -and -not ($logado -and $_.Sid -eq $logado.Sid) -and
        -not (Test-Path -LiteralPath "$ChavePerfis\$($_.Sid).bak") -and $_.UltimoUso -and $_.UltimoUso -lt (Get-Date).AddDays(-90) })
    if (-not $candidatos.Count) { Ok 'Nenhum perfil sem uso há mais de 90 dias.'; return }
    Write-Host 'Perfis sem uso há mais de 90 dias (a data pode ser imprecisa: confirme com a pessoa/gestor antes de apagar):'
    Iniciar-Etapas $candidatos.Count
    $i = 0
    foreach ($c in $candidatos) {
        Etapa "Medindo $($c.Pasta)..."
        $c | Add-Member -NotePropertyName Tamanho -NotePropertyValue (Medir-Pasta $c.Pasta $null $null) -Force
    }
    Limpar-Linha
    foreach ($c in $candidatos) { $i++; Write-Host ('  {0,2}. {1}  ({2}, último uso {3:dd/MM/yyyy}, {4:N1} GB)' -f $i, $c.Nome, $c.Pasta, $c.UltimoUso, ($c.Tamanho / 1GB)) }
    $r = (Read-Host 'Números a apagar, separados por vírgula (Enter volta)').Trim()
    if (-not $r) { return }
    $escolhidos = @($r -split '[,; ]+' | Where-Object { $_ -match '^\d+$' -and [int]$_ -ge 1 -and [int]$_ -le $candidatos.Count } | Select-Object -Unique | ForEach-Object { $candidatos[[int]$_ - 1] })
    if (-not $escolhidos.Count) { Aviso 'Nenhum número válido.'; return }
    Write-Host ''
    Write-Host 'ATENÇÃO: os perfis abaixo serão APAGADOS com todos os arquivos (Área de Trabalho, Documentos...). Não dá para desfazer.' -ForegroundColor Red
    foreach ($e in $escolhidos) { Write-Host "  $($e.Nome)  ($($e.Pasta))" -ForegroundColor Red }
    if ((Read-Host 'Para confirmar, digite APAGAR').Trim() -cne 'APAGAR') { Aviso 'Cancelado.'; return }
    foreach ($e in $escolhidos) {
        try {
            Get-CimInstance Win32_UserProfile -Filter "SID = '$($e.Sid)'" -ErrorAction Stop | Remove-CimInstance -ErrorAction Stop
            Ok "Apagado: $($e.Nome)"
            Escrever-Log "Perfil apagado: $($e.Nome) ($($e.Pasta))"
        } catch { Erro "$($e.Nome): $($_.Exception.Message)" }
    }
}

function Perfis-Usuario {
    Titulo 'Perfis de usuário'
    while ($true) {
        Iniciar-Etapas 1
        Etapa 'Lendo os perfis...'
        $perfis = @(Listar-Perfis | Sort-Object Nome)
        Limpar-Linha
        Write-Host ''
        Mostrar-Perfis $perfis
        $logado = Obter-UsuarioLogado
        if ($logado -and $logado.Perfil -match '\\TEMP(\.\w+)?$') { Aviso "$($logado.Nome) entrou com PERFIL TEMPORÁRIO: arquivos salvos agora somem ao sair. Use a opção 1." }
        $semRegistro = @(Get-ChildItem -LiteralPath (Join-Path $env:SystemDrive 'Users') -Directory -ErrorAction SilentlyContinue |
            Where-Object { $_.Name -notin 'Public', 'Default', 'Default User', 'All Users' -and $_.Name -notlike '*.antigo_*' -and $_.FullName -notin $perfis.Pasta })
        if ($semRegistro.Count) { Write-Host "  Pastas em Users sem perfil no registro: $(($semRegistro.Name) -join ', ')" -ForegroundColor DarkGray }
        Escrever-Log "Perfis: $($perfis.Count) perfil(is), $(@($perfis | Where-Object { $_.Problemas.Count }).Count) com problema"
        if ($script:Automatico) { return }
        Write-Host ''
        Write-Host '  [1] Corrigir perfil temporário ("Você entrou com um perfil temporário")'
        Write-Host '  [2] Recriar perfil corrompido (mantém os arquivos)'
        Write-Host '  [3] Copiar dados do perfil antigo para o novo'
        Write-Host '  [4] Apagar perfis sem uso há mais de 90 dias (liberar espaço)'
        Write-Host '  [0] Voltar'
        switch ("$(Read-Host 'Escolha')".Trim()) {
            '1' { Corrigir-PerfilTemporario }
            '2' { Recriar-Perfil $perfis }
            '3' { Copiar-PerfilAntigo $perfis }
            '4' { Remover-PerfisAntigos $perfis }
            default { return }
        }
        Write-Host ''
        Read-Host 'Enter para atualizar a lista' | Out-Null
    }
}

# Grupo Administradores pelo SID (o nome muda com o idioma do Windows).
function Grupo-Administradores { (New-Object Security.Principal.SecurityIdentifier 'S-1-5-32-544').Translate([Security.Principal.NTAccount]).Value.Split('\')[-1] }

# Membros do grupo Administradores via ADSI (o Get-LocalGroupMember falha com contas do Entra ID removidas).
function Membros-Administradores {
    $grupo = [ADSI]"WinNT://$env:COMPUTERNAME/$(Grupo-Administradores),group"
    @($grupo.Invoke('Members')) | ForEach-Object {
        $caminho = $_.GetType().InvokeMember('ADsPath', 'GetProperty', $null, $_, $null)
        # WinNT://DOMINIO/usuario, WinNT://GRUPODETRABALHO/PC/usuario ou WinNT://S-1-12-1-... (conta do Entra ID)
        $partes = @(($caminho -replace '^WinNT://', '') -split '/')
        $nome = if ($partes.Count -ge 2) { $partes[-2] + '\' + $partes[-1] } else { $partes[0] }
        $sid = try { (New-Object Security.Principal.SecurityIdentifier ([byte[]]$_.GetType().InvokeMember('objectSid', 'GetProperty', $null, $_, $null)), 0).Value } catch { $null }
        if (-not $sid -and $nome -match '^S-1-[\d-]+$') { $sid = $nome }
        if ($sid -and $nome -match '^S-1-') { try { $nome = (New-Object Security.Principal.SecurityIdentifier $sid).Translate([Security.Principal.NTAccount]).Value } catch {} }
        [pscustomobject]@{ Nome = $nome; Sid = $sid }
    }
}

function Contas-Locais {
    Titulo 'Contas locais e administradores'
    while ($true) {
        $contas = @(Get-LocalUser -ErrorAction SilentlyContinue | Sort-Object Name)
        $admins = @(try { Membros-Administradores } catch { })
        Write-Host ''
        Write-Host 'Contas locais deste PC:' -ForegroundColor DarkCyan
        $i = 0
        foreach ($c in $contas) {
            $i++
            $ehAdmin = @($admins | Where-Object { $_.Sid -eq $c.SID.Value }).Count -gt 0
            $situacao = if ($c.Enabled) { 'ativa' } else { 'desativada' }
            $ultimo = if ($c.LastLogon) { 'último login {0:dd/MM/yyyy}' -f $c.LastLogon } else { 'nunca entrou' }
            Write-Host ('  {0,2}. {1,-22} {2,-10} {3}{4}' -f $i, $c.Name, $situacao, $ultimo, $(if ($ehAdmin) { '  [ADMIN]' } else { '' })) -ForegroundColor $(if ($c.Enabled) { 'Gray' } else { 'DarkGray' })
        }
        Write-Host ''
        Write-Host "Membros do grupo $(Grupo-Administradores):" -ForegroundColor DarkCyan
        if ($admins.Count) { $admins | ForEach-Object { Write-Host "  $($_.Nome)" } } else { Write-Host '  (não consegui ler)' }
        Escrever-Log "Contas locais: $($contas.Count) conta(s), $($admins.Count) administrador(es)"
        if ($script:Automatico) { return }
        Write-Host ''
        Write-Host '  [1] Ativar/desativar conta local      [2] Redefinir senha de conta local'
        Write-Host '  [3] Desbloquear conta local           [4] Tornar administrador'
        Write-Host '  [5] Tirar dos administradores         [0] Voltar'
        $op = "$(Read-Host 'Escolha')".Trim()
        if ($op -notin '1', '2', '3', '4', '5') { return }
        $eu = [Security.Principal.WindowsIdentity]::GetCurrent().Name
        $euSid = [Security.Principal.WindowsIdentity]::GetCurrent().User.Value
        if ($op -in '1', '2', '3') {
            $r = (Read-Host 'Número da conta (Enter volta)').Trim()
            if (-not ($r -match '^\d+$' -and [int]$r -ge 1 -and [int]$r -le $contas.Count)) { continue }
            $conta = $contas[[int]$r - 1]
        }
        try {
            switch ($op) {
                '1' {
                    if ("$env:COMPUTERNAME\$($conta.Name)" -eq $eu) { Erro 'Não dá para desativar a conta que está usando o painel.'; break }
                    if ($conta.Enabled) {
                        if (Confirmar "Desativar $($conta.Name)? (a pessoa não consegue mais entrar)") { Disable-LocalUser -Name $conta.Name -ErrorAction Stop; Ok 'Conta desativada.'; Escrever-Log "Desativou a conta local $($conta.Name)" }
                    } elseif (Confirmar "Ativar $($conta.Name)?") { Enable-LocalUser -Name $conta.Name -ErrorAction Stop; Ok 'Conta ativada.'; Escrever-Log "Ativou a conta local $($conta.Name)" }
                }
                '2' {
                    $s1 = Read-Host "Nova senha para $($conta.Name)" -AsSecureString
                    $s2 = Read-Host 'Repita a senha' -AsSecureString
                    $b1 = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($s1)
                    $b2 = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($s2)
                    try {
                        # Compara byte a byte na memória protegida, sem criar texto com a senha.
                        $n1 = [Runtime.InteropServices.Marshal]::ReadInt32($b1, -4)
                        $iguais = $n1 -eq [Runtime.InteropServices.Marshal]::ReadInt32($b2, -4)
                        for ($k = 0; $iguais -and $k -lt $n1; $k++) {
                            if ([Runtime.InteropServices.Marshal]::ReadByte($b1, $k) -ne [Runtime.InteropServices.Marshal]::ReadByte($b2, $k)) { $iguais = $false }
                        }
                        $vazia = $n1 -eq 0
                    } finally {
                        [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($b1); [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($b2)
                    }
                    if (-not $iguais) { Erro 'As senhas não conferem.'; break }
                    if ($vazia) { Erro 'Senha vazia não é permitida.'; break }
                    Set-LocalUser -Name $conta.Name -Password $s1 -ErrorAction Stop
                    Ok 'Senha redefinida. Na próxima vez, a pessoa entra com a senha nova.'
                    Escrever-Log "Redefiniu a senha da conta local $($conta.Name)"
                }
                '3' {
                    $u = [ADSI]"WinNT://$env:COMPUTERNAME/$($conta.Name),user"
                    if (-not $u.InvokeGet('IsAccountLocked')) { Ok 'A conta não está bloqueada.'; break }
                    $u.InvokeSet('IsAccountLocked', $false); $u.SetInfo()
                    Ok 'Conta desbloqueada.'; Escrever-Log "Desbloqueou a conta local $($conta.Name)"
                }
                '4' {
                    Write-Host 'Exemplos: fulano (conta local), EMPRESA\fulano (domínio), AzureAD\fulano@empresa.com (Entra ID)'
                    $quem = (Read-Host 'Conta a tornar administrador (Enter volta)').Trim()
                    if (-not $quem) { break }
                    if (-not (Confirmar "Dar acesso de ADMINISTRADOR a $quem neste PC?")) { break }
                    # net localgroup aceita contas do Entra ID (AzureAD\...), que o Add-LocalGroupMember às vezes recusa.
                    $saida = net.exe localgroup "$(Grupo-Administradores)" "$quem" /add 2>&1
                    if ($LASTEXITCODE -eq 0) { Ok "$quem agora é administrador. Vale no próximo login."; Escrever-Log "Tornou $quem administrador" }
                    else { Erro "Não consegui: $($saida -join ' ')" }
                }
                '5' {
                    $i = 0
                    foreach ($a in $admins) { $i++; Write-Host ('  {0}. {1}' -f $i, $a.Nome) }
                    $r = (Read-Host 'Número de quem tirar dos administradores (Enter volta)').Trim()
                    if (-not ($r -match '^\d+$' -and [int]$r -ge 1 -and [int]$r -le $admins.Count)) { break }
                    $membro = $admins[[int]$r - 1]
                    $quem = $membro.Nome
                    if (($membro.Sid -and $membro.Sid -eq $euSid) -or $quem -eq $eu) { Erro 'Não dá para tirar a conta que está usando o painel (você perderia o acesso de admin).'; break }
                    if ($admins.Count -le 1) { Erro 'É o único administrador: o PC ficaria sem admin.'; break }
                    if (-not (Confirmar "Tirar $quem dos administradores?")) { break }
                    $nomeConta = if ($quem -like "$env:COMPUTERNAME\*") { $quem.Split('\')[-1] } else { $quem }
                    $saida = net.exe localgroup "$(Grupo-Administradores)" "$nomeConta" /delete 2>&1
                    if ($LASTEXITCODE -eq 0) { Ok "$quem não é mais administrador."; Escrever-Log "Tirou $quem dos administradores" }
                    else { Erro "Não consegui: $($saida -join ' ')" }
                }
            }
        } catch { Erro $_.Exception.Message }
    }
}

# ---------- Gestão: vários PCs da rede ----------

# PC responde? Ping primeiro; se a rede bloqueia ping, tenta as portas do acesso remoto (WinRM 5985, RPC 135).
function PC-Responde([string]$pc) {
    if (Test-Connection -ComputerName $pc -Count 1 -Quiet -ErrorAction SilentlyContinue) { return $true }
    foreach ($porta in 5985, 135) {
        $tcp = New-Object Net.Sockets.TcpClient
        try { if ($tcp.ConnectAsync($pc, $porta).Wait(1500) -and $tcp.Connected) { return $true } } catch {}
        finally { $tcp.Close() }
    }
    return $false
}

# Lista de PCs: digitada, de um arquivo ou do domínio (Active Directory, sem precisar do RSAT).
function Escolher-PCs {
    Write-Host '  [1] Digitar os nomes (ou IPs)'
    Write-Host '  [2] Ler de um arquivo .txt (um PC por linha)'
    Write-Host '  [3] Buscar os PCs do domínio (Active Directory)'
    switch ("$(Read-Host 'De onde vem a lista? (Enter volta)')".Trim()) {
        '1' { return @(("$(Read-Host 'Nomes separados por vírgula')" -split '[,; ]+') | Where-Object { $_ }) }
        '2' {
            # Ao lado do "Abrir Painel TI.bat" (pasta de cima) ou, se já existir, ao lado do PainelTI.ps1.
            $padrao = ''
            if ($global:PainelArquivo) {
                $pasta = Split-Path $global:PainelArquivo
                $padrao = Join-Path $pasta 'computadores.txt'
                $acima = Split-Path $pasta
                if ($acima -and -not (Test-Path -LiteralPath $padrao)) { $padrao = Join-Path $acima 'computadores.txt' }
            }
            $arq = "$(Read-Host "Caminho do arquivo (Enter = $padrao)")".Trim().Trim('"')
            if (-not $arq) { $arq = $padrao }
            if (-not ($arq -and (Test-Path -LiteralPath $arq))) { Erro 'Arquivo não encontrado.'; return @() }
            return @(Get-Content -LiteralPath $arq | ForEach-Object { $_.Trim() } | Where-Object { $_ -and $_ -notlike '#*' })
        }
        '3' {
            $filtro = "$(Read-Host 'Filtro do nome, ex.: NB-* (Enter = todos)')".Trim()
            if (-not $filtro) { $filtro = '*' }
            $filtro = $filtro -replace '[()\\]', ''
            try {
                $busca = New-Object DirectoryServices.DirectorySearcher
                # Só computadores ativos (bit 2 = conta desativada).
                $busca.Filter = "(&(objectCategory=computer)(name=$filtro)(!(userAccountControl:1.2.840.113556.1.4.803:=2)))"
                $busca.PageSize = 500
                [void]$busca.PropertiesToLoad.Add('name')
                $nomes = @($busca.FindAll() | ForEach-Object { "$($_.Properties['name'])" } | Sort-Object)
                Write-Host "$($nomes.Count) PC(s) encontrado(s) no domínio."
                return $nomes
            } catch { Erro "Não consegui consultar o domínio (este PC está no domínio?): $($_.Exception.Message)"; return @() }
        }
    }
    return @()
}

# Coleta os dados de um PC por CIM (WinRM; se falhar, DCOM). Nada é alterado no PC.
function Inventariar-PC([string]$pc, $credencial) {
    $r = [ordered]@{ PC = $pc; Situacao = ''; Usuario = ''; Windows = ''; Compilacao = ''; LigadoDias = ''; DiscoLivreGB = ''
        RAMGB = ''; Modelo = ''; Serie = ''; UltimaAtualizacao = ''; BitLocker = ''; Defender = ''; ReinicioPendente = ''; Problemas = '' }
    if (-not (PC-Responde $pc)) { $r.Situacao = 'Desligado/inacessível'; $r.Problemas = 'não responde na rede'; return [pscustomobject]$r }
    $sessao = $null
    $parametros = @{ ComputerName = $pc; OperationTimeoutSec = 20; ErrorAction = 'Stop' }
    if ($credencial) { $parametros.Credential = $credencial }
    try { $sessao = New-CimSession @parametros }
    catch {
        try { $sessao = New-CimSession @parametros -SessionOption (New-CimSessionOption -Protocol Dcom) }
        catch { $r.Situacao = 'Sem acesso'; $r.Problemas = "sem acesso remoto ($($_.Exception.Message.Split([char]10)[0]))"; return [pscustomobject]$r }
    }
    $problemas = @()
    try {
        $os = Get-CimInstance -CimSession $sessao Win32_OperatingSystem -ErrorAction Stop
        $cs = Get-CimInstance -CimSession $sessao Win32_ComputerSystem -ErrorAction SilentlyContinue
        $bios = Get-CimInstance -CimSession $sessao Win32_BIOS -ErrorAction SilentlyContinue
        $disco = Get-CimInstance -CimSession $sessao Win32_LogicalDisk -Filter "DeviceID = '$($os.SystemDrive)'" -ErrorAction SilentlyContinue
        $r.Situacao = 'OK'
        $r.Usuario = "$($cs.UserName)"
        $r.Windows = $os.Caption -replace '^Microsoft ', ''
        $r.Compilacao = $os.BuildNumber
        $dias = [math]::Floor(((Get-Date) - $os.LastBootUpTime).TotalDays)
        $r.LigadoDias = $dias
        if ($dias -ge 14) { $problemas += "sem reiniciar há $dias dias" }
        if ($disco -and $disco.Size) {
            $r.DiscoLivreGB = [math]::Round($disco.FreeSpace / 1GB, 1)
            if ($disco.FreeSpace -lt 15GB -or $disco.FreeSpace / $disco.Size -lt 0.1) { $problemas += 'pouco espaço no disco' }
        }
        if ($cs) {
            $r.RAMGB = [math]::Round($cs.TotalPhysicalMemory / 1GB, 1)
            $r.Modelo = ('{0} {1}' -f $cs.Manufacturer, $cs.Model).Trim()
        }
        $r.Serie = "$($bios.SerialNumber)".Trim()
        $hotfix = @(Get-CimInstance -CimSession $sessao Win32_QuickFixEngineering -ErrorAction SilentlyContinue | Where-Object InstalledOn | Sort-Object InstalledOn -Descending)
        if ($hotfix.Count) {
            $r.UltimaAtualizacao = '{0:dd/MM/yyyy} ({1})' -f $hotfix[0].InstalledOn, $hotfix[0].HotFixID
            if ($hotfix[0].InstalledOn -lt (Get-Date).AddDays(-45)) { $problemas += 'sem atualização há mais de 45 dias' }
        }
        $bl = Get-CimInstance -CimSession $sessao -Namespace 'root\cimv2\Security\MicrosoftVolumeEncryption' -ClassName Win32_EncryptableVolume -Filter "DriveLetter = '$($os.SystemDrive)'" -ErrorAction SilentlyContinue
        $r.BitLocker = switch ("$($bl.ProtectionStatus)") { '1' { 'ligado' } '0' { 'desligado' } default { 'não informado' } }
        if ($r.BitLocker -eq 'desligado') { $problemas += 'BitLocker desligado' }
        $mp = Get-CimInstance -CimSession $sessao -Namespace 'root\Microsoft\Windows\Defender' -ClassName MSFT_MpComputerStatus -ErrorAction SilentlyContinue
        $avs = @(Protecao-Terceiros 'AntiVirusProduct' $sessao)
        $avAtivo = @($avs | Where-Object Ativo)
        if ($avAtivo.Count) {
            $r.Defender = "outro antivírus: $(($avAtivo.Nome | Select-Object -Unique) -join ', ')"
            if (@($avAtivo | Where-Object { -not $_.Desatualizado }).Count -eq 0) { $problemas += 'antivírus desatualizado' }
        } elseif ($mp -and -not $avs.Count -and "$($mp.AMRunningMode)" -match 'Passive|EDR|SxS') {
            # Outro antivírus instalado: o Defender fica passivo de propósito.
            $r.Defender = "outro antivírus (Defender $($mp.AMRunningMode))"
        } elseif ($mp) {
            $r.Defender = if ($mp.RealTimeProtectionEnabled) { 'ligado' } else { 'DESLIGADO' }
            if (-not $mp.RealTimeProtectionEnabled) { $problemas += 'Defender desligado' }
            if ($mp.AntivirusSignatureLastUpdated -and $mp.AntivirusSignatureLastUpdated -lt (Get-Date).AddDays(-7)) { $problemas += 'antivírus desatualizado' }
        } elseif ($avs.Count) {
            $r.Defender = "$(($avs.Nome | Select-Object -Unique) -join ', ') desligado ou vencido"
            $problemas += 'sem antivírus ativo'
        } else { $r.Defender = 'não informado' }
        # Reinício pendente: chave RebootRequired do Windows Update, lida pelo registro remoto (StdRegProv).
        $chaves = Invoke-CimMethod -CimSession $sessao -Namespace root\default -ClassName StdRegProv -MethodName EnumKey -Arguments @{
            hDefKey = [uint32]2147483650; sSubKeyName = 'SOFTWARE\Microsoft\Windows\CurrentVersion\WindowsUpdate\Auto Update' } -ErrorAction SilentlyContinue
        $cbs = Invoke-CimMethod -CimSession $sessao -Namespace root\default -ClassName StdRegProv -MethodName EnumKey -Arguments @{
            hDefKey = [uint32]2147483650; sSubKeyName = 'SOFTWARE\Microsoft\Windows\CurrentVersion\Component Based Servicing' } -ErrorAction SilentlyContinue
        $pendente = (@($chaves.sNames) -contains 'RebootRequired') -or (@($cbs.sNames) -contains 'RebootPending')
        $r.ReinicioPendente = if ($pendente) { 'sim' } else { 'não' }
        if ($pendente) { $problemas += 'reinício pendente' }
    } catch {
        if (-not $r.Situacao) { $r.Situacao = 'Erro' }
        $problemas += "erro na coleta: $($_.Exception.Message.Split([char]10)[0])"
    } finally { if ($sessao) { Remove-CimSession $sessao -ErrorAction SilentlyContinue } }
    $r.Problemas = $problemas -join '; '
    return [pscustomobject]$r
}

function Salvar-RelatorioHtml($linhas, [string]$arquivo) {
    $cab = 'PC', 'Situação', 'Usuário', 'Windows', 'Compilação', 'Ligado (dias)', 'Disco livre (GB)', 'RAM (GB)', 'Modelo', 'Série',
        'Última atualização', 'BitLocker', 'Defender', 'Reinício pendente', 'Problemas'
    $enc = { param($t) [Net.WebUtility]::HtmlEncode("$t") }
    $sb = New-Object Text.StringBuilder
    [void]$sb.Append('<!DOCTYPE html><html lang="pt-BR"><head><meta charset="utf-8"><title>Inventário de PCs</title><style>')
    [void]$sb.Append('body{font-family:Segoe UI,Arial,sans-serif;margin:24px;color:#222}table{border-collapse:collapse;font-size:13px}')
    [void]$sb.Append('th,td{border:1px solid #ccc;padding:4px 8px;text-align:left}th{background:#1f4e79;color:#fff;position:sticky;top:0}')
    [void]$sb.Append('tr.problema td{background:#fff4cc}tr.fora td{background:#eee;color:#777}</style></head><body>')
    [void]$sb.Append(('<h2>Inventário de PCs</h2><p>Gerado em {0:dd/MM/yyyy HH:mm} por {1} (Painel TI {2}). {3} PC(s), {4} com algum problema.</p>' -f
        (Get-Date), (& $enc $env:COMPUTERNAME), $VersaoPainel, @($linhas).Count, @($linhas | Where-Object Problemas).Count))
    [void]$sb.Append('<table><tr>')
    foreach ($c in $cab) { [void]$sb.Append("<th>$(& $enc $c)</th>") }
    [void]$sb.Append('</tr>')
    foreach ($l in $linhas) {
        $classe = if ($l.Situacao -ne 'OK') { 'fora' } elseif ($l.Problemas) { 'problema' } else { '' }
        [void]$sb.Append("<tr class=`"$classe`">")
        foreach ($p in $l.PSObject.Properties) { [void]$sb.Append("<td>$(& $enc $p.Value)</td>") }
        [void]$sb.Append('</tr>')
    }
    [void]$sb.Append('</table></body></html>')
    [IO.File]::WriteAllText($arquivo, $sb.ToString(), (New-Object Text.UTF8Encoding $true))
}

function Inventario-Rede {
    Titulo 'Inventário de vários PCs da rede'
    Write-Host 'Coleta (sem alterar nada): usuário, Windows, disco, memória, modelo e série, última atualização,'
    Write-Host 'BitLocker, Defender e reinício pendente. Precisa de conta com acesso de admin nos PCs e do'
    Write-Host 'acesso remoto liberado (WinRM, padrão em PCs de domínio, ou WMI/DCOM).'
    Write-Host ''
    $pcs = @(Escolher-PCs | Select-Object -Unique)
    if (-not $pcs.Count) { return }
    Write-Host "Tempo estimado: cerca de $([math]::Max(1, [math]::Ceiling($pcs.Count * 10 / 60))) minuto(s) para $($pcs.Count) PC(s)."
    $credencial = $null
    if (Confirmar 'Usar outra conta (admin dos PCs) em vez da sua?') {
        $credencial = Get-Credential -Message 'Conta com acesso de administrador nos PCs (ex.: EMPRESA\admin)'
        if (-not $credencial) { return }
    }
    if (-not (Confirmar 'Coletar agora?')) { return }
    $linhas = New-Object System.Collections.Generic.List[object]
    $n = 0
    foreach ($pc in $pcs) {
        $n++
        Barra-Progresso $n $pcs.Count "Coletando $pc..."
        $linhas.Add((Inventariar-PC $pc $credencial))
    }
    Limpar-Linha
    $pasta = Join-Path $PastaTI 'Gestao'
    New-Item -ItemType Directory -Path $pasta -Force -ErrorAction SilentlyContinue | Out-Null
    $base = Join-Path $pasta ('Inventario_{0:yyyy-MM-dd_HHmm}' -f (Get-Date))
    # CSV com ";" abre direto em colunas no Excel em português.
    # Valores vindos dos PCs começando com = + - @ virariam fórmula no Excel: prefixa com '.
    $linhas | ForEach-Object {
        $l = [ordered]@{}
        foreach ($prop in $_.PSObject.Properties) { $v = "$($prop.Value)"; $l[$prop.Name] = if ($v -match '^[=+\-@\t\r]') { "'" + $v } else { $v } }
        [pscustomobject]$l
    } | Export-Csv -LiteralPath "$base.csv" -NoTypeInformation -Delimiter ';' -Encoding UTF8
    Salvar-RelatorioHtml $linhas "$base.html"
    $ok = @($linhas | Where-Object Situacao -eq 'OK')
    $fora = @($linhas | Where-Object Situacao -ne 'OK')
    $comProblema = @($ok | Where-Object Problemas)
    Write-Host ''
    Write-Host ("{0} PC(s): {1} coletado(s), {2} sem acesso/desligado(s), {3} com algum problema." -f $linhas.Count, $ok.Count, $fora.Count, $comProblema.Count)
    foreach ($l in $comProblema | Select-Object -First 15) { Write-Host ("  [!]  {0}: {1}" -f $l.PC, $l.Problemas) -ForegroundColor Yellow }
    foreach ($l in $fora | Select-Object -First 10) { Write-Host ("  [X]  {0}: {1}" -f $l.PC, $l.Problemas) -ForegroundColor DarkGray }
    Ok "Relatório salvo: $base.html (e .csv para o Excel)"
    Start-Process "$base.html"
    Escrever-Log "Inventário de rede: $($linhas.Count) PC(s), $($comProblema.Count) com problema"
}

# ---------- Microsoft 365 ----------

function Status-Microsoft365 {
    Titulo 'Vínculo do PC com a Microsoft (Entra ID / Intune)'
    Iniciar-Etapas 1
    Etapa 'Consultando o vínculo com a Microsoft...'
    $s = dsregcmd /status
    Limpar-Linha
    $s | Select-String 'AzureAdJoined|DomainJoined|WorkplaceJoined|TenantName|DeviceId|AzureAdPrt ' |
        ForEach-Object { Write-Host "  $($_.Line.Trim())" }
    Write-Host ''
    Write-Host 'AzureAdJoined : YES = PC da empresa ligado ao Microsoft 365 (pode ser gerenciado pelo Intune).'
    Escrever-Log 'Consultou dsregcmd /status'
}

function Sincronizar-Intune {
    Titulo 'Sincronizar com o Intune'
    Iniciar-Etapas 1
    Etapa 'Procurando a tarefa do Intune...'
    $tarefas = Get-ScheduledTask -ErrorAction SilentlyContinue | Where-Object TaskName -eq 'PushLaunch'
    if ($tarefas) {
        try {
            $tarefas | Start-ScheduledTask -ErrorAction Stop
            Ok 'Sincronização pedida. As políticas e apps chegam em alguns minutos.'
        } catch { Erro "Não foi possível iniciar a sincronização: $($_.Exception.Message)" }
    } else {
        Aviso 'Este PC ainda não está no Intune (depois do Business Premium ele aparece aqui).'
    }
    Escrever-Log 'Sincronização do Intune'
}

function Limpar-CacheTeams {
    Titulo 'Limpar cache do Teams'
    $usuario = Obter-UsuarioLogado
    if (-not ($usuario -and $usuario.Perfil)) { Erro 'Nenhum usuário logado encontrado.'; return }
    Aviso "O Teams de $($usuario.Nome) será fechado. Conversas e arquivos não são apagados."
    if (-not (Confirmar 'Continuar?')) { return }
    $caches = @(
        'AppData\Local\Packages\MSTeams_8wekyb3d8bbwe\LocalCache\Microsoft\MSTeams',
        'AppData\Roaming\Microsoft\Teams'
    ) | ForEach-Object { Join-Path $usuario.Perfil $_ }
    Iniciar-Etapas (1 + $caches.Count)
    Etapa 'Fechando o Teams...'
    Fechar-ProgramasDoUsuario $usuario 'ms-teams.exe', 'Teams.exe' | Out-Null
    foreach ($c in $caches) {
        Etapa 'Limpando o cache...'
        if (-not (Test-Path -LiteralPath $c)) { continue }
        $sobrou = Esvaziar-Pasta $c
        if ($sobrou) { Aviso "$c : $sobrou arquivo(s) em uso não foram apagados (o Teams ainda está aberto?)." } else { Ok "Limpo: $c" }
    }
    Ok 'Peça para a pessoa abrir o Teams de novo.'
    Escrever-Log "Limpou o cache do Teams de $($usuario.Nome)"
}

# Antivírus e firewall de terceiros registrados na Central de Segurança (Kaspersky, ESET...).
# $tipo: 'AntiVirusProduct' ou 'FirewallProduct'. Com $sessao (CIM), lê de outro PC. No Windows Server a central não existe.
function Protecao-Terceiros([string]$tipo, $sessao) {
    $alvo = @{}
    if ($sessao) { $alvo.CimSession = $sessao }
    foreach ($a in @(Get-CimInstance @alvo -Namespace 'root\SecurityCenter2' -ClassName $tipo -OperationTimeoutSec 20 -ErrorAction SilentlyContinue)) {
        if (-not $a.displayName -or $a.displayName -match '^(Windows|Microsoft) Defender') { continue }
        # productState: 0x1000 = ativo (0x0000 desligado, 0x2000 pausado, 0x3000 vencido); 0x10 = vacinas desatualizadas.
        $estado = [int64]$a.productState
        [pscustomobject]@{ Nome = $a.displayName; Ativo = (($estado -band 0xF000) -eq 0x1000); Desatualizado = (($estado -band 0xF0) -ne 0) }
    }
}

# Situação real da proteção: com outro antivírus ativo, o Windows desliga o Defender de propósito.
function Situacao-Protecao {
    $avs = @(Protecao-Terceiros 'AntiVirusProduct')
    $fws = @(Protecao-Terceiros 'FirewallProduct')
    $mp = try { Get-MpComputerStatus -ErrorAction Stop } catch { $null }
    $tempoReal = if ($mp) { $mp.RealTimeProtectionEnabled } else { $null }
    # Passivo sem nenhum outro registrado na central: há outro antivírus, só não dá para saber o nome.
    $passivo = $mp -and "$($mp.AMRunningMode)" -match 'Passive|EDR|SxS' -and -not $avs.Count
    $perfisOff = @(Get-NetFirewallProfile -ErrorAction SilentlyContinue | Where-Object { "$($_.Enabled)" -ne 'True' }).Count
    $avAtivo = @($avs | Where-Object Ativo)
    $fwAtivo = @($fws | Where-Object Ativo)
    [pscustomobject]@{
        Antivirus = ($avAtivo.Nome | Select-Object -Unique) -join ', '
        Firewall = ($fwAtivo.Nome | Select-Object -Unique) -join ', '
        AntivirusParado = (@($avs | Where-Object { -not $_.Ativo }).Nome | Select-Object -Unique) -join ', '
        SemAntivirus = (-not $avAtivo.Count -and -not $passivo -and ($tempoReal -eq $false -or ($null -eq $tempoReal -and $avs.Count)))
        SemFirewall = (-not $fwAtivo.Count -and $perfisOff -gt 0)
    }
}

function Defender-Firewall {
    Titulo 'Windows Defender e Firewall'
    Aviso 'Desligar a proteção deixa o PC vulnerável. Use só para um teste rápido e LIGUE de novo depois.'

    # Situação atual
    Iniciar-Etapas 2
    Etapa 'Lendo o Defender...'
    $rt = $null
    $tamper = $null
    try { $mp = Get-MpComputerStatus -ErrorAction Stop; $rt = $mp.RealTimeProtectionEnabled; $tamper = $mp.IsTamperProtected } catch {}
    Etapa 'Lendo o Firewall...'
    $perfis = @(Get-NetFirewallProfile -ErrorAction SilentlyContinue)
    $situacao = Situacao-Protecao
    Limpar-Linha
    Write-Host ''
    Write-Host ('  Defender (proteção em tempo real): {0}' -f $(if ($null -eq $rt) { 'não foi possível ler' } elseif ($rt) { 'LIGADA' } else { 'desligada' }))
    foreach ($perfil in $perfis) {
        Write-Host ('  Firewall {0,-8}: {1}' -f $perfil.Name, $(if ("$($perfil.Enabled)" -eq 'True') { 'LIGADO' } else { 'desligado' }))
    }
    if ($situacao.Antivirus) { Ok "Antivírus ativo: $($situacao.Antivirus).$(if (-not $rt) { ' O Defender fica desligado de propósito.' })" }
    elseif ($situacao.AntivirusParado) { Aviso "Antivírus instalado, mas desligado ou vencido: $($situacao.AntivirusParado)." }
    if ($situacao.Firewall) { Ok "Firewall ativo: $($situacao.Firewall)." }
    if ($situacao.Antivirus -and $situacao.Firewall) {
        Write-Host 'Quem protege este PC é outro programa: para ligar ou desligar, use o próprio programa.'
        return
    }
    if ($situacao.Antivirus) { Write-Host 'As opções abaixo mexem só no Firewall do Windows.' }
    if ($situacao.Firewall) { Write-Host 'As opções abaixo mexem só no Defender.' }
    Write-Host ''
    Write-Host '  [1] Desligar Defender e Firewall'
    Write-Host '  [2] Ligar Defender e Firewall'
    Write-Host '  [0] Voltar'
    $op = "$(Read-Host 'Escolha')".Trim()
    if ($op -notin '1', '2') { return }
    $ligar = ($op -eq '2')
    $mexeDefender = -not $situacao.Antivirus
    $mexeFirewall = -not $situacao.Firewall
    $oQue = if ($mexeDefender -and $mexeFirewall) { 'Defender e Firewall' } elseif ($mexeDefender) { 'o Defender' } else { 'o Firewall do Windows' }
    $mudouDefender = $false
    $mudouFirewall = $false

    if (-not $ligar) {
        if ($tamper -and $mexeDefender) {
            Erro 'A Proteção contra Adulteração (Tamper Protection) está LIGADA.'
            Write-Host 'Com ela ligada, o Windows não deixa desligar o Defender por script.'
            Write-Host 'Desligue antes em: Segurança do Windows > Proteção contra vírus e ameaças > Gerenciar configurações.'
            if (-not $mexeFirewall) { return }
            if (-not (Confirmar 'Tentar mesmo assim (só o firewall será afetado)?')) { return }
        } elseif (-not (Confirmar "Confirma DESLIGAR ${oQue}?")) { return }
    }

    $alvo = if ($ligar) { 'LIGAR' } else { 'DESLIGAR' }
    Iniciar-Etapas 2

    # Defender (proteção em tempo real)
    Etapa "Defender: $($alvo.ToLower())..."
    if ($situacao.Antivirus) { Aviso "Defender não alterado: quem protege é $($situacao.Antivirus)." }
    else { try {
        Set-MpPreference -DisableRealtimeMonitoring (-not $ligar) -ErrorAction Stop
        $mudouDefender = $ligar -or -not $tamper
        Ok "Defender: proteção em tempo real definida para $(if ($ligar) {'LIGADA'} else {'desligada'})."
    } catch {
        Erro "Defender não pôde ser alterado: $($_.Exception.Message)"
        if ($tamper) { Write-Host 'Motivo provável: Proteção contra Adulteração ligada.' }
    } }

    # Firewall (todos os perfis)
    Etapa "Firewall: $($alvo.ToLower())..."
    if ($situacao.Firewall) { Aviso "Firewall do Windows não alterado: quem protege é $($situacao.Firewall)." }
    else { try {
        Set-NetFirewallProfile -All -Enabled $(if ($ligar) { 'True' } else { 'False' }) -ErrorAction Stop
        $mudouFirewall = $true
        Ok "Firewall $(if ($ligar) {'ligado'} else {'desligado'}) em todos os perfis."
    } catch {
        Erro "Firewall não pôde ser alterado: $($_.Exception.Message)"
    } }

    # Segurança: ao desligar, agenda a religação automática (como SYSTEM) para o PC não ficar desprotegido
    # se a TI esquecer. Ao ligar, cancela o agendamento.
    $tarefa = 'PainelTI - religar Defender e Firewall'
    if ($ligar) {
        # Se algo não religou, o agendamento fica valendo para tentar de novo.
        if (($mudouDefender -or -not $mexeDefender) -and ($mudouFirewall -or -not $mexeFirewall)) { Unregister-ScheduledTask -TaskName $tarefa -Confirm:$false -ErrorAction SilentlyContinue }
    } elseif ($mudouDefender -or $mudouFirewall) {
        try {
            # Religa só o que foi desligado aqui.
            $religar = ''
            if ($mudouDefender) { $religar += 'Set-MpPreference -DisableRealtimeMonitoring $false; ' }
            if ($mudouFirewall) { $religar += 'Set-NetFirewallProfile -All -Enabled True; ' }
            $cmd = "${religar}Unregister-ScheduledTask -TaskName '$tarefa' -Confirm:`$false"
            $acao = New-ScheduledTaskAction -Execute 'powershell.exe' -Argument "-NoProfile -ExecutionPolicy Bypass -Command `"$cmd`""
            $quando = New-ScheduledTaskTrigger -Once -At (Get-Date).AddMinutes(60)
            Register-ScheduledTask -TaskName $tarefa -Action $acao -Trigger $quando -User 'SYSTEM' -RunLevel Highest -Settings (Configuracao-Tarefa) -Force -ErrorAction Stop | Out-Null
            Aviso ('A proteção volta SOZINHA às {0:HH:mm} (daqui a 60 min). Para religar antes, volte aqui e escolha 2.' -f (Get-Date).AddMinutes(60))
        } catch {
            Aviso "Não consegui agendar a religação automática ($($_.Exception.Message)). Lembre de voltar aqui e LIGAR a proteção."
        }
    }
    Escrever-Log "Defender/Firewall: pedido para $alvo"
}

# ---------- BitLocker ----------

function Status-BitLocker {
    Titulo 'Situação do BitLocker (criptografia do disco)'
    while ($true) {
        Iniciar-Etapas 2
        Etapa 'Lendo a criptografia dos discos...'
        try { $volumes = @(Get-BitLockerVolume -ErrorAction Stop | Where-Object { $_.MountPoint -match '^[A-Za-z]:$' } | Sort-Object MountPoint) }
        catch { Limpar-Linha; Aviso 'BitLocker não disponível neste Windows (edição Home ou recurso desativado).'; return }
        Etapa 'Conferindo a cópia da chave no Entra ID...'
        $noEntra = "$(dsregcmd /status)" -match 'AzureAdJoined\s*:\s*YES'
        # Evento 845 = "informações de recuperação do volume X: salvas no Azure AD/Entra ID".
        $copias = @(Get-WinEvent -FilterHashtable @{ LogName = 'Microsoft-Windows-BitLocker/BitLocker Management'; Id = 845 } -MaxEvents 50 -ErrorAction SilentlyContinue)
        Limpar-Linha

        Write-Host ''
        foreach ($v in $volumes) {
            $chaves = @($v.KeyProtector | Where-Object KeyProtectorType -eq 'RecoveryPassword')
            $status = switch ("$($v.VolumeStatus)") {
                'FullyEncrypted'        { 'criptografado' }
                'FullyDecrypted'        { 'NÃO criptografado' }
                'EncryptionInProgress'  { "criptografando ($($v.EncryptionPercentage)%)" }
                'DecryptionInProgress'  { "descriptografando ($($v.EncryptionPercentage)%)" }
                default                 { "$($v.VolumeStatus)" }
            }
            $cifrado = "$($v.VolumeStatus)" -ne 'FullyDecrypted'
            $suspenso = $cifrado -and "$($v.ProtectionStatus)" -eq 'Off'
            Write-Host "--- Unidade $($v.MountPoint) ---" -ForegroundColor DarkCyan
            Write-Host "  Situação:   $status$(if ($cifrado) { " ($($v.EncryptionMethod))" })"
            if ($suspenso) { Aviso '  Proteção SUSPENSA: o disco está criptografado, mas destravado. Retome a proteção (R).' }
            elseif ($cifrado) { Write-Host '  Proteção:   ligada' }
            if ($cifrado) {
                if ($chaves.Count) {
                    Write-Host "  Chave de recuperação (ID): $(($chaves | ForEach-Object { $_.KeyProtectorId.Trim('{}') }) -join ', ')"
                    $ultima = $copias | Where-Object { $_.Message -match [regex]::Escape($v.MountPoint) } | Select-Object -First 1
                    if ($ultima) { Ok ("  Cópia da chave no Entra ID: sim (em {0:dd/MM/yyyy})" -f $ultima.TimeCreated) }
                    elseif ($noEntra) { Aviso '  Cópia da chave no Entra ID: não encontrada neste PC. Envie agora (E) ou confira no portal do Intune/Entra.' }
                    else { Aviso '  PC fora do Entra ID: anote/guarde a chave de recuperação (C) antes de formatar ou trocar peças.' }
                } else {
                    Aviso '  SEM chave de recuperação: se o PC pedir a chave (troca de placa, BIOS), não haverá como destravar.'
                }
            }
            Write-Host ''
        }
        Write-Host 'Antes de formatar ou trocar placa-mãe/disco, garanta que a chave de recuperação está guardada.'
        Write-Host 'Atualizar a BIOS: suspenda a proteção (S) para o PC não pedir a chave no próximo início.'
        Escrever-Log "BitLocker: $(($volumes | ForEach-Object { "$($_.MountPoint)=$($_.VolumeStatus)/$($_.ProtectionStatus)" }) -join ', ')"
        if ($script:Automatico) { return }

        Write-Host ''
        Write-Host '  C = mostrar chave de recuperação   E = enviar chave ao Entra ID   R = retomar proteção'
        Write-Host '  S = suspender até o próximo reinício (atualização de BIOS)   Enter = voltar'
        $op = (Read-Host 'Escolha').Trim().ToUpper()
        if (-not $op) { return }
        if ($op -notin 'C', 'E', 'R', 'S') { Aviso 'Opção inválida.'; continue }
        $letra = (Read-Host "Unidade (Enter = $env:SystemDrive)").Trim().TrimEnd(':', '\')
        $unidade = if ($letra) { "$($letra.ToUpper()):" } else { $env:SystemDrive }
        $v = $volumes | Where-Object MountPoint -eq $unidade | Select-Object -First 1
        if (-not $v) { Erro "Unidade $unidade não encontrada."; continue }
        $chave = @($v.KeyProtector | Where-Object KeyProtectorType -eq 'RecoveryPassword') | Select-Object -First 1
        try {
            switch ($op) {
                'C' {
                    if (-not $chave) { Erro 'Essa unidade não tem chave de recuperação.'; break }
                    Aviso 'A chave destrava o disco: não envie por e-mail/chat nem deixe anotada à vista.'
                    Write-Host "  ID:    $($chave.KeyProtectorId.Trim('{}'))"
                    Write-Host "  Chave: $($chave.RecoveryPassword)" -ForegroundColor Yellow
                    Escrever-Log "BitLocker: mostrou a chave de recuperação de $unidade"
                }
                'E' {
                    if (-not $noEntra) { Erro 'Este PC não está no Entra ID.'; break }
                    if (-not $chave) { Erro 'Essa unidade não tem chave de recuperação.'; break }
                    BackupToAAD-BitLockerKeyProtector -MountPoint $unidade -KeyProtectorId $chave.KeyProtectorId -ErrorAction Stop | Out-Null
                    Ok "Chave de $unidade enviada ao Entra ID."
                    Escrever-Log "BitLocker: enviou a chave de $unidade ao Entra ID"
                }
                'R' {
                    Resume-BitLocker -MountPoint $unidade -ErrorAction Stop | Out-Null
                    Ok "Proteção de $unidade retomada."
                    Escrever-Log "BitLocker: retomou a proteção de $unidade"
                }
                'S' {
                    if (-not (Confirmar "Suspender a proteção de $unidade até o próximo reinício?")) { break }
                    Suspend-BitLocker -MountPoint $unidade -RebootCount 1 -ErrorAction Stop | Out-Null
                    Ok "Proteção de $unidade suspensa; volta sozinha depois do próximo reinício."
                    Escrever-Log "BitLocker: suspendeu $unidade por 1 reinício"
                }
            }
        } catch { Erro "Não foi possível: $($_.Exception.Message)" }
        Write-Host ''
        Read-Host 'Enter para atualizar a situação' | Out-Null
    }
}

function Ver-Log {
    Titulo 'Últimas ações registradas neste PC'
    if (Test-Path $Log) { Get-Content $Log -Tail 20 -Encoding UTF8 } else { Write-Host 'Ainda não há registros.' }
}

# ---------- Check-up completo ----------

# Roda os diagnósticos em sequência, sem perguntas, e grava tudo num relatório .txt para anexar ao chamado.
function Checkup-Completo {
    Titulo 'Check-up completo'
    $etapas = @(
        @('Especificações do computador', ${function:Especificacoes-Computador}),
        @('Diagnóstico de lentidão', ${function:Diagnostico-Lentidao}),
        @('Saúde do disco', ${function:Saude-Disco}),
        @('Eventos críticos', ${function:Eventos-Criticos}),
        @('Telas azuis', ${function:Analise-TelaAzul}),
        @('WMI', ${function:Reparar-WMI}),
        @('Perfis de usuário', ${function:Perfis-Usuario}),
        @('Dispositivos com erro', ${function:Dispositivos-ComErro}),
        @('Drivers desconhecidos', ${function:Drivers-Desconhecidos}),
        @('BitLocker', ${function:Status-BitLocker}),
        @('Bateria', ${function:Saude-Bateria}),
        @('Câmera, microfone e som', ${function:Audio-Camera}),
        @('Wi-Fi', ${function:Diagnostico-WiFi}),
        @('Vínculo com a Microsoft', ${function:Status-Microsoft365}),
        @('Conectividade', ${function:Testar-Conexao})
    )
    Aviso "Leva 1 a 2 minutos. Nada é alterado no PC; as perguntas das opções são puladas."
    $arquivo = Join-Path $PastaTI ('Checkup_{0}_{1:yyyy-MM-dd_HHmm}.txt' -f $env:COMPUTERNAME, (Get-Date))
    try { Start-Transcript -Path $arquivo -Force -ErrorAction Stop | Out-Null } catch { Erro "Não foi possível criar $arquivo"; return }
    Write-Host ("CHECK-UP COMPLETO - PC {0} - {1:dd/MM/yyyy HH:mm} - painel versão {2}" -f $env:COMPUTERNAME, (Get-Date), $VersaoPainel)
    $script:Automatico = $true
    try {
        $n = 0
        foreach ($e in $etapas) {
            $n++
            Write-Host ''
            Write-Host ("########## [{0}/{1}] {2} ##########" -f $n, $etapas.Count, $e[0]) -ForegroundColor Magenta
            try { & $e[1] } catch { Erro "$($e[0]): $($_.Exception.Message)" }
        }
    } finally {
        $script:Automatico = $false
        Stop-Transcript -ErrorAction SilentlyContinue | Out-Null
    }
    Write-Host ''
    Ok "Relatório salvo em $arquivo"
    Escrever-Log "Check-up completo: $arquivo"
    if (Confirmar 'Abrir a pasta do relatório?') { Start-Process explorer.exe -ArgumentList "/select,`"$arquivo`"" }
}

# ---------- Menu ----------

# Cada grupo lista suas opções na ordem em que aparecem. A numeração é gerada sozinha,
# em sequência (1, 2, 3...), então dá para incluir ou mover opções sem renumerar à mão.
# Grupo com uma opção só precisa da vírgula na frente: @(, @('...', ...)).
$grupos = [ordered]@{
    'DIAGNÓSTICO' = @(
        @('Check-up completo (relatório para o chamado)', ${function:Checkup-Completo}, '1 a 2 minutos'),
        @('Diagnóstico de lentidão (por que o PC está lento?)', ${function:Diagnostico-Lentidao}, 'cerca de 30 segundos'),
        @('Eventos críticos recentes (tela azul, desligamentos...)', ${function:Eventos-Criticos}, '30 segundos a 2 minutos'),
        @('Análise de tela azul (descobre o driver culpado)', ${function:Analise-TelaAzul}, 'menos de 30 segundos; a análise do driver leva de 1 a 5 minutos'),
        @('Monitor de recursos e processos', ${function:Monitor-Recursos}, 'menos de 10 segundos'),
        @('Informações do sistema', ${function:Info-Sistema}, 'menos de 10 segundos'),
        @('Especificações completas (memória, processador, discos...)', ${function:Especificacoes-Computador}, '10 a 30 segundos'),
        @('Câmera, microfone e som (reuniões)', ${function:Audio-Camera}, 'menos de 10 segundos'),
        @('Saúde da bateria (notebook)', ${function:Saude-Bateria}, 'menos de 10 segundos')
    )
    'LIMPEZA E DISCO' = @(
        @('Limpeza de arquivos temporários', ${function:Limpar-Temporarios}, '1 a 5 minutos'),
        @('Limpeza de disco avançada', ${function:Limpeza-Avancada}, '5 a 30 minutos'),
        @('O que mais ocupa espaço no disco (maiores pastas)', ${function:Maiores-Pastas}, '1 a 5 minutos'),
        @('Saúde do disco (HD/SSD)', ${function:Saude-Disco}, 'menos de 30 segundos'),
        @('Verificar o disco C:', ${function:Verificar-Disco}, '5 a 15 minutos')
    )
    'REPARO DO WINDOWS' = @(
        @('Criar ponto de restauração', ${function:Criar-PontoRestauracao}, '1 a 3 minutos'),
        @('Reparar a imagem do Windows (DISM): rode antes do SFC', ${function:Reparar-ImagemWindows}, '15 a 30 minutos', $true),
        @('Verificar e reparar arquivos do Windows (SFC): rode depois do DISM', ${function:Reparar-ArquivosWindows}, '10 a 20 minutos'),
        @('Reparar o menu Iniciar e a barra de tarefas', ${function:Reparar-MenuIniciar}, 'menos de 1 a 3 minutos, conforme a opção'),
        @('Reparar ou reinstalar os apps da Loja (Calculadora, Fotos...)', ${function:Reinstalar-AppsLoja}, '2 a 15 minutos, conforme a opção'),
        @('Reiniciar serviços travados (impressão, Update, pesquisa)', ${function:Reiniciar-Servicos}, 'menos de 1 minuto'),
        @('Programas que abrem com o Windows', ${function:Programas-Inicializacao}, 'menos de 30 segundos'),
        @('Sincronizar data e hora', ${function:Sincronizar-Horario}, 'menos de 30 segundos'),
        @('Corrigir registro do Windows (entradas quebradas)', ${function:Corrigir-Registro}, '1 a 3 minutos'),
        @('Reparar o WMI (inventário, antivírus ou Intune com erro)', ${function:Reparar-WMI}, 'menos de 1 minuto para testar; o reparo leva de 1 a 10 minutos')
    )
    'REDE E INTERNET' = @(
        @('Reset de rede (IP, Winsock e DNS)', ${function:Reset-Rede}, 'cerca de 1 minuto (e depois reiniciar o PC)'),
        @('Informações de rede', ${function:Info-Rede}, 'menos de 10 segundos'),
        @('Testes de conectividade', ${function:Testar-Conexao}, '30 segundos a 1 minuto'),
        @('Diagnóstico de Wi-Fi (sinal e quedas)', ${function:Diagnostico-WiFi}, 'menos de 30 segundos (relatório opcional: +1 minuto)'),
        @('Limpar cache de DNS', ${function:Limpar-DNS}, 'menos de 10 segundos'),
        @('Abrir Conexões de Rede', ${function:Abrir-ConexoesRede}, 'imediato')
    )
    'IMPRESSÃO' = @(
        @('Limpar fila de impressão travada', ${function:Limpar-FilaImpressao}, 'menos de 1 minuto'),
        @('Listar impressoras', ${function:Listar-Impressoras}, 'menos de 10 segundos')
    )
    'DRIVERS E ATUALIZAÇÕES' = @(
        @('Dispositivos com erro', ${function:Dispositivos-ComErro}, 'menos de 10 segundos'),
        @('Drivers desconhecidos (identificar o aparelho)', ${function:Drivers-Desconhecidos}, 'menos de 30 segundos'),
        @('Atualizar drivers (Windows Update)', ${function:Atualizar-Drivers}, '5 a 30 minutos', $true),
        @('Backup dos drivers', ${function:Backup-Drivers}, '2 a 10 minutos'),
        @('Restaurar drivers de um backup (após formatar)', ${function:Restaurar-Drivers}, '5 a 20 minutos'),
        @('Procurar atualizações do Windows', ${function:Atualizacoes-Windows}, 'menos de 1 minuto (o download continua em segundo plano)', $true),
        @('Programas instalados e atualizações (winget)', ${function:Programas-Instalados}, 'menos de 30 segundos para listar; atualizar leva de 5 a 30 minutos')
    )
    'DADOS DO USUÁRIO' = @(
        @('Backup dos dados do usuário (pastas, favoritos, Wi-Fi...)', ${function:Backup-DadosUsuario}, 'de minutos a horas (depende de quantos arquivos o usuário tem)'),
        @('Restaurar dados do usuário (após formatar)', ${function:Restaurar-DadosUsuario}, 'de minutos a horas (depende do tamanho do backup)')
    )
    'MICROSOFT 365' = @(
        @('Vínculo com a Microsoft (Entra/Intune)', ${function:Status-Microsoft365}, 'menos de 30 segundos'),
        @('Sincronizar com o Intune', ${function:Sincronizar-Intune}, '1 a 2 minutos', $true),
        @('Limpar cache do Teams', ${function:Limpar-CacheTeams}, 'cerca de 1 minuto'),
        @('Login do Office/Teams travado (pede senha, conta errada)', ${function:Limpar-LoginOffice}, '1 a 2 minutos'),
        @('Reparar Office e Outlook', ${function:Reparar-Office}, '5 a 60 minutos (depende do reparo escolhido)')
    )
    'SEGURANÇA' = @(
        @('Desligar/ligar Defender e Firewall', ${function:Defender-Firewall}, 'menos de 1 minuto'),
        @('Situação do BitLocker (chave de recuperação)', ${function:Status-BitLocker}, 'menos de 30 segundos')
    )
    'USUÁRIOS E PERFIS' = @(
        @('Perfis de usuário (temporário, corrompido, apagar antigos)', ${function:Perfis-Usuario}, 'menos de 30 segundos para listar; recriar perfil leva de 1 a 2 minutos'),
        @('Contas locais e administradores (senha, desbloquear, admin)', ${function:Contas-Locais}, 'menos de 30 segundos')
    )
    'TI' = @(
        @('Ferramenta de emergência (para quando o Windows não inicia)', ${function:Ferramenta-Emergencia}, 'imediato'),
        @('Abrir a Assistência Rápida (acesso remoto)', ${function:Abrir-AssistenciaRapida}, 'menos de 1 minuto', $true),
        @('Inventário de vários PCs da rede (relatório)', ${function:Inventario-Rede}, 'cerca de 10 segundos por PC'),
        @('Ver registro de ações deste PC', ${function:Ver-Log}, 'imediato')
    )
}

# Cada opção: @(texto, função, tempo estimado[, $true se precisa de internet]).
# Numera em sequência: $opcoes['n'] = a opção; $numeros['GRUPO'] = números do grupo.
$opcoes = [ordered]@{}
$numeros = [ordered]@{}
foreach ($g in $grupos.Keys) {
    $numeros[$g] = foreach ($item in $grupos[$g]) {
        $n = [string]($opcoes.Count + 1)
        $opcoes[$n] = $item
        $n
    }
}

function Mostrar-Menu {
    Clear-Host
    $usuario = Obter-UsuarioLogado
    Write-Host '============================================================' -ForegroundColor DarkCyan
    Write-Host '              PAINEL DE SUPORTE DA TI' -ForegroundColor Cyan
    Write-Host ("              versão $VersaoPainel") -ForegroundColor DarkGray
    Write-Host '============================================================' -ForegroundColor DarkCyan
    Write-Host (" PC: {0}   Usuário logado: {1}" -f $env:COMPUTERNAME, $(if ($usuario) { $usuario.Nome } else { '-' }))
    $s = Situacao-Protecao
    if ($s.Antivirus) { Write-Host " Antivírus: $($s.Antivirus)" -ForegroundColor DarkGray }
    if ($s.SemAntivirus) {
        $qual = if ($s.AntivirusParado) { "$($s.AntivirusParado) desligado ou vencido" } else { 'Defender DESLIGADO' }
        Write-Host " ATENÇÃO: PC sem antivírus ativo ($qual)." -ForegroundColor Red
    }
    # Nem todo antivírus registra o firewall dele no Windows: com um ativo, só informa, sem alarme.
    $alarmeFirewall = $s.SemFirewall -and -not $s.Antivirus
    if ($alarmeFirewall) { Write-Host ' ATENÇÃO: Firewall do Windows DESLIGADO.' -ForegroundColor Red }
    elseif ($s.SemFirewall) { Write-Host " Firewall do Windows desligado: confira se o firewall do $($s.Antivirus) está ligado." -ForegroundColor DarkGray }
    if ($s.SemAntivirus -or $alarmeFirewall) { Write-Host ' Religue em Segurança > Desligar/ligar Defender e Firewall.' -ForegroundColor Red }
    foreach ($g in $grupos.Keys) {
        Write-Host ''
        Write-Host "--- $g ---" -ForegroundColor DarkCyan
        foreach ($n in $numeros[$g]) { Write-Host (' [{0,2}] {1}' -f $n, $opcoes[$n][0]) }
    }
    Write-Host ''
    Write-Host ' [ 0] Sair'
    Write-Host ''
}

if (-not (Eh-Admin)) {
    Erro 'Abra pelo "Abrir Painel TI.bat" (ou como administrador). Algumas opções precisam de admin.'
    Read-Host 'Enter para sair' | Out-Null
    exit 1
}

Escrever-Log "Painel aberto (versão $VersaoPainel)"
try { Instalar-Emergencia | Out-Null } catch { Escrever-Log "Ferramenta de emergência: $($_.Exception.Message)" }
while ($true) {
    Mostrar-Menu
    $escolha = (Read-Host 'Escolha uma opção').Trim()
    if ($escolha -eq '0') { Escrever-Log 'Painel fechado'; break }
    if ($opcoes.Contains($escolha)) {
        if (-not (Confirmar-Opcao $opcoes[$escolha])) { continue }
        try { & $opcoes[$escolha][1] }
        catch { Erro $_.Exception.Message; Escrever-Log "ERRO na opção ${escolha}: $($_.Exception.Message)" }
        Pausar
    } else {
        Aviso 'Opção inválida.'
        Start-Sleep -Seconds 1
    }
}
