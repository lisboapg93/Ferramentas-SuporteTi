@echo off
rem ======================================================================
rem  RECUPERACAO DO WINDOWS - Painel TI
rem  Para quando o Windows nao inicia. Na tela azul de recuperacao:
rem  Solucionar problemas > Opcoes avancadas > Prompt de Comando, e digite
rem      C:\PainelTI\RECUPERAR       (se nao achar, tente D:\PainelTI\RECUPERAR)
rem  Roda so com CMD: o ambiente de recuperacao nao tem PowerShell.
rem  Textos sem acento de proposito: a tela de recuperacao nao mostra acentos.
rem  Mantenha VERSAO igual a $VersaoPainel do PainelTI.ps1.
rem ======================================================================
setlocal EnableExtensions EnableDelayedExpansion
set "VERSAO=3.5.0"
title Recuperacao do Windows - Painel TI %VERSAO%
set "AQUI=%~dp0"
set "LOG=%AQUI%recuperacao.log"
set "TMPD=%TEMP%"
if not defined TMPD set "TMPD=%SystemRoot%\Temp"
set "LETRAS=C D E F G H I J K L M N O P Q R S T U V W Y Z"
rem So roda na tela de recuperacao (WinRE/WinPE): a chave MiniNT so existe nela.
rem No Windows ligado, as opcoes mexeriam no sistema em uso.
reg query "HKLM\SYSTEM\CurrentControlSet\Control\MiniNT" >nul 2>&1
if errorlevel 1 (
    echo.
    echo Esta ferramenta so funciona na tela de recuperacao do Windows:
    echo Solucionar problemas, Opcoes avancadas, Prompt de Comando.
    echo Com o Windows ligado, use o Painel TI normal - Abrir Painel TI.bat.
    echo.
    pause
    exit /b 1
)
call :log "Ferramenta aberta, versao %VERSAO%"
set "FORCAR="
call :acharWindows

:menu
cls
echo ======================================================================
echo    RECUPERACAO DO WINDOWS - PAINEL TI      versao %VERSAO%
echo ======================================================================
if defined WIN (
    echo    Windows encontrado no disco %WIN%   !INFO!
) else (
    echo    Windows NAO encontrado. Disco com BitLocker? Use a opcao 2.
)
echo.
echo  --- ANTES DE TUDO ---
echo  [ 1] Salvar os arquivos do usuario num pendrive ou HD externo
echo  [ 2] Destravar disco com BitLocker - chave de recuperacao
echo  [ 3] Escolher outro disco com Windows
echo.
echo  --- WINDOWS NAO INICIA ---
echo  [ 4] Reparar a inicializacao - arquivos de boot
echo  [ 5] Desfazer atualizacao pela metade - PC reiniciando sem parar
echo  [ 6] Remover atualizacao recente
echo  [ 7] Remover driver instalado recentemente
echo  [ 8] Voltar para um ponto de restauracao
echo  [ 9] Ligar ou desligar o modo de seguranca
echo.
echo  --- REPAROS ---
echo  [10] Verificar e corrigir o disco - chkdsk
echo  [11] Reparar arquivos do Windows - SFC, nao precisa de pendrive
echo  [12] Reparar a imagem do Windows - DISM com pendrive de instalacao
echo.
echo  [13] Abrir o Bloco de Notas - para ver e copiar arquivos
echo  [ 0] Sair
echo.
set "OP="
set /p "OP=Escolha uma opcao: "
if "!OP!"=="0" goto sair
if "!OP!"=="1" goto salvar
if "!OP!"=="2" goto bitlocker
if "!OP!"=="3" goto outroWindows
if "!OP!"=="4" goto boot
if "!OP!"=="5" goto pendente
if "!OP!"=="6" goto remAtualizacao
if "!OP!"=="7" goto remDriver
if "!OP!"=="8" goto restaurar
if "!OP!"=="9" goto modoSeguro
if "!OP!"=="10" goto chkdsk
if "!OP!"=="11" goto sfc
if "!OP!"=="12" goto dism
if "!OP!"=="13" goto notas
goto menu

