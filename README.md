# CryptoPro Manager

Интерактивная утилита PowerShell для обслуживания сертификатов и ключевых контейнеров **КриптоПро CSP** в Windows: поиск и удаление просроченных сертификатов, очистка записей реестра, просмотр сохранённых PIN/паролей и исправление привязок после смены буквы диска.

Interactive PowerShell utility for maintaining **CryptoPro CSP** certificates and key containers on Windows: finding and removing expired certificates, cleaning registry leftovers, viewing saved PINs/passwords, and repairing certificate links after a drive-letter change.

> Неофициальный проект. Not affiliated with CryptoPro.

---

## Русский

### Возможности

- Проверка личного хранилища `uMy`: срок действия, субъект, контейнер, SHA1-отпечаток.
- Удаление просроченных сертификатов и связанных контейнеров. Сертификат удаляется даже тогда, когда контейнер или носитель уже недоступен.
- Экспорт отчёта в текстовый файл.
- Перезапуск службы КриптоПро `cryptcp`.
- Очистка записей реестра `Settings\Keys` и `Settings\Users\<SID>\Keys`, включая машины и SID текущего пользователя, с защитой записей действующих сертификатов.
- Просмотр сохранённых PIN/паролей контейнеров через:

```text
csptest -passwd -showsaved -container "<имя контейнера>"
```

- Исправление ссылок сертификатов на контейнеры после смены буквы диска (например, `FAT12_D` → `FAT12_E`).
- Двуязычный интерфейс: русский и английский.
- Выбор языка при запуске, параметр `-Language ru|en` или смена языка пунктом меню 8.

### Требования

- Windows 10/11 или Windows Server.
- Windows PowerShell 5.1 или новее.
- Установленный КриптоПро CSP. Используются `csptest.exe`, `certmgr.exe` и `certutil.exe`.
- Права администратора.
- Файл скрипта должен быть сохранён в **UTF-8 с BOM** — это важно для корректной работы русской версии в PowerShell 5.1.

Пути по умолчанию:

```text
C:\Program Files\Crypto Pro\CSP\csptest.exe
C:\Program Files\Crypto Pro\CSP\certmgr.exe
```

Если КриптоПро установлен в другую папку, измените `$script:csptest` и `$script:certmgr` в начале скрипта.

### Запуск

Запустите PowerShell от имени администратора и выполните:

```powershell
Unblock-File .\CryptoPro-Manager.ps1
.\CryptoPro-Manager.ps1
```

При запуске без параметров появится выбор языка. Язык можно задать сразу:

```powershell
.\CryptoPro-Manager.ps1 -Language ru
.\CryptoPro-Manager.ps1 -Language en
```

