@echo off
rem Abre o Painel de Suporte da TI como administrador.
rem O PainelTI.ps1 precisa estar na mesma pasta deste arquivo.
set "PAINEL=%~dp0PainelTI.ps1"
if not exist "%PAINEL%" (
  echo Nao achei o PainelTI.ps1 nesta pasta. Extraia o .zip inteiro antes de abrir.
  pause
  exit /b 1
)
rem O script e lido como texto e enviado codificado (-EncodedCommand) para a janela de administrador:
rem - funciona mesmo com politica da empresa que bloqueia arquivos .ps1 (ExecutionPolicy por GPO);
rem - funciona com apostrofo, espaco ou acento no caminho da pasta.
powershell -NoProfile -ExecutionPolicy Bypass -Command "$p = $env:PAINEL.Replace([string][char]39, [string][char]39 * 2); $c = '$global:PainelArquivo = ''' + $p + '''; try { & ([scriptblock]::Create(([IO.File]::ReadAllText(''' + $p + ''') -replace ''(?m)^#Requires.*'', ''''))) } catch { Write-Host (''ERRO ao abrir o painel: '' + $_) -ForegroundColor Red; Read-Host ''Tire uma foto desta tela e aperte Enter para fechar'' }'; $b = [Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes($c)); try { Start-Process powershell -Verb RunAs -ArgumentList ('-NoProfile -ExecutionPolicy Bypass -EncodedCommand ' + $b) -ErrorAction Stop } catch { Write-Host 'Nao foi possivel abrir como administrador (permissao negada ou cancelada).'; exit 1 }"
if errorlevel 1 pause