rem ---------------------------------------------------------------------
:salvar
call :titulo "Salvar os arquivos do usuario"
call :precisaWin || goto menu
set /a N=0
for /d %%U in ("%WIN%\Users\*") do (
    if /i not "%%~nxU"=="Public" (
        set /a N+=1
        set "USU!N!=%%~nxU"
        set "NOME=%%~nxU"
        echo   [!N!] !NOME!
    )
)
if !N! EQU 0 (
    echo Nenhuma pasta de usuario encontrada em %WIN%\Users.
    call :pausa
    goto menu
)
set "R="
set /p "R=Numero do usuario: "
set "USR="
for /l %%i in (1,1,!N!) do if "!R!"=="%%i" set "USR=!USU%%i!"
if not defined USR goto invalida
echo.
echo Unidades encontradas:
for %%L in (%LETRAS%) do (
    if exist "%%L:\" if /i not "%%L:"=="%WIN%" (
        set "LIVRE="
        for /f "delims=" %%A in ('dir %%L:\ /-c 2^>nul ^| findstr /c:"bytes"') do set "LIVRE=%%A"
        echo   %%L:   !LIVRE!
    )
)
set "R="
set /p "R=Letra da unidade de destino, ex.: E (Enter volta): "
if not defined R goto menu
set "DEST=!R:~0,1!:"
if not exist "!DEST!\" (
    echo Unidade !DEST! nao encontrada.
    call :pausa
    goto menu
)
if /i "!DEST!"=="X:" (
    echo [X] X: e a memoria da tela de recuperacao: some ao reiniciar. Escolha um pendrive ou HD.
    call :pausa
    goto menu
)
if /i "!DEST!"=="%WIN%" echo [AVISO] Aviso: destino no mesmo disco do Windows. Se for formatar, use um pendrive ou HD externo.
call :dataHora
set "ORIG=%WIN%\Users\!USR!"
set "PASTA=!DEST!\Backup_!USR!_!DH!"
echo.
echo Origem:  !ORIG!
echo Destino: !PASTA!
echo Copia Area de Trabalho, Documentos, Downloads, Imagens etc., os favoritos do Edge e do
echo Chrome e as assinaturas do Outlook. Arquivos do OneDrive que estao so na nuvem nao sao copiados.
call :confirmar "de minutos a horas, depende da quantidade de arquivos" || goto menu
call :log "Salvando os arquivos de !USR! em !PASTA!"
set "FALHA="
if not exist "%SystemRoot%\System32\robocopy.exe" (
    echo [X] Este ambiente de recuperacao nao tem o robocopy. Use o Bloco de Notas, opcao 13,
    echo     para copiar os arquivos, ou inicie pelo pendrive de instalacao do Windows.
    call :pausa
    goto menu
)
robocopy "!ORIG!" "!PASTA!" /E /R:1 /W:1 /XJ /XD AppData /NP /NDL /TEE /LOG:"!PASTA!_log.txt"
if errorlevel 8 set "FALHA=1"
call :copiarSeExistir "!ORIG!\AppData\Local\Microsoft\Edge\User Data\Default\Bookmarks" "!PASTA!\Favoritos Edge"
call :copiarSeExistir "!ORIG!\AppData\Local\Google\Chrome\User Data\Default\Bookmarks" "!PASTA!\Favoritos Chrome"
if exist "!ORIG!\AppData\Roaming\Microsoft\Signatures\" xcopy "!ORIG!\AppData\Roaming\Microsoft\Signatures" "!PASTA!\Assinaturas Outlook\" /E /C /I /Y /Q >nul
echo.
if defined FALHA (
    echo [X] Alguns arquivos nao foram copiados: veja o log em !PASTA!_log.txt
    call :log "Salvar arquivos de !USR!: terminou com falhas"
) else (
    echo [OK] Arquivos salvos em !PASTA!
    call :log "Salvar arquivos de !USR!: ok"
)
call :pausa
goto menu

