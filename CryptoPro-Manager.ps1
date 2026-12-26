<#
.SYNOPSIS
    Interactive CryptoPro CSP Expired Certificate Manager with English and Russian UI
.DESCRIPTION
    Text menu: check, delete, export, restart service, clean expired/orphan registry entries,
    view saved container PIN/passwords, repair certificate links after a drive-letter change.
    All Russian regex patterns built from byte arrays at runtime.
    Language can be selected at startup or with: -Language en | -Language ru
    The script file itself must be saved as UTF-8 WITH BOM for Windows PowerShell 5.1.
.PARAMETER Language
    Optional UI language: en or ru. If omitted, the bilingual language menu is shown.
.NOTES
    Run as ADMINISTRATOR
#>

param(
    [ValidateSet('en', 'ru')]
    [string]$Language
)

$script:csptest = "C:\Program Files\Crypto Pro\CSP\csptest.exe"
$script:certmgr = "C:\Program Files\Crypto Pro\CSP\certmgr.exe"
$script:certutil = Join-Path $env:SystemRoot "System32\certutil.exe"
$script:lastCheckResult = $null
$script:UiLanguage = 'en'

# ─── UI LANGUAGE CATALOG ────────────────────────────────────────
# English text is the lookup key; missing entries safely fall back to English.
# The JSON block is embedded so the script remains a single file.
$script:RuText = @{}
$ruJson = @'
{
  "expired certificate": "просроченный сертификат",
  "orphan (no live container)": "осиротевшая запись (живой контейнер не найден)",
  "expired certificate password cache": "кэш пароля просроченного сертификата",
  "ambiguous: several live containers have the same name in this reader family": "неоднозначно: несколько живых контейнеров с одинаковым именем у этого семейства считывателей",
  "no live container with the same name was found": "живой контейнер с таким именем не найден",
  "provider metadata is incomplete": "неполные данные провайдера",
  "unsupported character in provider information": "недопустимый символ в данных провайдера",
  "certutil.exe not found": "certutil.exe не найден",
  "certutil exit 0": "код выхода certutil: 0",
  "certutil exit {0}": "код выхода certutil: {0}",
  "No container name candidates.": "Нет вариантов имени контейнера.",
  "  [ERROR] Administrator privileges required!": "  [ОШИБКА] Требуются права администратора!",
  "  Run PowerShell as Administrator.": "  Запустите PowerShell от имени администратора.",
  "  [ERROR] Not found: {0}": "  [ОШИБКА] Не найдено: {0}",
  "  Make sure CryptoPro CSP is installed.": "  Убедитесь, что установлен КриптоПро CSP.",
  "  Scanning uMy store...": "  Сканирование хранилища uMy...",
  "  [DEBUG] No certificate blocks matched.": "  [ОТЛАДКА] Не найдено ни одного блока сертификата.",
  "  Raw certmgr output (first 2000 chars):": "  Исходный вывод certmgr (первые 2000 символов):",
  "  (empty output)": "  (пустой вывод)",
  "  Found {0} certificate block(s). Parsing...": "  Найдено блоков сертификатов: {0}. Разбор...",
  "  [WARN] Cannot parse date '{0}' for '{1}'": "  [ПРЕДУПРЕЖДЕНИЕ] Не удалось разобрать дату '{0}' для '{1}'",
  "  Press Enter to return to menu": "  Нажмите Enter для возврата в меню",
  "|     CHECK EXPIRED CERTIFICATES           |": "|    ПРОВЕРКА ПРОСРОЧЕННЫХ СЕРТИФИКАТОВ    |",
  "  --- All certificates ---": "  --- Все сертификаты ---",
  "  No certificates found in uMy.": "  В хранилище uMy сертификаты не найдены.",
  "  --- Summary ---": "  --- Итоги ---",
  "  Total certificates:             {0}": "  Всего сертификатов:             {0}",
  "  Expired:                        {0}": "  Просрочено:                     {0}",
  "  Valid:                          {0}": "  Действующих:                    {0}",
  "  Containers (expired only):      {0}": "  Контейнеры (только просроченные): {0}",
  "  Mixed containers (do not del):  {0}": "  Смешанные контейнеры (не удалять): {0}",
  "  Safe to delete:": "  Можно безопасно удалить:",
  "|     DELETE EXPIRED CERTIFICATES          |": "|    УДАЛЕНИЕ ПРОСРОЧЕННЫХ СЕРТИФИКАТОВ    |",
  "  Using cached check result.": "  Используются данные последней проверки.",
  "  Nothing to delete.": "  Нечего удалять.",
  "  Key containers to delete ({0}):": "  Контейнеры ключей к удалению ({0}):",
  "  Certificate records to delete ({0}):": "  Записи сертификатов к удалению ({0}):",
  "  Certificate records are removed even when the container/media is unavailable.": "  Записи сертификатов удаляются, даже если контейнер или носитель недоступен.",
  "  Confirm deletion (Y/N)": "  Подтвердите удаление (Д/Н)",
  "  Cancelled.": "  Отменено.",
  "  [WARN] Could not enumerate live containers reliably.": "  [ПРЕДУПРЕЖДЕНИЕ] Не удалось надёжно перечислить живые контейнеры.",
  "  Found {0} FQCN(s) in stores.": "  Найдено FQCN в хранилищах: {0}.",
  "  [INFO] Container not found: {0}": "  [ИНФО] Контейнер не найден: {0}",
  "  Deleting container: {0} ... ": "  Удаление контейнера: {0} ... ",
  "OK": "ГОТОВО",
  "ERROR ({0})": "ОШИБКА ({0})",
  "  [WARN] SHA1 thumbprint not found in certmgr output for: {0}": "  [ПРЕДУПРЕЖДЕНИЕ] Отпечаток SHA1 не найден в выводе certmgr для: {0}",
  "  Deleting certificate: {0} ... ": "  Удаление сертификата: {0} ... ",
  "NOT FOUND": "НЕ НАЙДЕНО",
  "ERROR: {0}": "ОШИБКА: {0}",
  "  Deleted key containers: {0}": "  Удалено контейнеров ключей: {0}",
  "  Deleted certificates:   {0}": "  Удалено сертификатов:       {0}",
  "  Errors:                 {0}": "  Ошибок:                     {0}",
  "|     EXPORT REPORT TO FILE                |": "|          ЭКСПОРТ ОТЧЁТА В ФАЙЛ           |",
  "  Running scan...": "  Выполняется сканирование...",
  "  Report saved: {0}": "  Отчёт сохранён: {0}",
  "|     RESTART CRYPTOPRO SERVICE            |": "|       ПЕРЕЗАПУСК СЛУЖБЫ КРИПТОПРО        |",
  "  Stopping CryptSvc...": "  Остановка CryptSvc...",
  "  Starting CryptSvc...": "  Запуск CryptSvc...",
  "  Service restarted successfully.": "  Служба успешно перезапущена.",
  "  [WARN] Service may not be running. Check manually.": "  [ПРЕДУПРЕЖДЕНИЕ] Служба может не работать. Проверьте вручную.",
  "|  CLEAN EXPIRED/ORPHAN REGISTRY ENTRIES   |": "|   ОЧИСТКА ПРОСРОЧЕННЫХ ЗАПИСЕЙ РЕЕСТРА   |",
  "  Expired-only certificate containers: {0}": "  Контейнеры только с просроченными сертификатами: {0}",
  "  Enumerating live containers via csptest...": "  Перечисление живых контейнеров через csptest...",
  "  [WARN] No live containers confirmed. Orphan cleanup is disabled.": "  [ПРЕДУПРЕЖДЕНИЕ] Живые контейнеры не подтверждены. Очистка осиротевших записей отключена.",
  "  Live containers found: {0}": "  Найдено живых контейнеров: {0}",
  "  No CryptoPro key registry roots found in any known location.": "  Корневые ветки реестра CryptoPro не найдены ни в одном известном месте.",
  "  Registry key roots scanned:": "  Проверенные корневые ветки реестра:",
  "  Registry key entries scanned:       {0}": "  Проверено записей реестра:          {0}",
  "  Protected by valid certificate:     {0}": "  Защищено действующим сертификатом:  {0}",
  "  Left because container is live:     {0}": "  Оставлено, так как контейнер жив:    {0}",
  "  Left because CSP inventory failed:  {0}": "  Оставлено: перечисление CSP не удалось: {0}",
  "  Registry key entries to delete: {0}": "  Записей ключей реестра к удалению: {0}",
  "    [{0}] {1}": "    [{0}] {1}",
  "  Cached password records to delete: {0}": "  Записей кэша паролей к удалению: {0}",
  "    [password cache] {0}": "    [кэш паролей] {0}",
  "  Expired certificate records in uMy: {0}": "  Просроченных сертификатов в uMy: {0}",
  "  If their containers/media are missing, use menu option 2 to remove the certificate records.": "  Если контейнеры или носители отсутствуют, удалите записи сертификатов через пункт 2 меню.",
  "  Nothing to delete in the registry.": "  В реестре нечего удалять.",
  "  WARNING: deletion is irreversible and may remove private key material.": "  ВНИМАНИЕ: удаление необратимо и может уничтожить материал закрытого ключа.",
  "  Delete {0} registry record(s)? (Y/N)": "  Удалить записей реестра: {0}? (Д/Н)",
  "  Removing key: {0} ... ": "  Удаление ключа: {0} ... ",
  "  Removing password cache: {0} ... ": "  Удаление кэша паролей: {0} ... ",
  "  Removed registry keys:  {0}": "  Удалено ключей реестра:  {0}",
  "  Removed password cache: {0}": "  Удалено записей кэша паролей: {0}",
  "  Errors: {0}": "  Ошибок: {0}",
  "  Recommend restarting CryptoPro service (menu option 4).": "  Рекомендуется перезапустить службу КриптоПро (пункт 4 меню).",
  "|  VIEW SAVED CONTAINER PIN/PASSWORD       |": "|     ПРОСМОТР СОХРАНЁННЫХ PIN/ПАРОЛЕЙ     |",
  "  WARNING: PIN/password values are displayed in clear text.": "  ВНИМАНИЕ: PIN/пароли отображаются в открытом виде.",
  "  Do not use in recorded/shared sessions. The script does not write them to disk.": "  Не запускайте в записываемых или общих сеансах. Скрипт не записывает их на диск.",
  "  Live containers checked: {0}": "  Проверено живых контейнеров: {0}",
  "  Saved-password registry records: {0}": "  Записей кэша паролей в реестре: {0}",
  "  [WARN] csptest could not enumerate live containers.": "  [ПРЕДУПРЕЖДЕНИЕ] csptest не смог перечислить живые контейнеры.",
  "  Containers with a saved PIN/password ({0}):": "  Контейнеры с сохранённым PIN/паролем ({0}):",
  "        cache record: {0}": "        запись кэша: {0}",
  "  No live container returned a saved PIN/password.": "  Ни один живой контейнер не вернул сохранённый PIN/пароль.",
  "  Saved-password records exist in the registry, but CSP did not return a password for any live container.": "  Записи кэша паролей в реестре есть, но CSP не вернул пароль ни для одного живого контейнера.",
  "  Check that the key carrier is connected and that the script runs as the same Windows user.": "  Проверьте, что носитель ключа подключён, а скрипт запущен от имени того же пользователя Windows.",
  "  No saved-password registry records found either.": "  Записи кэша паролей в реестре также не найдены.",
  "  Saved-password roots checked:": "  Проверенные ветки кэша паролей:",
  "  [A] Show saved PIN/password for all listed containers": "  [В] Показать PIN/пароли для всех контейнеров из списка",
  "  [N] Show by number(s), e.g. 1,3,5 or 1-3": "  [Н] Показать по номерам, например 1,3,5 или 1-3",
  "  [M] Enter container name/FQCN manually": "  [Р] Ввести имя контейнера или FQCN вручную",
  "  [0] Back": "  [0] Назад",
  "  Select option": "  Выберите пункт",
  "  No containers to query.": "  Нет контейнеров для запроса.",
  "  Container number(s)": "  Номера контейнеров",
  "  No valid containers selected.": "  Не выбрано ни одного корректного контейнера.",
  "  Enter container name or FQCN (without < >)": "  Введите имя контейнера или FQCN (без < >)",
  "  Empty container name.": "  Имя контейнера пустое.",
  "  Invalid option.": "  Неверный пункт.",
  "  Querying {0} container(s):": "  Запрос контейнеров: {0}",
  "  Show saved PIN/password in clear text? (Y/N)": "  Показать сохранённые PIN/пароли в открытом виде? (Д/Н)",
  "  Container: {0}": "  Контейнер: {0}",
  "    Cache record: {0}": "    Запись кэша: {0}",
  "    PIN/password: {0}": "    PIN/пароль: {0}",
  "    Matched name: {0}": "    Совпавшее имя: {0}",
  "    No saved password.": "    Сохранённый пароль не найден.",
  "    Error: {0}": "    Ошибка: {0}",
  "    Saved password not detected (unexpected csptest output; raw output suppressed).": "    Сохранённый пароль не обнаружен (неожиданный вывод csptest; сырой вывод скрыт).",
  "    Tried names: {0}": "    Проверенные имена: {0}",
  "    csptest exit code: {0}": "    Код выхода csptest: {0}",
  "|  FIX DRIVE LETTERS IN CONTAINER PATHS    |": "|   ИСПРАВЛЕНИЕ БУКВ ДИСКОВ КОНТЕЙНЕРОВ    |",
  "  [WARN] csptest could not enumerate live containers. Automatic path matching is disabled.": "  [ПРЕДУПРЕЖДЕНИЕ] csptest не смог перечислить живые контейнеры. Автоматическое сопоставление путей отключено.",
  "  Live containers: {0}": "  Живых контейнеров: {0}",
  "  Certificate links with a stale drive-letter reader: {0}": "  Ссылок сертификатов на недоступный считыватель: {0}",
  "        old: {0}": "        было: {0}",
  "        new: {0}": "        стало: {0}",
  "  No certificate links with a stale drive-letter reader found.": "  Ссылки сертификатов на недоступный считыватель не найдены.",
  "  Not changed automatically: {0}": "  Не изменено автоматически: {0}",
  "    - [{0}] {1}": "    - [{0}] {1}",
  "    These links need a manual check: the matching live container must be unique.": "    Эти ссылки требуют ручной проверки: подходящий живой контейнер должен быть единственным.",
  "  Default CryptoPro reader (KeyDevices\\default) to update: {0}": "  Считыватель по умолчанию (KeyDevices\\default) к обновлению: {0}",
  "  Nothing to repair.": "  Нечего исправлять.",
  "  Only certificate-to-container links and the default reader are updated.": "  Обновляются только ссылки сертификат-контейнер и считыватель по умолчанию.",
  "  Certificates and private keys are not deleted or exported; no PIN/password is requested.": "  Сертификаты и закрытые ключи не удаляются и не экспортируются; PIN/пароль не запрашивается.",
  "  Apply {0} path correction(s)? (Y/N)": "  Применить исправлений путей: {0}? (Д/Н)",
  "  [ERROR] Backup failed; nothing was changed: {0}": "  [ОШИБКА] Не удалось создать резервную копию; ничего не изменено: {0}",
  "  Backup (public certificates + manifest): {0}": "  Резервная копия (публичные сертификаты и манифест): {0}",
  "  Updating certificate [{0}] {1} -> {2} ... ": "  Обновление сертификата [{0}] {1} -> {2} ... ",
  "  Verifying updated certificate links via certmgr...": "  Проверка обновлённых ссылок через certmgr...",
  "  [WARN] Verification failed for certificate {0}": "  [ПРЕДУПРЕЖДЕНИЕ] Не удалось проверить сертификат {0}",
  "  [ERROR] Could not update {0}: {1}": "  [ОШИБКА] Не удалось обновить {0}: {1}",
  "  Certificate links repaired:  {0} of {1}": "  Ссылок сертификатов исправлено: {0} из {1}",
  "  Default reader updated:      {0}": "  Считыватель по умолчанию обновлён: {0}",
  "  Errors:                      {0}": "  Ошибок:                      {0}",
  "  Backup: {0}": "  Резервная копия: {0}",
  "  Reopen CryptoPro tools or the signing application and try the certificate again.": "  Переоткройте инструменты КриптоПро или приложение подписи и повторите попытку с сертификатом.",
  "[EXPIRED]": "[ПРОСРОЧЕН]",
  "{0} d.": "{0} дн.",
  "CryptoPro CSP Certificate Report": "Отчёт по сертификатам CryptoPro CSP",
  "Generated: {0}": "Сформирован: {0}",
  "valid ({0} days)": "действителен (дней: {0})",
  "EXPIRED": "ПРОСРОЧЕН",
  "Subject:   {0}": "Субъект:   {0}",
  "Container: {0}": "Контейнер: {0}",
  "Thumbprint: {0}": "Отпечаток: {0}",
  "Expires:   {0}": "Истекает:  {0}",
  "Status:    {0}": "Статус:    {0}",
  "Safe to delete: {0}": "Можно безопасно удалить: {0}",
  "CRYPTOPRO CERT MANAGER": "МЕНЕДЖЕР СЕРТИФИКАТОВ CRYPTOPRO",
  "Check expired certificates": "Проверить просроченные сертификаты",
  "Delete expired certificates": "Удалить просроченные сертификаты",
  "Export report to file": "Экспортировать отчёт в файл",
  "Restart CryptoPro service": "Перезапустить службу КриптоПро",
  "Clean expired/orphan registry keys": "Очистить просроченные и осиротевшие записи реестра",
  "View saved container PIN/password": "Просмотреть сохранённые PIN/пароли контейнеров",
  "Fix container drive letters": "Исправить буквы дисков в путях контейнеров",
  "Change language": "Сменить язык",
  "Exit": "Выход",
  "  Goodbye!": "  До свидания!",
  "  Invalid option. Try again.": "  Неверный пункт. Повторите попытку.",
  "csptest {0} -> exit {1}": "csptest {0} -> код выхода {1}",
  "Public certificates and old/new certificate-to-container links only. No private keys or PIN/passwords.": "Только публичные сертификаты и старые/новые привязки сертификат-контейнер. Без закрытых ключей и PIN/паролей."
}
'@
$ruObject = $ruJson | ConvertFrom-Json
foreach ($property in $ruObject.PSObject.Properties) {
    $script:RuText[$property.Name] = [string]$property.Value
}