Если политика запуска PowerShell мешает выполнить локальный скрипт:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\CryptoPro-Manager.ps1
```

### Пункты меню

| № | Пункт | Назначение |
|---|-------|------------|
| 1 | Проверить просроченные сертификаты | Показывает сертификаты в `uMy`, сроки действия и контейнеры |
| 2 | Удалить просроченные сертификаты | Удаляет просроченные контейнеры и записи сертификатов |
| 3 | Экспортировать отчёт в файл | Создаёт текстовый отчёт рядом со скриптом |
| 4 | Перезапустить службу КриптоПро | Останавливает и запускает `cryptcp` |
| 5 | Очистить просроченные/осиротевшие записи реестра | Удаляет лишние записи `Keys` и кэш паролей просроченных контейнеров |
| 6 | Просмотреть сохранённые PIN/пароли | Показывает сохранённые PIN/пароли живых контейнеров |
| 7 | Исправить буквы дисков | Обновляет ссылки сертификатов и `KeyDevices\default` |
| 8 | Сменить язык | Переключает русский/английский без перезапуска |
| 0 | Выход | Завершает работу |

### Пункт 6: сохранённые PIN/пароли

Утилита перечисляет живые контейнеры через:

```text
csptest -keyset -enum_cont -fqcn -verifycontext
```

и запрашивает сохранённые значения через `csptest -passwd -showsaved`. Записи кэша из `KeyDevices\passwords` сопоставляются с реальными контейнерами. PIN/пароли выводятся в открытом виде, поэтому скрипт запрашивает отдельное подтверждение.

На некоторых версиях КриптоПро CSP параметр `-showsaved` не показывает PIN для контейнеров на токенах. Это ограничение самого CSP, а не скрипта.

### Пункт 7: исправление букв дисков

Если контейнер раньше был на диске `D:`, а после подключения нового накопителя стал `E:`, сертификат может продолжать ссылаться на старый считыватель `FAT12_D`. Пункт 7:

- находит такие ссылки;
- сопоставляет их с единственным живым контейнером того же семейства с тем же именем;
- обновляет ссылку сертификата через `certutil -repairstore`;
- при необходимости обновляет `KeyDevices\default`;
- создаёт резервную копию **публичных** сертификатов и манифеста в `%LOCALAPPDATA%\CryptoPro-Manager\Backups`;
- проверяет результат через `certmgr`.

Неоднозначные и ненайденные привязки не изменяются автоматически. Токены и контейнеры без буквы диска не затрагиваются.

### Безопасность

- Действия по удалению сертификатов, контейнеров и записей реестра необратимы. Перед массовой очисткой сделайте резервную копию.
- Пункт 6 показывает секреты в открытом виде. Не запускайте его в записываемых сеансах, не публикуйте вывод и не сохраняйте технические журналы с PIN/паролями.
- Пункт 7 изменяет привязки сертификатов и `KeyDevices\default`. Перед изменениями создаётся резервная копия.
- Скрипт не экспортирует закрытые ключи и не предназначен для обхода лицензионных ограничений.
- Используйте только на своих компьютерах или с разрешения владельца.

### Лицензия

Лицензия пока не выбрана. Если планируется публичное использование и распространение, добавьте подходящую лицензию.

---

## English

### Features

- Scans the current user's `uMy` store: expiry date, subject, container, SHA1 thumbprint.
- Deletes expired certificates and their key containers. A certificate is removed even if its container or medium is already unavailable.
- Exports a plain-text report.
- Restarts the CryptoPro `cryptcp` service.
- Cleans `Settings\Keys` and `Settings\Users\<SID>\Keys` registry entries for the machine and the current user SID while protecting records used by valid certificates.
- Displays saved container PINs/passwords through:

```text
csptest -passwd -showsaved -container "<container name>"
```

- Repairs certificate-to-container links after a drive-letter change (for example, `FAT12_D` → `FAT12_E`).
- Bilingual UI: English and Russian.
- Language can be chosen at startup, with `-Language ru|en`, or from menu option 8.

### Requirements

- Windows 10/11 or Windows Server.
- Windows PowerShell 5.1 or newer.
- CryptoPro CSP installed. The script uses `csptest.exe`, `certmgr.exe`, and `certutil.exe`.
- Administrator privileges.
- Save the script as **UTF-8 with BOM** so the Russian UI works correctly in Windows PowerShell 5.1.

Default tool paths:

```text
C:\Program Files\Crypto Pro\CSP\csptest.exe
C:\Program Files\Crypto Pro\CSP\certmgr.exe
```

If CryptoPro is installed elsewhere, edit `$script:csptest` and `$script:certmgr` at the top of the script.

### Run

Start an elevated PowerShell and run:

```powershell
Unblock-File .\CryptoPro-Manager.ps1
.\CryptoPro-Manager.ps1
```

With no arguments, a language chooser is shown. You can also pass the language directly:

```powershell
.\CryptoPro-Manager.ps1 -Language ru
.\CryptoPro-Manager.ps1 -Language en
```

If the execution policy blocks local scripts:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\CryptoPro-Manager.ps1
```

### Menu options

| # | Option | Purpose |
|---|--------|---------|
| 1 | Check expired certificates | Lists `uMy` certificates, expiry dates, and containers |
| 2 | Delete expired certificates | Removes expired containers and certificate records |
| 3 | Export report | Writes a text report next to the script |
| 4 | Restart CryptoPro service | Stops and starts `cryptcp` |
| 5 | Clean expired/orphan registry entries | Removes stale `Keys` entries and password cache for expired containers |
| 6 | View saved PIN/password | Shows saved PINs/passwords for live containers |
| 7 | Fix container drive letters | Updates certificate links and `KeyDevices\default` |
| 8 | Change language | Switches between English and Russian without restart |
| 0 | Exit | Leaves the program |

### Option 6: saved PINs/passwords

The script enumerates live containers with:

```text
csptest -keyset -enum_cont -fqcn -verifycontext
```

and requests saved values with `csptest -passwd -showsaved`. Cache records under `KeyDevices\passwords` are matched to real containers. PINs/passwords are displayed in clear text, so a separate confirmation is required.

Some CryptoPro CSP versions do not show token PINs with `-showsaved`. That is a CSP limitation, not a script error.

### Option 7: drive-letter repair

If a container used to be on drive `D:` and moved to `E:` after a new disk was connected, a certificate may still reference the old reader `FAT12_D`. Option 7:

- finds such links;
- matches them to a unique live container in the same reader family with the same container name;
- updates the certificate link through `certutil -repairstore`;
- updates `KeyDevices\default` when needed;
- backs up **public** certificates and a manifest to `%LOCALAPPDATA%\CryptoPro-Manager\Backups`;
- verifies the result through `certmgr`.

Ambiguous or missing matches are not changed automatically. Tokens and containers without a drive letter are left untouched.

### Security

- Deleting certificates, containers, and registry records is irreversible. Back up important data before bulk cleanup.
- Option 6 displays secrets in clear text. Do not run it in recorded/shared sessions and do not publish its output or logs containing PINs/passwords.
- Option 7 modifies certificate associations and `KeyDevices\default`. A backup is created before changes.
- The script does not export private keys and is not intended to bypass license restrictions.
- Use it only on your own computers or with the owner's permission.

### License

No license has been selected yet. Add an appropriate license before public redistribution.

---

## Author

GitHub: [@arkeston](https://github.com/arkeston)

## Tested with

- Windows PowerShell 5.1.
- CryptoPro CSP with real key containers and certificates.
- Russian and English menu modes, saved-password lookup, and drive-letter repair.