rem ---------------------------------------------------------------------
:bitlocker
call :titulo "Destravar disco com BitLocker"
manage-bde -status
echo.
echo A chave de recuperacao tem 48 numeros em 8 grupos: 111111-222222-333333-...
echo Onde achar, em outro aparelho: https://aka.ms/myrecoverykey  ou o portal Entra/Intune
echo da empresa, ou a opcao "Situacao do BitLocker" do Painel TI, se a chave foi guardada antes.
set "R="
set /p "R=Letra do disco travado, ex.: C (Enter volta): "
if not defined R goto menu
set "DISCO=!R:~0,1!:"
set "CHAVE="
set /p "CHAVE=Chave de recuperacao: "
if not defined CHAVE goto menu
call :confirmar "menos de 1 minuto" || goto menu
manage-bde -unlock !DISCO! -RecoveryPassword !CHAVE!
set "RC=!errorlevel!"
set "CHAVE="
if not "!RC!"=="0" (
    echo [X] Nao destravou. Confira a letra do disco e a chave.
    call :log "BitLocker: falha ao destravar !DISCO!"
    call :pausa
    goto menu
)
echo [OK] Disco !DISCO! destravado.
call :log "BitLocker: disco !DISCO! destravado"
call :acharWindows
call :pausa
goto menu

rem ---------------------------------------------------------------------
:outroWindows
call :titulo "Escolher outro disco com Windows"
set "ANTES=%WIN%"
set "FORCAR=1"
call :acharWindows
set "FORCAR="
if not defined WIN if defined ANTES (
    set "WIN=!ANTES!"
    call :infoWindows
)
if not defined WIN echo Nenhum Windows encontrado. Se o disco tem BitLocker, use a opcao 2.
call :pausa
goto menu

rem ---------------------------------------------------------------------
:boot
call :titulo "Reparar a inicializacao do Windows"
call :precisaWin || goto menu
echo Recria os arquivos de inicializacao do Windows do disco %WIN%. Use quando aparece erro
echo de boot, "nenhum sistema operacional" ou o PC volta sempre para esta tela.
call :confirmar "menos de 1 minuto" || goto menu
call :log "Reparo da inicializacao de %WIN%"
bcdboot %WIN%\Windows
if not errorlevel 1 goto bootOk
echo Tentando de novo pela particao de inicializacao EFI...
set "EFI="
for %%L in (S R Q P O N M) do if not defined EFI if not exist "%%L:\" set "EFI=%%L:"
if not defined EFI (
    echo [X] Nenhuma letra livre para abrir a particao EFI.
    call :pausa
    goto menu
)
mountvol !EFI! /S >nul 2>&1
bcdboot %WIN%\Windows /s !EFI! /f ALL
set "RC=!errorlevel!"
mountvol !EFI! /D >nul 2>&1
if "!RC!"=="0" goto bootOk
echo [X] Nao consegui recriar a inicializacao, codigo !RC!. Rode a opcao 10 para verificar o disco.
call :log "Reparo da inicializacao: falhou, codigo !RC!"
call :pausa
goto menu
:bootOk
echo [OK] Inicializacao recriada. Saia e escolha "Continuar" para iniciar o Windows.
call :log "Reparo da inicializacao: ok"
call :pausa
goto menu

rem ---------------------------------------------------------------------
:pendente
call :titulo "Desfazer atualizacao pela metade"
call :precisaWin || goto menu
echo Cancela atualizacoes que ficaram pela metade. Use quando o PC fica reiniciando ou
echo trava em "Trabalhando nas atualizacoes".
call :confirmar "5 a 20 minutos" || goto menu
call :log "Desfazer atualizacoes pendentes em %WIN%"
dism /Image:%WIN%\ /ScratchDir:%WIN%\Windows\Temp /Cleanup-Image /RevertPendingActions
call :resultadoDism "Desfazer atualizacoes pendentes"
goto menu