function T {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true, Position = 0)]
        [AllowEmptyString()]
        [string]$Key,
        [Parameter(Position = 1, ValueFromRemainingArguments = $true)]
        $Arguments
    )

    $text = $Key
    if ($script:UiLanguage -eq 'ru' -and $script:RuText.ContainsKey($Key)) {
        $text = [string]$script:RuText[$Key]
    }
    if ($null -ne $Arguments -and @($Arguments).Count -gt 0) {
        return [string]::Format([System.Globalization.CultureInfo]::InvariantCulture, $text, [object[]]@($Arguments))
    }
    return $text
}

function Test-UserConfirmed {
    param([string]$Answer)
    if ($null -eq $Answer) { return $false }
    $normalized = $Answer.Trim().ToUpperInvariant()
    return @('Y', 'YES', 'Д', 'ДА').Contains($normalized)
}

function Show-LanguageMenu {
    Clear-Host
    $width = 50
    $title = 'CRYPTOPRO MANAGER: LANGUAGE / ЯЗЫК'
    $border = '+' + ('-' * $width) + '+'
    $left = [int][Math]::Floor(($width - $title.Length) / 2)
    $right = $width - $title.Length - $left
    Write-Host $border -ForegroundColor Cyan
    Write-Host ('|' + (' ' * $left) + $title + (' ' * $right) + '|') -ForegroundColor Cyan
    Write-Host $border -ForegroundColor Cyan
    Write-Host ''
    Write-Host ('|' + '   [1] English'.PadRight($width) + '|') -ForegroundColor White
    Write-Host ('|' + '   [2] Русский'.PadRight($width) + '|') -ForegroundColor White
    Write-Host ('|' + '   [0] Exit / Выход'.PadRight($width) + '|') -ForegroundColor White
    Write-Host $border -ForegroundColor Cyan
    Write-Host ''
    $choice = Read-Host '  Select language / Выберите язык'
    if ($null -eq $choice) { return '' }
    switch ($choice.Trim()) {
        '1' { return 'en' }
        '2' { return 'ru' }
        '0' { return 'exit' }
        default { return '' }
    }
}

# ─── RUSSIAN KEYWORDS FROM BYTES (encoding-independent) ─────────
function Get-RuKeywords {
    $enc = [System.Text.Encoding]::UTF8
    return @{
        Subject   = $enc.GetString([byte[]](209,129,209,131,208,177,209,138,208,181,208,186,209,130))
        Expires   = $enc.GetString([byte[]](208,152,209,129,209,130,208,181,208,186,208,176,208,181,209,130))
        Container = $enc.GetString([byte[]](208,154,208,190,208,189,209,130,208,181,208,185,208,189,208,181,209,128))
        ProviderName = $enc.GetString([byte[]](208,152,208,188,209,143,32,208,191,209,128,208,190,208,178,208,176,208,185,208,180,208,181,209,128,208,176))
        ProviderInfo = $enc.GetString([byte[]](208,152,208,189,209,132,208,190,32,208,190,32,208,191,209,128,208,190,208,178,208,176,208,185,208,180,208,181,209,128,208,181))
        ProviderType = $enc.GetString([byte[]](208,162,208,184,208,191,32,208,191,209,128,208,190,208,178,208,176,208,185,208,180,208,181,209,128,208,176))
        KeyType      = $enc.GetString([byte[]](209,130,208,184,208,191,32,208,186,208,187,209,142,209,135,208,176))
        Flags        = $enc.GetString([byte[]](209,132,208,187,208,176,208,179,208,184))
    }
}

# ─── TOOL CHECK ──────────────────────────────────────────────────
function Test-CryptoProTools {
    foreach ($tool in @($script:csptest, $script:certmgr)) {
        if (-not (Test-Path $tool)) {
            Write-Host ""
            Write-Host (T '  [ERROR] Not found: {0}' $tool) -ForegroundColor Red
            Write-Host (T '  Make sure CryptoPro CSP is installed.') -ForegroundColor Yellow
            Write-Host ""
            return $false
        }
    }
    return $true
}

# ─── CERTIFICATE SCANNER ────────────────────────────────────────
function Get-CryptoProCertInfo {
    Write-Host (T '  Scanning uMy store...') -ForegroundColor Gray

    $kw = Get-RuKeywords

    $originalCP = [Console]::OutputEncoding.CodePage
    try { [Console]::OutputEncoding = [System.Text.Encoding]::GetEncoding(866) } catch {
        try { [Console]::OutputEncoding = [System.Text.Encoding]::Default } catch {}
    }

    $certOutput = & $script:certmgr -list -store uMy -v 2>&1 | Out-String

    try { [Console]::OutputEncoding = [System.Text.Encoding]::GetEncoding($originalCP) } catch {}

    $allBlocks = $certOutput -split '(?m)^\d+-{7,}\s*$'
    $subjectPattern = $kw.Subject + '\s*:'
    $certBlocks = $allBlocks | Where-Object { $_ -match $subjectPattern }

    $result = @{
        ExpiredContainers = [System.Collections.Generic.HashSet[string]]::new()
        ValidContainers   = [System.Collections.Generic.HashSet[string]]::new()
        Details           = [System.Collections.Generic.List[PSCustomObject]]::new()
    }

    if ($certBlocks.Count -eq 0) {
        Write-Host ""
        Write-Host (T '  [DEBUG] No certificate blocks matched.') -ForegroundColor Yellow
        Write-Host (T '  Raw certmgr output (first 2000 chars):') -ForegroundColor Yellow
        Write-Host "  -----------------------------------------------" -ForegroundColor Yellow
        $snippetLen = [Math]::Min(2000, $certOutput.Length)
        if ($snippetLen -gt 0) {
            Write-Host $certOutput.Substring(0, $snippetLen) -ForegroundColor Gray
        } else {
            Write-Host (T '  (empty output)') -ForegroundColor Gray
        }
        Write-Host "  -----------------------------------------------" -ForegroundColor Yellow
        Write-Host ""
        return $result
    }

    Write-Host (T '  Found {0} certificate block(s). Parsing...' $certBlocks.Count) -ForegroundColor Gray

    $expiresPattern = $kw.Expires + '\s*:\s*(\d{2}/\d{2}/\d{4})\s+(\d{2}:\d{2}:\d{2})'
    $containerPattern = $kw.Container + '\s*:\s*(.+?)(\r?\n|$)'
    $subjectFullPattern = $kw.Subject + '\s*:\s*(.+?)(\r?\n|$)'
    $thumbprintPattern = '(?im)^\s*.*SHA1.*:\s*(?:0[xX])?([0-9A-Fa-f]{40})\s*$'
    $providerNamePattern = $kw.ProviderName + '\s*:\s*(.+?)(\r?\n|$)'
    $providerInfoPattern = $kw.ProviderInfo + '\s*:\s*(.+?)(\r?\n|$)'
    $providerTypePattern = $kw.ProviderType + '\s*:\s*(\d+)'
    $keyTypePattern = $kw.KeyType + '\s*:\s*(\d+)'
    $flagsPattern = $kw.Flags + '\s*:\s*(0[xX][0-9A-Fa-f]+|\d+)'

    $dtfi = New-Object System.Globalization.DateTimeFormatInfo
    $dtfi.ShortDatePattern = "dd/MM/yyyy"
    $dtfi.DateSeparator = "/"

    foreach ($block in $certBlocks) {
        $expiryMatch = $block | Select-String -Pattern $expiresPattern
        if (-not $expiryMatch) { continue }
        $dateStr = $expiryMatch.Matches.Groups[1].Value.Trim()

        $containerMatch = $block | Select-String -Pattern $containerPattern
        $containerName = $null
        if ($containerMatch) { $containerName = $containerMatch.Matches.Groups[1].Value.Trim() }
        if ([string]::IsNullOrEmpty($containerName)) { continue }

        $subjectMatch = $block | Select-String -Pattern $subjectFullPattern
        $subject = "N/A"
        if ($subjectMatch) { $subject = $subjectMatch.Matches.Groups[1].Value.Trim() }

        $thumbprint = $null
        $thumbMatch = $block | Select-String -Pattern $thumbprintPattern
        if ($thumbMatch) {
            $thumbprint = $thumbMatch.Matches[0].Groups[1].Value.ToUpperInvariant()
        }

        # Keep the full CERT_KEY_PROV_INFO data so a changed drive letter can
        # be repaired without altering the provider, key kind, or key flags.
        $providerName = $null
        $providerType = $null
        $providerKeySpec = $null
        $providerFlags = $null
        $providerNameMatch = $block | Select-String -Pattern $providerNamePattern
        if ($providerNameMatch) {
            $providerName = $providerNameMatch.Matches[0].Groups[1].Value.Trim()
        }
        $providerInfoMatch = $block | Select-String -Pattern $providerInfoPattern
        if ($providerInfoMatch) {
            $providerInfoText = $providerInfoMatch.Matches[0].Groups[1].Value
            if ($providerInfoText -match $providerTypePattern) { $providerType = [int]$Matches[1] }
            if ($providerInfoText -match $keyTypePattern) { $providerKeySpec = [int]$Matches[1] }
            if ($providerInfoText -match $flagsPattern) {
                $flagText = $Matches[1]
                if ($flagText -match '^0[xX]([0-9A-Fa-f]+)$') {
                    $providerFlags = [Convert]::ToInt32($Matches[1], 16)
                } else {
                    $providerFlags = [int]$flagText
                }
            }
        }

        $expiryDate = $null
        try {
            $expiryDate = [datetime]::ParseExact($dateStr, "dd/MM/yyyy", $dtfi)
        } catch {
            try {
                $altDate = $dateStr -replace '/', '-'
                $expiryDate = [datetime]::ParseExact($altDate, "dd-MM-yyyy", $dtfi)
            } catch {
                try { $expiryDate = [datetime]$dateStr } catch {
                    Write-Host (T "  [WARN] Cannot parse date '{0}' for '{1}'" $dateStr $containerName) -ForegroundColor Yellow
                    continue
                }
            }
        }

        $isExpired = $expiryDate -lt (Get-Date)
        if ($isExpired) { [void]$result.ExpiredContainers.Add($containerName) }
        else { [void]$result.ValidContainers.Add($containerName) }

        $daysLeft = [math]::Round(($expiryDate - (Get-Date)).TotalDays)
        $detailObj = New-Object PSObject -Property @{
            Subject    = $subject
            Container  = $containerName
            ExpiresAt  = $expiryDate
            IsExpired  = $isExpired
            DaysLeft   = $daysLeft
            Thumbprint = $thumbprint
            ProviderName  = $providerName
            ProviderType  = $providerType
            KeySpec       = $providerKeySpec
            ProviderFlags = $providerFlags
        }
        $result.Details.Add($detailObj)
    }

    return $result
}

