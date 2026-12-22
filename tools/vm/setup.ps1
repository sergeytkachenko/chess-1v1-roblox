# Готує віртуальну машину Win11-Test, щоб вона тестувала й публікувала гру.
# Запускати на самому комп'ютері. Пароль vmadmin вводиться у вікні Windows і ніде не зберігається.
param([string]$VMName = 'Win11-Test', [string]$User = 'vmadmin', [string]$Repository = 'sergeytkachenko/chess-1v1-roblox')
$ErrorActionPreference = 'Stop'

$credential = Get-Credential -UserName $User -Message "Пароль користувача $User у віртуальній машині $VMName"
$token = gh api -X POST "repos/$Repository/actions/runners/registration-token" -q .token
if ($LASTEXITCODE -ne 0 -or -not $token) { throw 'GitHub не дав коду для реєстрації машини' }

Invoke-Command -VMName $VMName -Credential $credential -ArgumentList $token, $Repository -ScriptBlock {
    param($token, $repository)
    $ErrorActionPreference = 'Stop'
    $ProgressPreference = 'SilentlyContinue'
    [Net.ServicePointManager]::SecurityProtocol = 'Tls12'

    if (-not (Test-NetConnection github.com -Port 443 -InformationLevel Quiet -WarningAction SilentlyContinue)) {
        'Оновлюю мережеву адресу'
        ipconfig /release | Out-Null
        ipconfig /renew | Out-Null
        if (-not (Test-NetConnection github.com -Port 443 -InformationLevel Quiet -WarningAction SilentlyContinue)) {
            throw 'У віртуальній машині немає інтернету'
        }
    }

    function Install-Archive([string]$url, [string]$sha256, [string]$folder) {
        $archive = Join-Path $env:TEMP ([IO.Path]::GetFileName($url))
        Invoke-WebRequest $url -OutFile $archive -UseBasicParsing
        if ((Get-FileHash $archive -Algorithm SHA256).Hash -ne $sha256) { throw "Файл $url пошкоджений або підмінений" }
        Expand-Archive $archive $folder -Force
        Remove-Item $archive
    }

    # Машина не засинає, а скрипти збирання гри мають право запускатися.
    powercfg /change standby-timeout-ac 0
    Set-ExecutionPolicy RemoteSigned -Scope LocalMachine -Force

    'Ставлю Luau для тестів'
    Install-Archive 'https://github.com/luau-lang/luau/releases/download/0.751/luau-windows.zip' `
        '07381c4c45006cbf4e26082729163ad89a7dea41430430c5dbb1322ab99e1752' 'C:\luau'

    if (Test-Path 'C:\actions-runner\.runner') {
        'Виконавець GitHub уже налаштований'
    } else {
        'Ставлю виконавця GitHub'
        Install-Archive 'https://github.com/actions/runner/releases/download/v2.339.1/actions-runner-win-x64-2.339.1.zip' `
            'f9db00513c1fd98332b2a58c3a4ddc9598074e90f729f465c71a3057048ec54d' 'C:\actions-runner'
        Set-Location 'C:\actions-runner'
        # Попередження програми не мають обривати налаштування: успіх видно з коду завершення.
        $ErrorActionPreference = 'Continue'
        .\config.cmd --unattended --replace --url "https://github.com/$repository" --token $token `
            --name $env:COMPUTERNAME --labels chess-vm --runasservice
        if ($LASTEXITCODE -ne 0) { throw 'Не вдалося зареєструвати машину в GitHub' }
    }
    Get-Service 'actions.runner.*' | Select-Object Name, Status
}
'Готово: машина чекає на завдання.'