rem ---------------------------------------------------------------------
:remAtualizacao
call :titulo "Remover atualizacao recente"
call :precisaWin || goto menu
echo Lendo as atualizacoes instaladas, ate 2 minutos...
dism /Image:%WIN%\ /ScratchDir:%WIN%\Windows\Temp /Get-Packages /Format:Table > "%TMPD%\pti_pacotes.txt"
if errorlevel 1 (
    type "%TMPD%\pti_pacotes.txt"
    echo [X] O DISM nao conseguiu ler as atualizacoes. Veja a mensagem acima.
    call :pausa
    goto menu
)
set /a N=0
for /f "tokens=1,2,4 delims=|" %%a in ('findstr /i /c:"RollupFix" /c:"Package_for_KB" "%TMPD%\pti_pacotes.txt"') do (
    for /f "tokens=1" %%n in ("%%a") do (
        set /a N+=1
        set "PKG!N!=%%n"
        echo   [!N!] %%n
        echo          situacao:%%b    instalado em:%%c
    )
)
if !N! EQU 0 (
    echo Nenhuma atualizacao removivel encontrada.
    call :pausa
    goto menu
)
echo.
echo Dica: a atualizacao mensal e a "RollupFix" com a data mais recente.
set "R="
set /p "R=Numero da atualizacao a remover (Enter volta): "
if not defined R goto menu
set "SEL="
for /l %%i in (1,1,!N!) do if "!R!"=="%%i" set "SEL=!PKG%%i!"
if not defined SEL goto invalida
echo Remover: !SEL!
call :confirmar "5 a 20 minutos" || goto menu
call :log "Removendo a atualizacao !SEL!"
dism /Image:%WIN%\ /ScratchDir:%WIN%\Windows\Temp /Remove-Package /PackageName:!SEL!
call :resultadoDism "Remover atualizacao"
goto menu

rem ---------------------------------------------------------------------
:remDriver
call :titulo "Remover driver instalado recentemente"
call :precisaWin || goto menu
echo Lendo os drivers de terceiros instalados...
dism /Image:%WIN%\ /ScratchDir:%WIN%\Windows\Temp /Get-Drivers /Format:Table > "%TMPD%\pti_drivers.txt"
if errorlevel 1 (
    type "%TMPD%\pti_drivers.txt"
    echo [X] O DISM nao conseguiu ler os drivers. Veja a mensagem acima.
    call :pausa
    goto menu
)
set /a N=0
for /f "tokens=1,2,4,5,6 delims=|" %%a in ('findstr /r /i /c:"^oem[0-9]*\.inf" "%TMPD%\pti_drivers.txt"') do (
    for /f "tokens=1" %%n in ("%%a") do (
        set /a N+=1
        set "DRV!N!=%%n"
        echo   [!N!] %%b  -  tipo:%%c  fabricante:%%d  data:%%e
    )
)
if !N! EQU 0 (
    echo Nenhum driver de terceiros encontrado.
    call :pausa
    goto menu
)
echo.
echo Dica: remova o driver instalado perto da data em que o problema comecou, ex.: video ou rede.
set "R="
set /p "R=Numero do driver a remover (Enter volta): "
if not defined R goto menu
set "SEL="
for /l %%i in (1,1,!N!) do if "!R!"=="%%i" set "SEL=!DRV%%i!"
if not defined SEL goto invalida
call :confirmar "menos de 2 minutos" || goto menu
call :log "Removendo o driver !SEL!"
dism /Image:%WIN%\ /ScratchDir:%WIN%\Windows\Temp /Remove-Driver /Driver:!SEL!
call :resultadoDism "Remover driver"
goto menu

rem ---------------------------------------------------------------------
:restaurar
call :titulo "Voltar para um ponto de restauracao"
call :precisaWin || goto menu
echo Volta o Windows para um ponto salvo antes do problema. Documentos e fotos nao mudam;
echo programas e drivers instalados depois do ponto sao removidos.
if not exist "%SystemRoot%\System32\rstrui.exe" (
    echo [X] A restauracao do sistema nao existe neste ambiente de recuperacao.
    call :pausa
    goto menu
)
call :confirmar "10 a 40 minutos" || goto menu
call :log "Restauracao do sistema em %WIN%"
start "" /wait "%SystemRoot%\System32\rstrui.exe" /offline:%WIN%\Windows=active
call :pausa
goto menu