# ─── PAUSE HELPER ────────────────────────────────────────────────
function Show-Pause {
    Write-Host ""
    Read-Host (T '  Press Enter to return to menu')
}

# ─── SECTION 1: CHECK ───────────────────────────────────────────
function Invoke-Check {
    Clear-Host
    Write-Host "+------------------------------------------+" -ForegroundColor Cyan
    Write-Host (T '|     CHECK EXPIRED CERTIFICATES           |') -ForegroundColor Cyan
    Write-Host "+------------------------------------------+" -ForegroundColor Cyan
    Write-Host ""

    if (-not (Test-CryptoProTools)) { Show-Pause; return }

    $info = Get-CryptoProCertInfo
    $script:lastCheckResult = $info

    Write-Host ""
    Write-Host (T '  --- All certificates ---') -ForegroundColor Yellow

    if ($info.Details.Count -eq 0) {
        Write-Host (T '  No certificates found in uMy.') -ForegroundColor Gray
    } else {
        $sorted = $info.Details | Sort-Object ExpiresAt
        foreach ($c in $sorted) {
            $subj = $c.Subject
            if ($subj.Length -gt 55) { $subj = $subj.Substring(0, 55) }
            $days = T '[EXPIRED]'; $icon = "X"; $color = "Red"
            if (-not $c.IsExpired) { $days = T '{0} d.' $c.DaysLeft; $icon = "OK"; $color = "Green" }
            $line = "  [{0,-3}] {1,-55} {2,-12} {3}" -f $icon, $subj, $c.ExpiresAt.ToString("dd.MM.yyyy"), $days
            Write-Host $line -ForegroundColor $color
        }
    }

    $onlyExpired = @($info.ExpiredContainers | Where-Object { $_ -notin $info.ValidContainers })
    $mixedUse = @($info.ExpiredContainers | Where-Object { $_ -in $info.ValidContainers })
    $expiredCount = @($info.Details | Where-Object { $_.IsExpired }).Count
    $validCount = @($info.Details | Where-Object { -not $_.IsExpired }).Count

    Write-Host ""
    Write-Host (T '  --- Summary ---') -ForegroundColor Yellow
    Write-Host (T '  Total certificates:             {0}' $info.Details.Count)
    Write-Host (T '  Expired:                        {0}' $expiredCount)
    Write-Host (T '  Valid:                          {0}' $validCount)
    $expColor = "Green"; if ($onlyExpired.Count -gt 0) { $expColor = "Red" }
    Write-Host (T '  Containers (expired only):      {0}' $onlyExpired.Count) -ForegroundColor $expColor
    Write-Host (T '  Mixed containers (do not del):  {0}' $mixedUse.Count) -ForegroundColor Yellow

    if ($onlyExpired.Count -gt 0) {
        Write-Host ""
        Write-Host (T '  Safe to delete:') -ForegroundColor Red
        foreach ($name in $onlyExpired) { Write-Host "    - $name" }
    }

    Show-Pause
}

# ─── SECTION 2: DELETE ──────────────────────────────────────────
function Invoke-Delete {
    Clear-Host
    Write-Host "+------------------------------------------+" -ForegroundColor Red
    Write-Host (T '|     DELETE EXPIRED CERTIFICATES          |') -ForegroundColor Red
    Write-Host "+------------------------------------------+" -ForegroundColor Red
    Write-Host ""

    if (-not (Test-CryptoProTools)) { Show-Pause; return }

    if ($script:lastCheckResult) {
        Write-Host (T '  Using cached check result.') -ForegroundColor Gray
        $info = $script:lastCheckResult
    } else {
        $info = Get-CryptoProCertInfo
    }

    $toDeleteContainers = @($info.ExpiredContainers | Where-Object { $_ -notin $info.ValidContainers })
    $certsToDelete = @($info.Details | Where-Object {
        $_.IsExpired -and ($_.Container -notin $info.ValidContainers)
    })

    if ($toDeleteContainers.Count -eq 0 -and $certsToDelete.Count -eq 0) {
        Write-Host ""; Write-Host (T '  Nothing to delete.') -ForegroundColor Green
        Show-Pause; return
    }

    Write-Host ""
    if ($toDeleteContainers.Count -gt 0) {
        Write-Host (T '  Key containers to delete ({0}):' $toDeleteContainers.Count) -ForegroundColor Red
        foreach ($name in $toDeleteContainers) { Write-Host "    - $name" }
    }
    if ($certsToDelete.Count -gt 0) {
        Write-Host (T '  Certificate records to delete ({0}):' $certsToDelete.Count) -ForegroundColor Red
        foreach ($cert in $certsToDelete) {
            $subjectText = $cert.Subject
            if ($subjectText.Length -gt 70) { $subjectText = $subjectText.Substring(0, 70) }
            $thumbText = "no SHA1"
            if ($cert.Thumbprint) { $thumbText = $cert.Thumbprint }
            Write-Host ("    - " + $cert.ExpiresAt.ToString("dd.MM.yyyy") + "  " + $subjectText + "  [" + $thumbText + "]")
        }
    }

    Write-Host ""
    Write-Host (T '  Certificate records are removed even when the container/media is unavailable.') -ForegroundColor Gray

    $confirm = Read-Host (T '  Confirm deletion (Y/N)')
    if (-not (Test-UserConfirmed $confirm)) {
        Write-Host (T '  Cancelled.') -ForegroundColor Yellow; Show-Pause; return
    }

    $fqcnList = @()
    if ($toDeleteContainers.Count -gt 0) {
        # Build the complete FQCN list through the provider (all readers/stores).
        $inventory = Get-CryptoProLiveContainerInventory -CsptestPath $script:csptest
        $fqcnList = $inventory.Fqcns
        if (-not $inventory.Success) {
            Write-Host (T '  [WARN] Could not enumerate live containers reliably.') -ForegroundColor Yellow
        }
        Write-Host (T '  Found {0} FQCN(s) in stores.' $fqcnList.Count) -ForegroundColor Gray
    }

    $deletedContainers = 0
    $deletedCertificates = 0
    $errors = 0

    foreach ($cName in $toDeleteContainers) {
        $normalizedCName = ConvertTo-NormalizedContainerName $cName
        $matchedFqcn = $null
        foreach ($fqcn in $fqcnList) {
            $normalizedFqcn = ConvertTo-NormalizedContainerName $fqcn
            if ($normalizedFqcn.EndsWith('\' + $normalizedCName) -or $normalizedFqcn -eq $normalizedCName) {
                $matchedFqcn = $fqcn; break
            }
        }

        if (-not $matchedFqcn) {
            Write-Host (T '  [INFO] Container not found: {0}' $cName) -ForegroundColor Yellow
            continue
        }

        Write-Host (T '  Deleting container: {0} ... ' $matchedFqcn) -NoNewline
        $null = & $script:csptest -keyset -deletekey -container $matchedFqcn -silent 2>&1
        if ($LASTEXITCODE -eq 0) {
            Write-Host (T 'OK') -ForegroundColor Green
            $deletedContainers++
        } else {
            Write-Host (T 'ERROR ({0})' $LASTEXITCODE) -ForegroundColor Red
            $errors++
        }
    }

    $seenThumbprints = [System.Collections.Generic.HashSet[string]]::new()
    foreach ($cert in $certsToDelete) {
        if ([string]::IsNullOrEmpty($cert.Thumbprint)) {
            Write-Host (T '  [WARN] SHA1 thumbprint not found in certmgr output for: {0}' $cert.Subject) -ForegroundColor Yellow
            $errors++
            continue
        }
        if (-not $seenThumbprints.Add($cert.Thumbprint)) { continue }

        $certPath = "Cert:\CurrentUser\My\" + $cert.Thumbprint
        Write-Host (T '  Deleting certificate: {0} ... ' $cert.Thumbprint) -NoNewline
        try {
            if (-not (Test-Path -LiteralPath $certPath)) {
                Write-Host (T 'NOT FOUND') -ForegroundColor Yellow
                $errors++
                continue
            }
            Remove-Item -LiteralPath $certPath -Force -ErrorAction Stop
            Write-Host (T 'OK') -ForegroundColor Green
            $deletedCertificates++
        } catch {
            Write-Host (T 'ERROR: {0}' $_.Exception.Message) -ForegroundColor Red
            $errors++
        }
    }

    Write-Host ""
    Write-Host (T '  Deleted key containers: {0}' $deletedContainers)
    Write-Host (T '  Deleted certificates:   {0}' $deletedCertificates)
    if ($errors -gt 0) {
        Write-Host (T '  Errors:                 {0}' $errors) -ForegroundColor Red
    }

    $script:lastCheckResult = $null
    Show-Pause
}

# ─── SECTION 3: EXPORT ──────────────────────────────────────────
function Invoke-Export {
    Clear-Host
    Write-Host "+------------------------------------------+" -ForegroundColor Yellow
    Write-Host (T '|     EXPORT REPORT TO FILE                |') -ForegroundColor Yellow
    Write-Host "+------------------------------------------+" -ForegroundColor Yellow
    Write-Host ""

    if (-not (Test-CryptoProTools)) { Show-Pause; return }

    if (-not $script:lastCheckResult) {
        Write-Host (T '  Running scan...') -ForegroundColor Gray
        $script:lastCheckResult = Get-CryptoProCertInfo
    }

    $info = $script:lastCheckResult
    $timestamp = Get-Date -Format "yyyyMMdd_HHmmss"
    $outDir = "."; if ($PSScriptRoot) { $outDir = $PSScriptRoot }
    $outFile = Join-Path $outDir ("CryptoPro_Report_" + $timestamp + ".txt")

    $lines = [System.Collections.Generic.List[string]]::new()
    $lines.Add((T 'CryptoPro CSP Certificate Report'))
    $lines.Add((T 'Generated: {0}' (Get-Date -Format 'dd.MM.yyyy HH:mm:ss')))
    $lines.Add("=" * 70)
    $lines.Add("")

    $sorted = $info.Details | Sort-Object ExpiresAt
    foreach ($cert in $sorted) {
        $status = T 'valid ({0} days)' $cert.DaysLeft
        if ($cert.IsExpired) { $status = T 'EXPIRED' }
        $lines.Add((T 'Subject:   {0}' $cert.Subject))
        $lines.Add((T 'Container: {0}' $cert.Container))
        $lines.Add((T 'Thumbprint: {0}' $cert.Thumbprint))
        $lines.Add((T 'Expires:   {0}' $cert.ExpiresAt.ToString('dd.MM.yyyy')))
        $lines.Add((T 'Status:    {0}' $status))
        $lines.Add("-" * 70)
    }

    $onlyExpired = @($info.ExpiredContainers | Where-Object { $_ -notin $info.ValidContainers })
    $lines.Add("")
    $lines.Add((T 'Safe to delete: {0}' $onlyExpired.Count))
    foreach ($name in $onlyExpired) { $lines.Add("  - " + $name) }

    $lines | Out-File -FilePath $outFile -Encoding UTF8
    Write-Host (T '  Report saved: {0}' $outFile) -ForegroundColor Green
    Show-Pause
}

# ─── SECTION 4: RESTART SERVICE ─────────────────────────────────
function Invoke-RestartService {
    Clear-Host
    Write-Host "+------------------------------------------+" -ForegroundColor Magenta
    Write-Host (T '|     RESTART CRYPTOPRO SERVICE            |') -ForegroundColor Magenta
    Write-Host "+------------------------------------------+" -ForegroundColor Magenta
    Write-Host ""

    Write-Host (T '  Stopping CryptSvc...') -ForegroundColor Gray
    $null = net stop cryptcp 2>&1
    Write-Host (T '  Starting CryptSvc...') -ForegroundColor Gray
    $null = net start cryptcp 2>&1

    $svc = Get-Service -Name cryptcp -ErrorAction SilentlyContinue
    Write-Host ""
    if ($svc -and $svc.Status -eq 'Running') {
        Write-Host (T '  Service restarted successfully.') -ForegroundColor Green
    } else {
        Write-Host (T '  [WARN] Service may not be running. Check manually.') -ForegroundColor Yellow
    }
    Show-Pause
}

# ─── REGISTRY / CONTAINER HELPERS ───────────────────────────────
function ConvertTo-NormalizedContainerName {
    param([string]$Name)
    if ([string]::IsNullOrWhiteSpace($Name)) { return "" }
    $normalized = $Name.Trim().Replace('/', '\')
    if ($normalized.StartsWith('\\.\')) { $normalized = $normalized.Substring(4) }
    $normalized = $normalized.Trim('\')
    return $normalized.ToUpperInvariant()
}

function Add-ContainerNameSuffixes {
    param($Set, [string]$Name)
    if ($null -eq $Set -or [string]::IsNullOrWhiteSpace($Name)) { return }
    $normalized = ConvertTo-NormalizedContainerName $Name
    if ([string]::IsNullOrEmpty($normalized)) { return }
    [void]$Set.Add($normalized)
    $parts = @($normalized -split '\\')
    for ($i = 1; $i -lt $parts.Count; $i++) {
        $suffix = ($parts[$i..($parts.Count - 1)] -join '\')
        if (-not [string]::IsNullOrEmpty($suffix)) { [void]$Set.Add($suffix) }
    }
}

function Add-ContainerReference {
    param($Set, [string]$Name)
    if ($null -eq $Set -or [string]::IsNullOrWhiteSpace($Name)) { return }
    $normalized = ConvertTo-NormalizedContainerName $Name
    if ([string]::IsNullOrEmpty($normalized)) { return }
    [void]$Set.Add($normalized)
    if ($normalized.StartsWith('REGISTRY\')) {
        [void]$Set.Add($normalized.Substring(9))
    }
}

function ConvertTo-RegistryDisplayPath {
    param([string]$Path)
    if ([string]::IsNullOrEmpty($Path)) { return "" }
    return ($Path -replace '^HKLM:', 'HKEY_LOCAL_MACHINE' -replace '^HKCU:', 'HKEY_CURRENT_USER')
}

function Get-CurrentUserSid {
    try {
        return ([System.Security.Principal.WindowsIdentity]::GetCurrent()).User.Value
    } catch {
        return $null
    }
}

function Get-CryptoProRegistryRoots {
    param([ValidateSet('Keys', 'Passwords')][string]$Kind = 'Keys')

    $settingsRoots = @(
        "HKLM:\SOFTWARE\Crypto Pro\Settings",
        "HKLM:\SOFTWARE\WOW6432Node\Crypto Pro\Settings",
        "HKLM:\SOFTWARE\CryptoPro\Settings",
        "HKLM:\SOFTWARE\WOW6432Node\CryptoPro\Settings",
        "HKCU:\Software\Crypto Pro\Settings",
        "HKCU:\Software\CryptoPro\Settings"
    )
    $legacyRoots = @(
        "HKLM:\SOFTWARE\Crypto Pro\Cryptography\CurrentVersion\Parameters\Keys",
        "HKLM:\SOFTWARE\WOW6432Node\Crypto Pro\Cryptography\CurrentVersion\Parameters\Keys",
        "HKLM:\SOFTWARE\CryptoPro\CSP\CurrentVersion\Parameters\Keys",
        "HKLM:\SOFTWARE\WOW6432Node\CryptoPro\CSP\CurrentVersion\Parameters\Keys",
        "HKLM:\SOFTWARE\Crypto Pro\CSP\CurrentVersion\Parameters\Keys",
        "HKLM:\SOFTWARE\WOW6432Node\Crypto Pro\CSP\CurrentVersion\Parameters\Keys",
        "HKCU:\Software\Crypto Pro\Cryptography\CurrentVersion\Parameters\Keys"
    )

    $roots = [System.Collections.Generic.List[string]]::new()
    $seen = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)
    $currentSid = Get-CurrentUserSid

    $baseSuffixes = @('Keys')
    if ($Kind -eq 'Passwords') {
        # New CSP stores saved passwords under KeyDevices\passwords;
        # older builds used Settings\...\passwords directly.
        $baseSuffixes = @('KeyDevices\passwords', 'passwords')
    }

    foreach ($settings in $settingsRoots) {
        if (-not (Test-Path -LiteralPath $settings)) { continue }

        foreach ($suffix in $baseSuffixes) {
            $base = Join-Path $settings $suffix
            if (Test-Path -LiteralPath $base) {
                if ($seen.Add($base)) { [void]$roots.Add($base) }
            }
        }

        $usersPath = Join-Path $settings 'Users'
        if (Test-Path -LiteralPath $usersPath) {
            foreach ($sidKey in @(Get-ChildItem -LiteralPath $usersPath -ErrorAction SilentlyContinue)) {
                if (-not $sidKey.PSIsContainer) { continue }
                if (-not [string]::IsNullOrEmpty($currentSid) -and $sidKey.PSChildName -ne $currentSid) { continue }
                $sidBase = Join-Path $usersPath $sidKey.PSChildName
                foreach ($suffix in $baseSuffixes) {
                    $userRoot = Join-Path $sidBase $suffix
                    if (Test-Path -LiteralPath $userRoot) {
                        if ($seen.Add($userRoot)) { [void]$roots.Add($userRoot) }
                    }
                }
            }
        }
    }

    if ($Kind -eq 'Keys') {
        foreach ($legacy in $legacyRoots) {
            if (Test-Path -LiteralPath $legacy) {
                if ($seen.Add($legacy)) { [void]$roots.Add($legacy) }
            }
        }
    }

    return $roots
}

function Get-RegistryContainerSearchText {
    param([string]$PSPath)
    $texts = [System.Collections.Generic.List[string]]::new()
    try {
        $props = Get-ItemProperty -LiteralPath $PSPath -ErrorAction Stop
        foreach ($prop in $props.PSObject.Properties) {
            if ($prop.Name -like 'PS*') { continue }
            if ($prop.Name -match '\.key$') { continue }
            if ($prop.Name -ieq 'passwd') { continue }
            $value = $prop.Value
            if ($null -eq $value) { continue }
            if ($value -is [byte[]]) {
                if ($value.Length -gt 0) {
                    try { $texts.Add([System.Text.Encoding]::Unicode.GetString($value)) } catch {}
                    try { $texts.Add([System.Text.Encoding]::Default.GetString($value)) } catch {}
                }
            } elseif ($value -is [string[]]) {
                foreach ($item in $value) {
                    if ($null -ne $item) { $texts.Add([string]$item) }
                }
            } else {
                $texts.Add([string]$value)
            }
        }
    } catch {}
    return (($texts -join "`n").Replace('/', '\').ToUpperInvariant())
}

function Get-CryptoProLiveContainerInventory {
    param([string]$CsptestPath)

    $originalCP = [Console]::OutputEncoding.CodePage
    try { [Console]::OutputEncoding = [System.Text.Encoding]::GetEncoding(866) } catch {
        try { [Console]::OutputEncoding = [System.Text.Encoding]::Default } catch {}
    }

    $fqcns = [System.Collections.Generic.List[string]]::new()
    $nameSuffixes = [System.Collections.Generic.HashSet[string]]::new()
    $longNames = [System.Collections.Generic.HashSet[string]]::new()
    $errors = [System.Collections.Generic.List[string]]::new()

    $calls = @(
        @('-notime', '-keyset', '-enum_cont', '-fqcn', '-verifycontext'),
        @('-notime', '-keyset', '-enum_cont', '-fqcn', '-verifycontext', '-machinekeys')
    )

    foreach ($callArgs in $calls) {
        $out = & $CsptestPath @callArgs 2>&1 | Out-String
        $exitCode = $LASTEXITCODE
        if ($exitCode -ne 0) { $errors.Add((T 'csptest {0} -> exit {1}' ($callArgs -join ' ') $exitCode)) }

        foreach ($line in ($out -split "`r?`n")) {
            $trimmed = $line.Trim()
            if ([string]::IsNullOrEmpty($trimmed)) { continue }
            $pos = $trimmed.IndexOf('\\.\')
            if ($pos -lt 0) { continue }
            $candidate = $trimmed.Substring($pos)
            $tabPos = $candidate.IndexOf("`t")
            if ($tabPos -ge 0) { $candidate = $candidate.Substring(0, $tabPos) }
            $candidate = $candidate.Trim()
            if (-not $candidate.StartsWith('\\.\')) { continue }
            if (-not $fqcns.Contains($candidate)) { $fqcns.Add($candidate) }
        }
    }

    # Fallback for older CSP builds that do not support -enum_cont.
    if ($fqcns.Count -eq 0) {
        foreach ($reader in @('HDIMAGE', 'REGISTRY', 'SCARD', 'SMARTCARD', 'FAT12', 'FLASH')) {
            $readerPath = '\\.\' + $reader
            $out = & $CsptestPath -notime -enum -info -fqcnA $readerPath 2>&1 | Out-String
            foreach ($line in ($out -split "`r?`n")) {
                $trimmed = $line.Trim()
                if ([string]::IsNullOrEmpty($trimmed)) { continue }
                $pos = $trimmed.IndexOf('\\.\')
                if ($pos -lt 0) { continue }
                $candidate = $trimmed.Substring($pos).Trim()
                if (-not $candidate.StartsWith('\\.\')) { continue }
                if (-not $fqcns.Contains($candidate)) { $fqcns.Add($candidate) }
            }
        }
    }

    foreach ($fqcn in $fqcns) {
        $normalized = ConvertTo-NormalizedContainerName $fqcn
        if ([string]::IsNullOrEmpty($normalized)) { continue }
        Add-ContainerNameSuffixes $nameSuffixes $normalized
        $parts = @($normalized -split '\\')
        for ($i = 0; $i -lt $parts.Count; $i++) {
            $suffix = ($parts[$i..($parts.Count - 1)] -join '\')
            if ($suffix.Contains('\')) { [void]$longNames.Add($suffix) }
        }
    }

    try { [Console]::OutputEncoding = [System.Text.Encoding]::GetEncoding($originalCP) } catch {}

    return [PSCustomObject]@{
        Success   = ($fqcns.Count -gt 0)
        Names     = $nameSuffixes
        LongNames = $longNames
        Fqcns     = $fqcns
        Errors    = $errors
    }
}

function Test-RegistryRecordRelatedToName {
    param([string]$RelativeName, [string]$ContainerName)
    if ([string]::IsNullOrEmpty($RelativeName) -or [string]::IsNullOrEmpty($ContainerName)) { return $false }
    if ($RelativeName -eq $ContainerName) { return $true }
    if ($RelativeName.StartsWith($ContainerName + '\')) { return $true }
    if ($ContainerName.StartsWith($RelativeName + '\')) { return $true }
    return $false
}

# ─── SECTION 5: CLEAN EXPIRED / ORPHAN REGISTRY ENTRIES ─────────
function Invoke-CleanOrphanTokens {
    Clear-Host
    Write-Host "+------------------------------------------+" -ForegroundColor DarkCyan
    Write-Host (T '|  CLEAN EXPIRED/ORPHAN REGISTRY ENTRIES   |') -ForegroundColor DarkCyan
    Write-Host "+------------------------------------------+" -ForegroundColor DarkCyan
    Write-Host ""

    if (-not (Test-CryptoProTools)) { Show-Pause; return }

    $certInfo = Get-CryptoProCertInfo
    $script:lastCheckResult = $certInfo

    $validNameSuffixes = [System.Collections.Generic.HashSet[string]]::new()
    $validRefs = [System.Collections.Generic.HashSet[string]]::new()
    foreach ($container in $certInfo.ValidContainers) {
        $normalized = ConvertTo-NormalizedContainerName $container
        if ([string]::IsNullOrEmpty($normalized)) { continue }
        Add-ContainerNameSuffixes $validNameSuffixes $normalized
        Add-ContainerReference $validRefs $normalized
    }

    $expiredOnlyCertificates = @($certInfo.ExpiredContainers | Where-Object { $_ -notin $certInfo.ValidContainers })
    $expiredRefs = [System.Collections.Generic.HashSet[string]]::new()
    foreach ($container in $certInfo.ExpiredContainers) {
        $normalized = ConvertTo-NormalizedContainerName $container
        if ([string]::IsNullOrEmpty($normalized)) { continue }
        if ($validRefs.Contains($normalized)) { continue }
        Add-ContainerReference $expiredRefs $normalized
    }

    $validLongNames = [System.Collections.Generic.HashSet[string]]::new()
    foreach ($name in $validRefs) {
        if ($name.Contains('\')) { [void]$validLongNames.Add($name) }
    }
    $expiredLongNames = [System.Collections.Generic.HashSet[string]]::new()
    foreach ($name in $expiredRefs) {
        if ($name.Contains('\')) { [void]$expiredLongNames.Add($name) }
    }

    Write-Host ""
    Write-Host (T '  Expired-only certificate containers: {0}' $expiredOnlyCertificates.Count) -ForegroundColor Gray
    Write-Host (T '  Enumerating live containers via csptest...') -ForegroundColor Gray
    $inventory = Get-CryptoProLiveContainerInventory -CsptestPath $script:csptest

    if (-not $inventory.Success) {
        Write-Host (T '  [WARN] No live containers confirmed. Orphan cleanup is disabled.') -ForegroundColor Yellow
        foreach ($errorText in @($inventory.Errors | Select-Object -First 2)) {
            Write-Host ("    " + $errorText) -ForegroundColor DarkYellow
        }
    } else {
        Write-Host (T '  Live containers found: {0}' $inventory.Fqcns.Count) -ForegroundColor Gray
    }

    # ── Actual key-container entries (Keys / Users\<SID>\Keys) ──
    $keyRoots = Get-CryptoProRegistryRoots -Kind Keys
    $entries = [System.Collections.Generic.List[PSCustomObject]]::new()
    $rootReports = [System.Collections.Generic.List[PSCustomObject]]::new()
    $seenEntries = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)

    foreach ($root in $keyRoots) {
        $displayRoot = ConvertTo-RegistryDisplayPath $root
        $children = @(Get-ChildItem -LiteralPath $root -ErrorAction SilentlyContinue)
        $rootReports.Add([PSCustomObject]@{
            Path  = $displayRoot
            Count = $children.Count
        })

        foreach ($child in $children) {
            $regPath = ($child.PSPath -replace '^Microsoft\.PowerShell\.Core\\Registry::', '')
            if (-not $seenEntries.Add($regPath)) { continue }
            $entries.Add([PSCustomObject]@{
                KeyName    = $child.PSChildName
                RegPath    = $regPath
                PSPath     = $child.PSPath
                SearchText = (Get-RegistryContainerSearchText $child.PSPath)
                Reason     = ""
            })
        }
    }

    Write-Host ""
    if ($rootReports.Count -eq 0) {
        Write-Host (T '  No CryptoPro key registry roots found in any known location.') -ForegroundColor Yellow
    } else {
        Write-Host (T '  Registry key roots scanned:') -ForegroundColor Gray
        foreach ($report in $rootReports) {
            Write-Host ("    " + $report.Path + "  [" + $report.Count.ToString() + "]") -ForegroundColor DarkGray
        }
    }

    $keyCandidates = [System.Collections.Generic.List[PSCustomObject]]::new()
    $protectedCount = 0
    $liveCount = 0
    $unverifiedCount = 0

    foreach ($entry in $entries) {
        $keyNormalized = ConvertTo-NormalizedContainerName $entry.KeyName

        $protected = $validNameSuffixes.Contains($keyNormalized)
        if (-not $protected) {
            foreach ($validName in $validLongNames) {
                if ($entry.SearchText.Contains($validName)) { $protected = $true; break }
            }
        }
        if ($protected) { $protectedCount++; continue }

        $expired = $expiredRefs.Contains($keyNormalized)
        if (-not $expired) {
            foreach ($expiredName in $expiredLongNames) {
                if ($entry.SearchText.Contains($expiredName)) { $expired = $true; break }
            }
        }
        if ($expired) {
            $entry.Reason = "expired certificate"
            $keyCandidates.Add($entry)
            continue
        }

        $live = $inventory.Names.Contains($keyNormalized)
        if (-not $live) {
            foreach ($liveName in $inventory.LongNames) {
                if ($entry.SearchText.Contains($liveName)) { $live = $true; break }
            }
        }
        if ($live) { $liveCount++; continue }

        if ($inventory.Success) {
            $entry.Reason = "orphan (no live container)"
            $keyCandidates.Add($entry)
        } else {
            $unverifiedCount++
        }
    }

    # ── Cached PIN/password records for expired containers ──
    $passwordCandidates = [System.Collections.Generic.List[PSCustomObject]]::new()
    if ($expiredRefs.Count -gt 0) {
        $passwordRoots = Get-CryptoProRegistryRoots -Kind Passwords
        foreach ($passwordRoot in $passwordRoots) {
            $displayRoot = ConvertTo-RegistryDisplayPath $passwordRoot
            foreach ($child in @(Get-ChildItem -LiteralPath $passwordRoot -Recurse -ErrorAction SilentlyContinue)) {
                $regPath = ($child.PSPath -replace '^Microsoft\.PowerShell\.Core\\Registry::', '')
                if (-not $regPath.StartsWith($displayRoot, [System.StringComparison]::OrdinalIgnoreCase)) { continue }
                $relative = $regPath.Substring($displayRoot.Length).TrimStart('\')
                if ([string]::IsNullOrEmpty($relative)) { continue }

                try {
                    $props = Get-ItemProperty -LiteralPath $child.PSPath -ErrorAction Stop
                } catch {
                    continue
                }
                if (-not ($props.PSObject.Properties.Name -contains 'passwd')) { continue }

                $relativeNormalized = ConvertTo-NormalizedContainerName $relative
                $validRelated = $false
                foreach ($validName in $validRefs) {
                    if (Test-RegistryRecordRelatedToName -RelativeName $relativeNormalized -ContainerName $validName) {
                        $validRelated = $true
                        break
                    }
                }
                if ($validRelated) { continue }

                $expiredRelated = $false
                foreach ($expiredName in $expiredRefs) {
                    if ($relativeNormalized -eq $expiredName -or
                        $relativeNormalized.StartsWith($expiredName + '\')) {
                        $expiredRelated = $true
                        break
                    }
                }
                if (-not $expiredRelated) { continue }

                $passwordCandidates.Add([PSCustomObject]@{
                    RegPath  = $regPath
                    PSPath   = $child.PSPath
                    Relative = $relative
                    Reason   = "expired certificate password cache"
                })
            }
        }
    }

    $totalCandidates = $keyCandidates.Count + $passwordCandidates.Count

    Write-Host ""
    Write-Host (T '  Registry key entries scanned:       {0}' $entries.Count)
    Write-Host (T '  Protected by valid certificate:     {0}' $protectedCount)
    Write-Host (T '  Left because container is live:     {0}' $liveCount)
    if ($unverifiedCount -gt 0) {
        Write-Host (T '  Left because CSP inventory failed:  {0}' $unverifiedCount) -ForegroundColor Yellow
    }

    if ($keyCandidates.Count -gt 0) {
        Write-Host ""
        Write-Host (T '  Registry key entries to delete: {0}' $keyCandidates.Count) -ForegroundColor Red
        foreach ($candidate in ($keyCandidates | Sort-Object Reason, KeyName)) {
            Write-Host (T '    [{0}] {1}' (T $candidate.Reason) $candidate.KeyName) -ForegroundColor Yellow
            Write-Host ("      " + $candidate.RegPath) -ForegroundColor DarkGray
        }
    }

    if ($passwordCandidates.Count -gt 0) {
        Write-Host ""
        Write-Host (T '  Cached password records to delete: {0}' $passwordCandidates.Count) -ForegroundColor Red
        foreach ($candidate in ($passwordCandidates | Sort-Object Relative)) {
            Write-Host (T '    [password cache] {0}' $candidate.Relative) -ForegroundColor Yellow
        }
    }

    if ($expiredOnlyCertificates.Count -gt 0) {
        Write-Host ""
        Write-Host (T '  Expired certificate records in uMy: {0}' $expiredOnlyCertificates.Count) -ForegroundColor Yellow
        Write-Host (T '  If their containers/media are missing, use menu option 2 to remove the certificate records.') -ForegroundColor Yellow
    }

    if ($totalCandidates -eq 0) {
        Write-Host ""
        Write-Host (T '  Nothing to delete in the registry.') -ForegroundColor Green
        Show-Pause; return
    }

    Write-Host ""
    Write-Host (T '  WARNING: deletion is irreversible and may remove private key material.') -ForegroundColor Yellow
    $confirm = Read-Host (T '  Delete {0} registry record(s)? (Y/N)' $totalCandidates)
    if (-not (Test-UserConfirmed $confirm)) {
        Write-Host (T '  Cancelled.') -ForegroundColor Yellow; Show-Pause; return
    }

    $deletedKeys = 0
    $deletedPasswords = 0
    $deleteErrors = 0

    foreach ($candidate in $keyCandidates) {
        Write-Host (T '  Removing key: {0} ... ' $candidate.KeyName) -NoNewline
        try {
            Remove-Item -LiteralPath $candidate.PSPath -Recurse -Force -ErrorAction Stop
            Write-Host (T 'OK') -ForegroundColor Green
            $deletedKeys++
        } catch {
            Write-Host (T 'ERROR: {0}' $_.Exception.Message) -ForegroundColor Red
            $deleteErrors++
        }
    }

    foreach ($candidate in $passwordCandidates) {
        Write-Host (T '  Removing password cache: {0} ... ' $candidate.Relative) -NoNewline
        try {
            Remove-Item -LiteralPath $candidate.PSPath -Recurse -Force -ErrorAction Stop
            Write-Host (T 'OK') -ForegroundColor Green
            $deletedPasswords++
        } catch {
            Write-Host (T 'ERROR: {0}' $_.Exception.Message) -ForegroundColor Red
            $deleteErrors++
        }
    }

    Write-Host ""
    Write-Host (T '  Removed registry keys:  {0}' $deletedKeys) -ForegroundColor Green
    Write-Host (T '  Removed password cache: {0}' $deletedPasswords) -ForegroundColor Green
    if ($deleteErrors -gt 0) {
        Write-Host (T '  Errors: {0}' $deleteErrors) -ForegroundColor Red
    }
    Write-Host ""
    Write-Host (T '  Recommend restarting CryptoPro service (menu option 4).') -ForegroundColor Cyan

    Show-Pause
}
# ─── SECTION 6: VIEW SAVED CONTAINER PASSWORDS/PIN ──────────────
function ConvertTo-SelectedContainerIndices {
    param([string]$Selection, [int]$Count)
    $indices = [System.Collections.Generic.List[int]]::new()
    $seen = [System.Collections.Generic.HashSet[int]]::new()
    if ([string]::IsNullOrWhiteSpace($Selection)) { return $indices }

    foreach ($part in ($Selection -split ',')) {
        $token = $part.Trim()
        if ([string]::IsNullOrEmpty($token)) { continue }
        if ($token -match '^(\d+)$') {
            $n = [int]$Matches[1]
            if ($n -ge 1 -and $n -le $Count -and $seen.Add($n)) {
                [void]$indices.Add($n - 1)
            }
        } elseif ($token -match '^(\d+)\s*-\s*(\d+)$') {
            $from = [int]$Matches[1]
            $to = [int]$Matches[2]
            if ($from -gt $to) { $swap = $from; $from = $to; $to = $swap }
            for ($n = $from; $n -le $to; $n++) {
                if ($n -ge 1 -and $n -le $Count -and $seen.Add($n)) {
                    [void]$indices.Add($n - 1)
                }
            }
        }
    }
    return $indices
}

function Get-ContainerQueryCandidates {
    param([string]$ContainerName)
    $candidates = [System.Collections.Generic.List[string]]::new()
    $seen = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)
    if ([string]::IsNullOrWhiteSpace($ContainerName)) { return $candidates }

    $value = $ContainerName.Trim().Replace('/', '\')
    $hadDevicePrefix = $value.StartsWith('\\.\')
    if ($hadDevicePrefix) { $value = $value.Substring(4) }
    $value = $value.Trim('\')
    if ([string]::IsNullOrEmpty($value)) { return $candidates }

    $variants = [System.Collections.Generic.List[string]]::new()
    if ($hadDevicePrefix) {
        [void]$variants.Add('\\.\' + $value)
        [void]$variants.Add($value)
    } else {
        [void]$variants.Add($value)
        [void]$variants.Add('\\.\' + $value)
    }

    $parts = @($value -split '\\')
    if ($parts.Count -gt 1) {
        $rest = ($parts[1..($parts.Count - 1)] -join '\')
        if (-not [string]::IsNullOrEmpty($rest)) {
            [void]$variants.Add($rest)
            [void]$variants.Add('\\.\' + $rest)
        }
        [void]$variants.Add($parts[$parts.Count - 1])
    } else {
        [void]$variants.Add('REGISTRY\' + $value)
        [void]$variants.Add('\\.\REGISTRY\' + $value)
    }

    if ($value.StartsWith('REGISTRY\')) {
        [void]$variants.Add($value.Substring(9))
    }

    foreach ($variant in $variants) {
        if ([string]::IsNullOrWhiteSpace($variant)) { continue }
        $variant = $variant.Trim()
        if ($seen.Add($variant)) { [void]$candidates.Add($variant) }
    }
    return $candidates
}

function Get-CryptoProSavedPasswordRecords {
    $records = [System.Collections.Generic.List[PSCustomObject]]::new()
    $seen = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)

    foreach ($root in @(Get-CryptoProRegistryRoots -Kind Passwords)) {
        $displayRoot = ConvertTo-RegistryDisplayPath $root
        foreach ($child in @(Get-ChildItem -LiteralPath $root -Recurse -ErrorAction SilentlyContinue)) {
            $regPath = ($child.PSPath -replace '^Microsoft\.PowerShell\.Core\\Registry::', '')
            if (-not $regPath.StartsWith($displayRoot, [System.StringComparison]::OrdinalIgnoreCase)) { continue }
            $relative = $regPath.Substring($displayRoot.Length).TrimStart('\')
            if ([string]::IsNullOrEmpty($relative)) { continue }
            if (-not $seen.Add($regPath)) { continue }

            try {
                $props = Get-ItemProperty -LiteralPath $child.PSPath -ErrorAction Stop
            } catch {
                continue
            }
            if (-not ($props.PSObject.Properties.Name -contains 'passwd')) { continue }

            $records.Add([PSCustomObject]@{
                Relative = $relative
                RegPath  = $regPath
                PSPath   = $child.PSPath
            })
        }
    }

    return $records
}

function Get-CryptoProContainerNameParts {
    param([string]$Name)
    if ([string]::IsNullOrWhiteSpace($Name)) { return $null }
    $value = $Name.Trim().Replace('/', '\')
    $hadDevicePrefix = $value.StartsWith('\\.\')
    if ($hadDevicePrefix) { $value = $value.Substring(4) }
    $value = $value.Trim('\')
    if ([string]::IsNullOrEmpty($value)) { return $null }
    $parts = @($value -split '\\')
    $leaf = ''
    if ($parts.Count -gt 1) { $leaf = ($parts[1..($parts.Count - 1)] -join '\') }
    return [PSCustomObject]@{
        HadDevicePrefix = $hadDevicePrefix
        Reader          = $parts[0]
        Leaf            = $leaf
        Core            = $value
    }
}

function Get-CryptoProSavedPasswordRecordToken {
    param([string]$RecordRelative)
    if ([string]::IsNullOrWhiteSpace($RecordRelative)) { return '' }
    $parts = @($RecordRelative.Trim().Replace('/', '\') -split '\\')
    $leaf = $parts[$parts.Count - 1]
    if ($leaf -match '^(.+?)\.\d{3}$') { return $Matches[1] }
    return $leaf
}

function Test-CryptoProSavedPasswordRecordMatchesContainerName {
    param([string]$RecordRelative, [string]$ContainerName)
    $token = Get-CryptoProSavedPasswordRecordToken -RecordRelative $RecordRelative
    $containerParts = Get-CryptoProContainerNameParts -Name $ContainerName
    if ([string]::IsNullOrEmpty($token) -or $null -eq $containerParts) { return $false }
    $leaf = $containerParts.Leaf
    if ([string]::IsNullOrEmpty($leaf)) { return $false }
    if ($leaf.Equals($token, [System.StringComparison]::OrdinalIgnoreCase)) { return $true }
    if ($leaf.StartsWith($token + '@', [System.StringComparison]::OrdinalIgnoreCase)) { return $true }
    return $false
}

function Get-CryptoProSavedPasswordInventory {
    $inventory = Get-CryptoProLiveContainerInventory -CsptestPath $script:csptest
    $records = @(Get-CryptoProSavedPasswordRecords | Sort-Object Relative)
    $targets = [System.Collections.Generic.List[PSCustomObject]]::new()
    $probed = 0

    # Query the containers that CSP can actually open right now. The cache
    # below Settings\...\KeyDevices\passwords is keyed by volume ID and file
    # name, not by the current drive-letter reader (FAT12_E in this case), so
    # those registry keys must not be passed to -container directly.
    foreach ($fqcn in @($inventory.Fqcns)) {
        $probed++
        $probe = Find-CsptestSavedPasswordResult -Container $fqcn
        if ($probe.Found -and -not [string]::IsNullOrEmpty($probe.Saved)) {
            $matchedRecord = $null
            foreach ($record in $records) {
                if (Test-CryptoProSavedPasswordRecordMatchesContainerName -RecordRelative $record.Relative -ContainerName $fqcn) {
                    $matchedRecord = $record
                    break
                }
            }
            $cacheRelative = $null
            if ($null -ne $matchedRecord) { $cacheRelative = $matchedRecord.Relative }
            $targets.Add([PSCustomObject]@{
                Container   = $fqcn
                Saved       = $probe.Saved
                MatchedName = $probe.Container
                CacheRecord = $cacheRelative
                Probe       = $probe
            })
        }
    }

    return [PSCustomObject]@{
        Inventory    = $inventory
        CacheRecords = $records
        Targets      = $targets
        Probed       = $probed
    }
}

function Get-CsptestSavedPasswordResult {
    param([string]$Container)
    $out = & $script:csptest -passwd -showsaved -container $Container 2>&1 | Out-String
    $exitCode = $LASTEXITCODE
    $saved = $null
    $found = $false
    $noSaved = $false
    $errorLine = $null
    $captureNextLine = $false

    foreach ($line in ($out -split "`r?`n")) {
        # On CryptoPro CSP 5.x the value is printed on the line AFTER
        # "Saved container password:". Some builds print it on the same line.
        if ($captureNextLine) {
            if ($line.Length -gt 0) {
                $saved = $line
                $found = $true
                $captureNextLine = $false
            }
            continue
        }
        if ($line -match '(?i)^\s*Saved(?:\s+container)?\s+password\s*:\s*(.*)$') {
            $sameLineValue = $Matches[1]
            if ($sameLineValue.Length -gt 0) {
                $saved = $sameLineValue
                $found = $true
            } else {
                $captureNextLine = $true
            }
        } elseif ($line -match '(?i)There is no saved password|no saved password') {
            $noSaved = $true
        } elseif ($line -match '(?i)^\s*Error\s+0x[0-9A-Fa-f]+') {
            if ([string]::IsNullOrEmpty($errorLine)) { $errorLine = $line.Trim() }
        } elseif ($line -match '(?i)ErrorCode:\s*0x([0-9A-Fa-f]+)') {
            if ($Matches[1] -notmatch '^0+$' -and [string]::IsNullOrEmpty($errorLine)) {
                $errorLine = ($line.Trim() -replace '^.*?\[ErrorCode:', '[ErrorCode:')
            }
        } elseif ($line -match '(?i)An error occurred|Error occurred get_saved_password|Error number|not found|cannot|could not') {
            if ([string]::IsNullOrEmpty($errorLine)) { $errorLine = $line.Trim() }
        }
    }

    return [PSCustomObject]@{
        Container = $Container
        Output    = $out
        ExitCode  = $exitCode
        Found     = $found
        Saved     = $saved
        NoSaved   = $noSaved
        ErrorLine = $errorLine
    }
}

function Find-CsptestSavedPasswordResult {
    param([string]$Container)
    $candidates = @(Get-ContainerQueryCandidates -ContainerName $Container)
    $noSavedResult = $null
    $errorResult = $null
    $lastResult = $null

    foreach ($candidate in $candidates) {
        $result = Get-CsptestSavedPasswordResult -Container $candidate
        $lastResult = $result
        if ($result.Found) {
            $result | Add-Member -NotePropertyName Tried -NotePropertyValue $candidates -Force
            return $result
        }
        if ($result.NoSaved -and $null -eq $noSavedResult) { $noSavedResult = $result }
        if ((-not [string]::IsNullOrEmpty($result.ErrorLine)) -and $null -eq $errorResult) { $errorResult = $result }
    }

    $final = $null
    if ($null -ne $noSavedResult) {
        $final = $noSavedResult
    } elseif ($null -ne $errorResult) {
        $final = $errorResult
    } elseif ($null -ne $lastResult) {
        $final = $lastResult
    } else {
        $final = [PSCustomObject]@{
            Container = $Container
            Output    = ''
            ExitCode  = 1
            Found     = $false
            Saved     = $null
            NoSaved   = $false
            ErrorLine = T 'No container name candidates.'
        }
    }

    $final | Add-Member -NotePropertyName Tried -NotePropertyValue $candidates -Force
    return $final
}

function Invoke-ViewSavedPasswords {
    Clear-Host
    Write-Host "+------------------------------------------+" -ForegroundColor Magenta
    Write-Host (T '|  VIEW SAVED CONTAINER PIN/PASSWORD       |') -ForegroundColor Magenta
    Write-Host "+------------------------------------------+" -ForegroundColor Magenta
    Write-Host ""

    if (-not (Test-CryptoProTools)) { Show-Pause; return }

    Write-Host (T '  WARNING: PIN/password values are displayed in clear text.') -ForegroundColor Yellow
    Write-Host (T '  Do not use in recorded/shared sessions. The script does not write them to disk.') -ForegroundColor Yellow
    Write-Host ""

    $savedInfo = Get-CryptoProSavedPasswordInventory
    $savedRecords = @($savedInfo.CacheRecords)
    $foundTargets = @($savedInfo.Targets)
    $items = [System.Collections.Generic.List[string]]::new()
    $cacheByContainer = @{}
    foreach ($targetInfo in $foundTargets) {
        [void]$items.Add($targetInfo.Container)
        $cacheByContainer[$targetInfo.Container] = $targetInfo.CacheRecord
    }

    Write-Host (T '  Live containers checked: {0}' $savedInfo.Probed) -ForegroundColor Gray
    Write-Host (T '  Saved-password registry records: {0}' $savedRecords.Count) -ForegroundColor Gray

    if (-not $savedInfo.Inventory.Success) {
        Write-Host (T '  [WARN] csptest could not enumerate live containers.') -ForegroundColor Yellow
        foreach ($errorText in @($savedInfo.Inventory.Errors | Select-Object -First 2)) {
            Write-Host ("    " + $errorText) -ForegroundColor DarkYellow
        }
    }

    if ($items.Count -gt 0) {
        Write-Host (T '  Containers with a saved PIN/password ({0}):' $items.Count) -ForegroundColor Green
        for ($i = 0; $i -lt $items.Count; $i++) {
            Write-Host ("    [{0}] {1}" -f ($i + 1), $items[$i])
            $cacheRecord = $cacheByContainer[$items[$i]]
            if (-not [string]::IsNullOrEmpty($cacheRecord)) {
                Write-Host (T '        cache record: {0}' $cacheRecord) -ForegroundColor DarkGray
            }
        }
    } else {
        Write-Host (T '  No live container returned a saved PIN/password.') -ForegroundColor Yellow
        if ($savedRecords.Count -gt 0) {
            Write-Host (T '  Saved-password records exist in the registry, but CSP did not return a password for any live container.') -ForegroundColor DarkYellow
            Write-Host (T '  Check that the key carrier is connected and that the script runs as the same Windows user.') -ForegroundColor DarkYellow
        } else {
            Write-Host (T '  No saved-password registry records found either.') -ForegroundColor DarkGray
        }
        Write-Host (T '  Saved-password roots checked:') -ForegroundColor DarkGray
        foreach ($root in @(Get-CryptoProRegistryRoots -Kind Passwords)) {
            Write-Host ("    " + (ConvertTo-RegistryDisplayPath $root)) -ForegroundColor DarkGray
        }
    }

    Write-Host ""
    Write-Host (T '  [A] Show saved PIN/password for all listed containers') -ForegroundColor White
    Write-Host (T '  [N] Show by number(s), e.g. 1,3,5 or 1-3') -ForegroundColor White
    Write-Host (T '  [M] Enter container name/FQCN manually') -ForegroundColor White
    Write-Host (T '  [0] Back') -ForegroundColor White

    $choiceInput = Read-Host (T '  Select option')
    if ($null -eq $choiceInput) { return }
    $choice = $choiceInput.Trim().ToUpperInvariant()
    if ($choice -eq '0' -or [string]::IsNullOrEmpty($choice)) { return }
    # Accept both Latin and Russian keyboard shortcuts.
    if ($choice -in @('А', 'В')) { $choice = 'A' }
    elseif ($choice -eq 'Н') { $choice = 'N' }
    elseif ($choice -in @('Р', 'М')) { $choice = 'M' }

    $targets = [System.Collections.Generic.List[string]]::new()
    switch ($choice) {
        'A' {
            if ($items.Count -eq 0) {
                Write-Host (T '  No containers to query.') -ForegroundColor Yellow
                Show-Pause; return
            }
            foreach ($item in $items) { [void]$targets.Add($item) }
        }
        'N' {
            if ($items.Count -eq 0) {
                Write-Host (T '  No containers to query.') -ForegroundColor Yellow
                Show-Pause; return
            }
            $selection = Read-Host (T '  Container number(s)')
            $indices = @(ConvertTo-SelectedContainerIndices -Selection $selection -Count $items.Count)
            if ($indices.Count -eq 0) {
                Write-Host (T '  No valid containers selected.') -ForegroundColor Yellow
                Show-Pause; return
            }
            foreach ($index in $indices) { [void]$targets.Add($items[$index]) }
        }
        'M' {
            $manual = Read-Host (T '  Enter container name or FQCN (without < >)')
            if ($null -eq $manual) { return }
            $manual = $manual.Trim()
            foreach ($wrapper in @('"', "'", '<', '>')) {
                while ($manual.StartsWith($wrapper)) { $manual = $manual.Substring(1) }
                while ($manual.EndsWith($wrapper)) { $manual = $manual.Substring(0, $manual.Length - 1) }
            }
            $manual = $manual.Trim()
            if ([string]::IsNullOrEmpty($manual)) {
                Write-Host (T '  Empty container name.') -ForegroundColor Yellow
                Show-Pause; return
            }
            [void]$targets.Add($manual)
        }
        default {
            Write-Host (T '  Invalid option.') -ForegroundColor Yellow
            Show-Pause; return
        }
    }

    Write-Host ""
    Write-Host (T '  Querying {0} container(s):' $targets.Count) -ForegroundColor Gray
    foreach ($target in $targets) { Write-Host ("    - " + $target) -ForegroundColor DarkGray }

    $confirm = Read-Host (T '  Show saved PIN/password in clear text? (Y/N)')
    if (-not (Test-UserConfirmed $confirm)) {
        Write-Host (T '  Cancelled.') -ForegroundColor Yellow; Show-Pause; return
    }

    $originalCP = [Console]::OutputEncoding.CodePage
    try { [Console]::OutputEncoding = [System.Text.Encoding]::GetEncoding(866) } catch {
        try { [Console]::OutputEncoding = [System.Text.Encoding]::Default } catch {}
    }

    try {
        foreach ($target in $targets) {
            Write-Host ""
            Write-Host (T '  Container: {0}' $target) -ForegroundColor Cyan
            if ($cacheByContainer.ContainsKey($target) -and -not [string]::IsNullOrEmpty($cacheByContainer[$target])) {
                Write-Host (T '    Cache record: {0}' $cacheByContainer[$target]) -ForegroundColor DarkGray
            }
            $result = Find-CsptestSavedPasswordResult -Container $target

            if ($result.Found) {
                $display = $result.Saved
                if ([string]::IsNullOrEmpty($display)) { $display = "(empty)" }
                Write-Host (T '    PIN/password: {0}' $display) -ForegroundColor Yellow
                if ($result.Container -ne $target) {
                    Write-Host (T '    Matched name: {0}' $result.Container) -ForegroundColor DarkGray
                }
            } elseif ($result.NoSaved) {
                Write-Host (T '    No saved password.') -ForegroundColor Gray
            } elseif (-not [string]::IsNullOrEmpty($result.ErrorLine)) {
                Write-Host (T '    Error: {0}' $result.ErrorLine) -ForegroundColor Red
            } else {
                # Never dump raw csptest output here: an unexpected format
                # could still contain a secret on the line after the label.
                Write-Host (T '    Saved password not detected (unexpected csptest output; raw output suppressed).') -ForegroundColor Yellow
            }

            if (($result.Tried) -and (-not $result.Found)) {
                $tried = @($result.Tried | Select-Object -First 6)
                Write-Host (T '    Tried names: {0}' ($tried -join ' | ')) -ForegroundColor DarkGray
            }
            if ($result.ExitCode -ne 0) {
                Write-Host (T '    csptest exit code: {0}' $result.ExitCode) -ForegroundColor DarkGray
            }
        }
    } finally {
        try { [Console]::OutputEncoding = [System.Text.Encoding]::GetEncoding($originalCP) } catch {}
    }

    Show-Pause
}

# ─── SECTION 7: REPAIR DRIVE LETTERS IN CERTIFICATE CONTAINER PATHS ──
function Get-CryptoProDriveLetterRepairPlan {
    param($CertificateDetails, $Inventory)

    $repairable = [System.Collections.Generic.List[PSCustomObject]]::new()
    $skipped = [System.Collections.Generic.List[PSCustomObject]]::new()
    $liveEntries = @()

    if ($null -eq $Inventory -or -not $Inventory.Success -or $null -eq $Inventory.Fqcns) {
        return [PSCustomObject]@{
            Repairable  = $repairable
            Skipped     = $skipped
            LiveEntries = $liveEntries
        }
    }

    foreach ($fqcn in $Inventory.Fqcns) {
        $parts = Get-CryptoProContainerNameParts -Name $fqcn
        if ($null -eq $parts) { continue }
        if ($parts.Reader -match '^(?<family>[^_\s]+)_(?<letter>[A-Za-z])$') {
            $liveEntries += [PSCustomObject]@{
                Fqcn           = $fqcn
                Reader         = $parts.Reader
                Family         = $Matches['family']
                Letter         = $Matches['letter']
                Leaf           = $parts.Leaf
                CoreNormalized = ConvertTo-NormalizedContainerName $parts.Core
            }
        }
    }

    foreach ($cert in @($CertificateDetails)) {
        if ($null -eq $cert -or [string]::IsNullOrWhiteSpace($cert.Container)) { continue }
        $oldParts = Get-CryptoProContainerNameParts -Name $cert.Container
        if ($null -eq $oldParts -or [string]::IsNullOrEmpty($oldParts.Leaf)) { continue }
        if ($oldParts.Reader -notmatch '^(?<family>[^_\s]+)_(?<letter>[A-Za-z])$') { continue }
        $oldFamily = $Matches['family']
        $oldLetter = $Matches['letter']
        $oldCoreNormalized = ConvertTo-NormalizedContainerName $oldParts.Core

        # A certificate whose exact current FQCN is already in CSP's inventory
        # is healthy, regardless of the reader naming scheme.
        $alreadyLive = $false
        foreach ($liveEntry in $liveEntries) {
            if ($liveEntry.CoreNormalized -eq $oldCoreNormalized) { $alreadyLive = $true; break }
        }
        if ($alreadyLive) { continue }

        $matchesForLeaf = @($liveEntries | Where-Object {
            $_.Family -ieq $oldFamily -and $_.Leaf -ieq $oldParts.Leaf
        })

        if ($matchesForLeaf.Count -eq 1) {
            $newEntry = $matchesForLeaf[0]
            $targetContainer = $newEntry.Fqcn
            if (-not $oldParts.HadDevicePrefix -and $targetContainer.StartsWith('\\.\')) {
                $targetContainer = $targetContainer.Substring(4)
            }
            $repairable.Add([PSCustomObject]@{
                Thumbprint       = $cert.Thumbprint
                Subject          = $cert.Subject
                OldContainer     = $cert.Container
                NewContainer     = $targetContainer
                OldReader        = $oldParts.Reader
                NewReader        = $newEntry.Reader
                OldDriveLetter   = $oldLetter
                NewDriveLetter   = $newEntry.Letter
                ProviderName     = $cert.ProviderName
                ProviderType     = $cert.ProviderType
                KeySpec          = $cert.KeySpec
                ProviderFlags    = $cert.ProviderFlags
            })
        } elseif ($matchesForLeaf.Count -gt 1) {
            $skipped.Add([PSCustomObject]@{
                Thumbprint   = $cert.Thumbprint
                Subject      = $cert.Subject
                OldContainer = $cert.Container
                Reason       = 'ambiguous: several live containers have the same name in this reader family'
            })
        } else {
            $skipped.Add([PSCustomObject]@{
                Thumbprint   = $cert.Thumbprint
                Subject      = $cert.Subject
                OldContainer = $cert.Container
                Reason       = 'no live container with the same name was found'
            })
        }
    }

    return [PSCustomObject]@{
        Repairable  = $repairable
        Skipped     = $skipped
        LiveEntries = $liveEntries
    }
}

function Get-CryptoProKeyDeviceDefaults {
    $defaults = [System.Collections.Generic.List[PSCustomObject]]::new()
    $seen = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)

    foreach ($passwordRoot in @(Get-CryptoProRegistryRoots -Kind Passwords)) {
        if ($passwordRoot -notmatch '\\KeyDevices\\passwords$') { continue }
        $deviceRoot = $passwordRoot -replace '\\passwords$', ''
        if (-not $seen.Add($deviceRoot)) { continue }
        $props = Get-ItemProperty -LiteralPath $deviceRoot -Name 'default' -ErrorAction SilentlyContinue
        if ($null -eq $props) { continue }
        $value = $props.default
        if (-not ($value -is [string]) -or [string]::IsNullOrWhiteSpace($value)) { continue }
        $defaults.Add([PSCustomObject]@{
            RegistryPath = $deviceRoot
            DisplayPath  = ConvertTo-RegistryDisplayPath $deviceRoot
            Value        = $value
        })
    }
    return $defaults
}

function Get-CryptoProKeyDeviceDefaultRepairs {
    param($Repairable, $Defaults, $Inventory)

    $repairs = [System.Collections.Generic.List[PSCustomObject]]::new()
    $liveDriveReaders = @()
    if ($null -ne $Inventory) {
        foreach ($fqcn in @($Inventory.Fqcns)) {
            $parts = Get-CryptoProContainerNameParts -Name $fqcn
            if ($null -ne $parts -and $parts.Reader -match '^[^_\s]+_[A-Za-z]$') {
                $liveDriveReaders += $parts.Reader
            }
        }
    }
    $liveDriveReaders = @($liveDriveReaders | Select-Object -Unique)

    foreach ($default in @($Defaults)) {
        if ($null -eq $default -or [string]::IsNullOrWhiteSpace($default.Value)) { continue }
        $rawValue = $default.Value.Trim().Replace('/', '\')
        $hadDevicePrefix = $rawValue.StartsWith('\\.\')
        if ($hadDevicePrefix) { $rawValue = $rawValue.Substring(4) }
        $oldReader = $rawValue.Trim('\')
        if ($oldReader -notmatch '^(?<family>[^_\s]+)_(?<letter>[A-Za-z])$') { continue }
        $oldFamily = $Matches['family']

        $mappedReaders = @($Repairable | Where-Object { $_.OldReader -ieq $oldReader } |
            ForEach-Object { $_.NewReader } | Select-Object -Unique)
        $newReader = $null
        if ($mappedReaders.Count -eq 1) {
            $newReader = $mappedReaders[0]
        } elseif ($mappedReaders.Count -eq 0 -and ($liveDriveReaders -notcontains $oldReader)) {
            # The previous mapping may already have been applied to every
            # certificate while KeyDevices\default still points to the old one.
            # With exactly one live reader of the same family the target is
            # unambiguous.
            $sameFamilyReaders = @($liveDriveReaders | Where-Object {
                $_ -match ('^' + [regex]::Escape($oldFamily) + '_[A-Za-z]$')
            } | Select-Object -Unique)
            if ($sameFamilyReaders.Count -eq 1) { $newReader = $sameFamilyReaders[0] }
        }

        if ([string]::IsNullOrEmpty($newReader) -or $newReader -ieq $oldReader) { continue }
        $newValue = $newReader
        if ($hadDevicePrefix) { $newValue = '\\.\' + $newReader }
        $repairs.Add([PSCustomObject]@{
            RegistryPath = $default.RegistryPath
            DisplayPath  = $default.DisplayPath
            OldValue     = $default.Value
            NewValue     = $newValue
            OldReader    = $oldReader
            NewReader    = $newReader
        })
    }
    return $repairs
}

function New-CryptoProRepairBackup {
    param($Repairable, $DefaultRepairs)

    $stamp = Get-Date -Format 'yyyyMMdd_HHmmss_fff'
    $backupDir = Join-Path (Join-Path $env:LOCALAPPDATA 'CryptoPro-Manager\Backups') $stamp
    $certDir = Join-Path $backupDir 'certs'
    New-Item -ItemType Directory -Path $certDir -Force -ErrorAction Stop | Out-Null

    $certificateRecords = @()
    foreach ($item in @($Repairable)) {
        $certPath = 'Cert:\CurrentUser\My\' + $item.Thumbprint
        $cert = Get-Item -LiteralPath $certPath -ErrorAction Stop
        $dest = Join-Path $certDir ($item.Thumbprint + '.cer')
        Export-Certificate -Cert $cert -FilePath $dest -Force -ErrorAction Stop | Out-Null
        $certificateRecords += [PSCustomObject]@{
            Thumbprint    = $item.Thumbprint
            Subject       = $item.Subject
            OldContainer  = $item.OldContainer
            NewContainer  = $item.NewContainer
            ProviderName  = $item.ProviderName
            ProviderType  = $item.ProviderType
            KeySpec       = $item.KeySpec
            ProviderFlags = $item.ProviderFlags
            PublicCert    = $dest
        }
    }

    $manifest = [PSCustomObject]@{
        CreatedAt          = (Get-Date -Format 'o')
        Note               = (T 'Public certificates and old/new certificate-to-container links only. No private keys or PIN/passwords.')
        Certificates       = $certificateRecords
        KeyDeviceDefaults  = @($DefaultRepairs)
    }
    $manifest | ConvertTo-Json -Depth 6 | Set-Content -LiteralPath (Join-Path $backupDir 'manifest.json') -Encoding UTF8 -ErrorAction Stop
    return $backupDir
}

function Update-CryptoProCertificateContainerLink {
    param($Item)

    if ($null -eq $Item -or [string]::IsNullOrWhiteSpace($Item.Thumbprint) -or
        [string]::IsNullOrWhiteSpace($Item.NewContainer) -or
        [string]::IsNullOrWhiteSpace($Item.ProviderName) -or
        $null -eq $Item.ProviderType -or $null -eq $Item.KeySpec -or $null -eq $Item.ProviderFlags) {
        return [PSCustomObject]@{ Success = $false; Message = (T 'provider metadata is incomplete') }
    }
    if ($Item.NewContainer -match '[&"\r\n]' -or $Item.ProviderName -match '[&"\r\n]') {
        return [PSCustomObject]@{ Success = $false; Message = (T 'unsupported character in provider information') }
    }
    if ([string]::IsNullOrWhiteSpace($script:certutil) -or -not (Test-Path -LiteralPath $script:certutil)) {
        return [PSCustomObject]@{ Success = $false; Message = (T 'certutil.exe not found') }
    }

    $infPath = Join-Path ([System.IO.Path]::GetTempPath()) ('CryptoPro-Manager-' + [Guid]::NewGuid().ToString('N') + '.inf')
    $lines = @(
        '[Properties]',
        '2 = "{text}"',
        ('_continue_ = "Container=' + $Item.NewContainer + '&"'),
        ('_continue_ = "Provider=' + $Item.ProviderName + '&"'),
        ('_continue_ = "ProviderType=' + [string]$Item.ProviderType + '&"'),
        ('_continue_ = "Flags=' + [string]$Item.ProviderFlags + '&"'),
        ('_continue_ = "KeySpec=' + [string]$Item.KeySpec + '"')
    )
    $exitCode = 1
    try {
        $encoding = [System.Text.Encoding]::ASCII
        if (($lines -join "`n") -match '[^\x00-\x7F]') { $encoding = [System.Text.Encoding]::Unicode }
        [System.IO.File]::WriteAllLines($infPath, $lines, $encoding)
        $null = & $script:certutil -user -f -repairstore My $Item.Thumbprint $infPath 2>&1
        $exitCode = $LASTEXITCODE
    } catch {
        return [PSCustomObject]@{ Success = $false; Message = $_.Exception.Message }
    } finally {
        Remove-Item -LiteralPath $infPath -Force -ErrorAction SilentlyContinue
    }

    if ($exitCode -eq 0) {
        return [PSCustomObject]@{ Success = $true; Message = (T 'certutil exit 0') }
    }
    return [PSCustomObject]@{ Success = $false; Message = (T 'certutil exit {0}' $exitCode) }
}

function Invoke-RepairContainerDriveLetters {
    Clear-Host
    Write-Host "+------------------------------------------+" -ForegroundColor DarkCyan
    Write-Host (T '|  FIX DRIVE LETTERS IN CONTAINER PATHS    |') -ForegroundColor DarkCyan
    Write-Host "+------------------------------------------+" -ForegroundColor DarkCyan
    Write-Host ""

    if (-not (Test-CryptoProTools)) { Show-Pause; return }
    if (-not (Test-Path -LiteralPath $script:certutil)) {
        Write-Host (T '  [ERROR] Not found: {0}' $script:certutil) -ForegroundColor Red
        Show-Pause; return
    }

    $certInfo = Get-CryptoProCertInfo
    $script:lastCheckResult = $certInfo
    $inventory = Get-CryptoProLiveContainerInventory -CsptestPath $script:csptest
    if (-not $inventory.Success) {
        Write-Host (T '  [WARN] csptest could not enumerate live containers. Automatic path matching is disabled.') -ForegroundColor Yellow
        foreach ($errorText in @($inventory.Errors | Select-Object -First 3)) {
            Write-Host ("    " + $errorText) -ForegroundColor DarkYellow
        }
        Show-Pause; return
    }

    $repairPlan = Get-CryptoProDriveLetterRepairPlan -CertificateDetails $certInfo.Details -Inventory $inventory
    $defaults = @(Get-CryptoProKeyDeviceDefaults)
    $defaultRepairs = @(Get-CryptoProKeyDeviceDefaultRepairs -Repairable $repairPlan.Repairable -Defaults $defaults -Inventory $inventory)

    Write-Host (T '  Live containers: {0}' $inventory.Fqcns.Count) -ForegroundColor Gray
    if ($repairPlan.Repairable.Count -gt 0) {
        Write-Host ""
        Write-Host (T '  Certificate links with a stale drive-letter reader: {0}' $repairPlan.Repairable.Count) -ForegroundColor Yellow
        for ($i = 0; $i -lt $repairPlan.Repairable.Count; $i++) {
            $item = $repairPlan.Repairable[$i]
            $subject = $item.Subject
            if ($subject.Length -gt 65) { $subject = $subject.Substring(0, 65) + '...' }
            Write-Host ("    [{0}] {1}" -f ($i + 1), $subject) -ForegroundColor White
            Write-Host ("        {0} -> {1}" -f $item.OldReader, $item.NewReader) -ForegroundColor Gray
            Write-Host (T '        old: {0}' $item.OldContainer) -ForegroundColor DarkYellow
            Write-Host (T '        new: {0}' $item.NewContainer) -ForegroundColor Green
        }
    } else {
        Write-Host ""
        Write-Host (T '  No certificate links with a stale drive-letter reader found.') -ForegroundColor Green
    }

    if ($repairPlan.Skipped.Count -gt 0) {
        Write-Host ""
        Write-Host (T '  Not changed automatically: {0}' $repairPlan.Skipped.Count) -ForegroundColor DarkYellow
        foreach ($skippedItem in $repairPlan.Skipped) {
            Write-Host (T '    - [{0}] {1}' (T $skippedItem.Reason) $skippedItem.OldContainer) -ForegroundColor DarkYellow
        }
        Write-Host (T '    These links need a manual check: the matching live container must be unique.') -ForegroundColor DarkYellow
    }

    if ($defaultRepairs.Count -gt 0) {
        Write-Host ""
        Write-Host (T '  Default CryptoPro reader (KeyDevices\default) to update: {0}' $defaultRepairs.Count) -ForegroundColor Yellow
        foreach ($defaultRepair in $defaultRepairs) {
            Write-Host ("    " + $defaultRepair.DisplayPath) -ForegroundColor DarkGray
            Write-Host ("      " + $defaultRepair.OldValue + " -> " + $defaultRepair.NewValue) -ForegroundColor Gray
        }
    }

    $totalActions = $repairPlan.Repairable.Count + $defaultRepairs.Count
    if ($totalActions -eq 0) {
        Write-Host ""
        Write-Host (T '  Nothing to repair.') -ForegroundColor Green
        Show-Pause; return
    }

    Write-Host ""
    Write-Host (T '  Only certificate-to-container links and the default reader are updated.') -ForegroundColor Yellow
    Write-Host (T '  Certificates and private keys are not deleted or exported; no PIN/password is requested.') -ForegroundColor Yellow
    $confirm = Read-Host (T '  Apply {0} path correction(s)? (Y/N)' $totalActions)
    if (-not (Test-UserConfirmed $confirm)) {
        Write-Host (T '  Cancelled.') -ForegroundColor Yellow; Show-Pause; return
    }

    try {
        $backupDir = New-CryptoProRepairBackup -Repairable $repairPlan.Repairable -DefaultRepairs $defaultRepairs
    } catch {
        Write-Host (T '  [ERROR] Backup failed; nothing was changed: {0}' $_.Exception.Message) -ForegroundColor Red
        Show-Pause; return
    }
    Write-Host (T '  Backup (public certificates + manifest): {0}' $backupDir) -ForegroundColor DarkGray

    $attempted = 0
    $failed = 0
    $results = @()
    foreach ($item in $repairPlan.Repairable) {
        $attempted++
        $shortThumb = $item.Thumbprint
        if ($shortThumb.Length -gt 12) { $shortThumb = $shortThumb.Substring(0, 12) + '...' }
        Write-Host (T '  Updating certificate [{0}] {1} -> {2} ... ' $shortThumb $item.OldReader $item.NewReader) -NoNewline
        $updateResult = Update-CryptoProCertificateContainerLink -Item $item
        if ($updateResult.Success) {
            Write-Host (T 'OK') -ForegroundColor Green
        } else {
            Write-Host (T 'ERROR: {0}' $updateResult.Message) -ForegroundColor Red
            $failed++
        }
        $results += [PSCustomObject]@{ Item = $item; UpdateResult = $updateResult; Verified = $false }
    }

    $verified = 0
    if ($attempted -gt 0) {
        Write-Host ""
        Write-Host (T '  Verifying updated certificate links via certmgr...') -ForegroundColor Gray
        $afterInfo = Get-CryptoProCertInfo 6>$null
        foreach ($result in $results) {
            if (-not $result.UpdateResult.Success) { continue }
            $before = $result.Item
            $after = @($afterInfo.Details | Where-Object { $_.Thumbprint -eq $before.Thumbprint } | Select-Object -First 1)
            if ($after.Count -eq 1 -and
                $after[0].Container -ieq $before.NewContainer -and
                $after[0].ProviderName -eq $before.ProviderName -and
                $after[0].ProviderType -eq $before.ProviderType -and
                $after[0].KeySpec -eq $before.KeySpec -and
                $after[0].ProviderFlags -eq $before.ProviderFlags) {
                $result.Verified = $true
                $verified++
            } else {
                Write-Host (T '  [WARN] Verification failed for certificate {0}' $before.Thumbprint) -ForegroundColor Yellow
                $failed++
            }
        }
        $script:lastCheckResult = $afterInfo
    }

    $defaultsUpdated = 0
    $defaultErrors = 0
    foreach ($defaultRepair in $defaultRepairs) {
        try {
            Set-ItemProperty -LiteralPath $defaultRepair.RegistryPath -Name 'default' -Value $defaultRepair.NewValue -ErrorAction Stop
            $defaultsUpdated++
        } catch {
            Write-Host (T '  [ERROR] Could not update {0}: {1}' $defaultRepair.DisplayPath $_.Exception.Message) -ForegroundColor Red
            $defaultErrors++
        }
    }

    Write-Host ""
    Write-Host (T '  Certificate links repaired:  {0} of {1}' $verified $attempted) -ForegroundColor Green
    if ($defaultRepairs.Count -gt 0) {
        Write-Host (T '  Default reader updated:      {0}' $defaultsUpdated) -ForegroundColor Green
    }
    if ($failed -gt 0 -or $defaultErrors -gt 0) {
        Write-Host (T '  Errors:                      {0}' ($failed + $defaultErrors)) -ForegroundColor Red
    }
    Write-Host (T '  Backup: {0}' $backupDir) -ForegroundColor DarkGray
    Write-Host ""
    Write-Host (T '  Reopen CryptoPro tools or the signing application and try the certificate again.') -ForegroundColor Cyan
    Show-Pause
}

# ─── MAIN MENU LOOP ─────────────────────────────────────────────
function Show-MainMenu {
    while ($true) {
        Clear-Host
        $title = T 'CRYPTOPRO CERT MANAGER'
        $entries = @(
            [PSCustomObject]@{ Key = '1'; Label = (T 'Check expired certificates') },
            [PSCustomObject]@{ Key = '2'; Label = (T 'Delete expired certificates') },
            [PSCustomObject]@{ Key = '3'; Label = (T 'Export report to file') },
            [PSCustomObject]@{ Key = '4'; Label = (T 'Restart CryptoPro service') },
            [PSCustomObject]@{ Key = '5'; Label = (T 'Clean expired/orphan registry keys') },
            [PSCustomObject]@{ Key = '6'; Label = (T 'View saved container PIN/password') },
            [PSCustomObject]@{ Key = '7'; Label = (T 'Fix container drive letters') },
            [PSCustomObject]@{ Key = '8'; Label = (T 'Change language') },
            [PSCustomObject]@{ Key = '0'; Label = (T 'Exit') }
        )

        $width = [Math]::Max(44, $title.Length + 6)
        foreach ($entry in $entries) {
            $entryWidth = (6 + $entry.Label.Length) + 2
            if ($entryWidth -gt $width) { $width = $entryWidth }
        }
        $border = '+' + ('-' * $width) + '+'
        $emptyLine = '|' + (' ' * $width) + '|'
        $left = [int][Math]::Floor(($width - $title.Length) / 2)
        $right = $width - $title.Length - $left

        Write-Host $border -ForegroundColor Cyan
        Write-Host ('|' + (' ' * $left) + $title + (' ' * $right) + '|') -ForegroundColor Cyan
        Write-Host $border -ForegroundColor Cyan
        Write-Host $emptyLine -ForegroundColor Cyan
        foreach ($entry in $entries) {
            if ($entry.Key -eq '8' -or $entry.Key -eq '0') {
                Write-Host $emptyLine -ForegroundColor Cyan
            }
            $row = ('   {0}. {1}' -f $entry.Key, $entry.Label)
            Write-Host ('|' + $row.PadRight($width) + '|') -ForegroundColor White
        }
        Write-Host $emptyLine -ForegroundColor Cyan
        Write-Host $border -ForegroundColor Cyan
        Write-Host ""

        $choice = Read-Host (T '  Select option')

        switch ($choice) {
            "1" { Invoke-Check }
            "2" { Invoke-Delete }
            "3" { Invoke-Export }
            "4" { Invoke-RestartService }
            "5" { Invoke-CleanOrphanTokens }
            "6" { Invoke-ViewSavedPasswords }
            "7" { Invoke-RepairContainerDriveLetters }
            "8" {
                $selectedLanguage = Show-LanguageMenu
                if ($selectedLanguage -in @('en', 'ru')) { $script:UiLanguage = $selectedLanguage }
            }
            "0" {
                Write-Host ""
                Write-Host (T '  Goodbye!') -ForegroundColor Cyan
                Write-Host ""
                return
            }
            default {
                Write-Host ""
                Write-Host (T '  Invalid option. Try again.') -ForegroundColor Yellow
                Start-Sleep -Seconds 1
            }
        }
    }
}

# ─── ENTRY POINT ────────────────────────────────────────────────
if (-not $Language) {
    while ($true) {
        $selectedLanguage = Show-LanguageMenu
        if ($selectedLanguage -eq 'exit') { return }
        if ($selectedLanguage -in @('en', 'ru')) {
            $Language = $selectedLanguage
            break
        }
        Write-Host ""
        Write-Host "  Invalid choice. Try again. / Неверный выбор. Повторите."
        Start-Sleep -Seconds 1
    }
}
$script:UiLanguage = $Language.ToLowerInvariant()

$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole(
    [Security.Principal.WindowsBuiltInRole]::Administrator
)

if (-not $isAdmin) {
    Write-Host ""
    Write-Host (T '  [ERROR] Administrator privileges required!') -ForegroundColor Red
    Write-Host (T '  Run PowerShell as Administrator.') -ForegroundColor Yellow
    Write-Host ""
    exit 1
}

Show-MainMenu