rem ---------------------------------------------------------------------
:modoSeguro
call :titulo "Modo de seguranca"
echo   [1] Ligar o modo de seguranca
echo   [2] Ligar o modo de seguranca com rede - internet
echo   [3] Desligar o modo de seguranca - voltar ao normal
set "R="
set /p "R=Escolha (Enter volta): "
if "!R!"=="1" set "MS=minimal"
if "!R!"=="2" set "MS=network"
if "!R!"=="3" set "MS=desligar"
if not defined R goto menu
if not "!R!"=="1" if not "!R!"=="2" if not "!R!"=="3" goto invalida
echo.
echo Entrada de inicializacao que sera alterada:
bcdedit /enum {default} | findstr /i "description descri osdevice"
call :confirmar "imediato" || goto menu
if "!MS!"=="desligar" (
    bcdedit /deletevalue {default} safeboot
) else (
    bcdedit /set {default} safeboot !MS!
)
if errorlevel 1 (
    echo [X] Nao consegui alterar a inicializacao.
) else (
    if "!MS!"=="desligar" (
        echo [OK] O Windows volta a iniciar normalmente.
    ) else (
        echo [OK] O Windows vai iniciar em modo de seguranca ate voce desligar:
        echo      opcao 9 e depois 3 aqui, ou no Windows: Win+R, msconfig, aba Inicializacao do Sistema.
    )
)
call :log "Modo de seguranca: !MS!"
set "MS="
call :pausa
goto menu

rem ---------------------------------------------------------------------
:chkdsk
call :titulo "Verificar e corrigir o disco"
call :precisaWin || goto menu
call :confirmar "10 minutos a 1 hora, HD mecanico grande demora mais" || goto menu
call :log "chkdsk %WIN% /f"
chkdsk %WIN% /f
set "RC=!errorlevel!"
if !RC! GEQ 3 (
    echo [X] O chkdsk achou problemas que nao conseguiu corrigir, codigo !RC!. Salve os arquivos, opcao 1.
) else (
    echo [OK] Verificacao concluida, codigo !RC!.
)
call :log "chkdsk terminou com codigo !RC!"
call :pausa
goto menu

rem ---------------------------------------------------------------------
:sfc
call :titulo "Reparar arquivos do Windows - SFC"
call :precisaWin || goto menu
call :confirmar "10 a 30 minutos" || goto menu
call :log "SFC offline em %WIN%"
sfc /scannow /offbootdir=%WIN%\ /offwindir=%WIN%\Windows
call :log "SFC terminou com codigo !errorlevel!"
call :pausa
goto menu

rem ---------------------------------------------------------------------
:dism
call :titulo "Reparar a imagem do Windows - DISM"
call :precisaWin || goto menu
echo Sem internet aqui, o DISM precisa do pendrive de instalacao do Windows, da mesma
echo versao do PC. Windows instalado: !INFO!
set "FONTE="
set "ARQ="
for %%L in (%LETRAS%) do (
    if not defined FONTE if exist "%%L:\sources\install.wim" (
        set "FONTE=WIM"
        set "ARQ=%%L:\sources\install.wim"
    )
    if not defined FONTE if exist "%%L:\sources\install.esd" (
        set "FONTE=ESD"
        set "ARQ=%%L:\sources\install.esd"
    )
)
if not defined FONTE (
    for %%L in (%LETRAS%) do if exist "%%L:\sources\install.swm" echo [AVISO] %%L: tem o instalador dividido, install.swm. O DISM aqui precisa do install.wim ou install.esd inteiro.
    echo [X] Pendrive de instalacao nao encontrado. Conecte-o e escolha a opcao de novo.
    call :pausa
    goto menu
)
echo Usando: !ARQ!
dism /Get-WimInfo /WimFile:!ARQ!
set "IDX="
set /p "IDX=Numero do Indice da mesma edicao do PC, ex.: Pro (Enter volta): "
if not defined IDX goto menu
call :confirmar "15 a 45 minutos" || goto menu
call :log "DISM offline em %WIN% com !ARQ! indice !IDX!"
dism /Image:%WIN%\ /ScratchDir:%WIN%\Windows\Temp /Cleanup-Image /RestoreHealth /Source:!FONTE!:!ARQ!:!IDX! /LimitAccess
call :resultadoDism "DISM RestoreHealth"
goto menu

rem ---------------------------------------------------------------------
:notas
call :log "Abriu o Bloco de Notas"
echo No Bloco de Notas, use Arquivo, Abrir para navegar pelos discos e copiar arquivos.
start "" notepad.exe
goto menu

:invalida
echo Opcao invalida.
call :pausa
goto menu

:sair
call :log "Ferramenta fechada"
endlocal
exit /b 0

rem =====================================================================
rem  Sub-rotinas
rem =====================================================================

rem Procura discos com Windows. Um so: usa direto. Mais de um, ou FORCAR definido: pergunta.
:acharWindows
set "WIN="
set "INFO="
set /a N=0
for %%L in (%LETRAS%) do (
    if exist "%%L:\Windows\System32\config\SYSTEM" (
        set /a N+=1
        set "CAND!N!=%%L:"
    )
)
if !N! EQU 0 exit /b 0
if !N! EQU 1 if not defined FORCAR (
    set "WIN=!CAND1!"
    call :infoWindows
    exit /b 0
)
echo.
echo Discos com Windows:
for /l %%i in (1,1,!N!) do (
    echo   [%%i] !CAND%%i!
    call :listarUsuarios !CAND%%i!
)
:acharWindowsPergunta
set "R="
set /p "R=Numero do disco com o Windows a reparar (0 cancela): "
if "!R!"=="0" exit /b 1
for /l %%i in (1,1,!N!) do if "!R!"=="%%i" set "WIN=!CAND%%i!"
if not defined WIN goto acharWindowsPergunta
call :infoWindows
exit /b 0

:listarUsuarios
set "LISTA="
for /d %%U in ("%~1\Users\*") do if /i not "%%~nxU"=="Public" set "LISTA=!LISTA! %%~nxU"
echo        usuarios:!LISTA!
exit /b 0

rem Edicao e compilacao do Windows instalado, lidas do registro dele.
:infoWindows
set "EDICAO="
set "BUILD="
reg load HKLM\PTI_SOFT "%WIN%\Windows\System32\config\SOFTWARE" >nul 2>&1
if errorlevel 1 exit /b 0
for /f "tokens=2,*" %%a in ('reg query "HKLM\PTI_SOFT\Microsoft\Windows NT\CurrentVersion" /v EditionID 2^>nul ^| findstr /i "EditionID"') do set "EDICAO=%%b"
for /f "tokens=2,*" %%a in ('reg query "HKLM\PTI_SOFT\Microsoft\Windows NT\CurrentVersion" /v CurrentBuild 2^>nul ^| findstr /i "CurrentBuild"') do set "BUILD=%%b"
reg unload HKLM\PTI_SOFT >nul 2>&1
set "INFO=- edicao !EDICAO!, compilacao !BUILD!"
exit /b 0

:precisaWin
if defined WIN exit /b 0
echo.
echo Windows nao encontrado. Se o disco tem BitLocker, use a opcao 2.
call :pausa
exit /b 1

:confirmar
echo.
echo Tempo estimado: %~1
set "R="
set /p "R=Comecar agora? (S/N): "
if /i "!R!"=="S" exit /b 0
if /i "!R!"=="Y" exit /b 0
exit /b 1

:resultadoDism
set "RC=!errorlevel!"
if "!RC!"=="0" (
    echo [OK] %~1: concluido.
) else if "!RC!"=="3010" (
    echo [OK] %~1: concluido. Reinicie o PC.
) else (
    echo [X] %~1: falhou, codigo !RC!. Veja a mensagem acima.
)
call :log "%~1: codigo !RC!"
call :pausa
exit /b 0

:copiarSeExistir
if not exist "%~1" exit /b 0
if not exist "%~2\" mkdir "%~2" >nul 2>&1
copy /y "%~1" "%~2\" >nul 2>&1
exit /b 0

:dataHora
set "DH=%date%_%time:~0,5%"
set "DH=!DH:/=-!"
set "DH=!DH::=-!"
set "DH=!DH:.=-!"
set "DH=!DH:,=-!"
set "DH=!DH: =!"
exit /b 0

:titulo
cls
echo === %~1 ===
echo.
exit /b 0

:pausa
echo.
pause
exit /b 0

:log
(>>"%LOG%" echo [%date% %time%] %~1) 2>nul
exit /b 0
