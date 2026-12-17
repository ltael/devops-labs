# Лабораторная работа №5 — OPA и Elasticsearch

Цель: проверить определения ролей безопасности Elasticsearch с помощью политик Rego и развернуть OPA для применения политик.

## Архитектура
Elasticsearch хранит реальные роли безопасности (без назначения пользователям) и data stream `logs`. Скрипт получает роли через `GET /_security/role/{name}`, инвентарь потоков через `GET /_data_stream` и передаёт снимок в OPA по `PUT /v1/data/elasticsearch`. Политика читает `data.elasticsearch.roles` и `data.elasticsearch.data_streams`. Запрос `input` содержит только имя роли и её ожидаемый тип, а не само определение роли.

Docker Compose выбран для воспроизводимого развёртывания двух сервисов без ручной установки. Используются фиксированные версии образов. Elasticsearch с включённой аутентификацией; HTTP и API OPA без TLS доступны только на localhost для учебного демонстрационного стенда. Это не production-конфигурация.

## Политики
| Тип | Допустимые права |
| --- | --- |
| writer | `create_doc` на существующий data stream `logs`, без кластерных прав |
| reader | `read` только на шаблон `logs*`, без кластерных прав |
| admin | `monitor`, `manage` на кластер; пустой список индексных прав |

Проверка по принципу минимальных привилегий: лишние права, неизвестные поля, impersonation, remote indices, дополнительные индексы и неизвестные роли отклоняются. `create_doc` позволяет создавать документы, но не изменять существующие и не удалять их. `manage` включает мониторинг и изменение параметров кластера, но не управление безопасностью. Политика проверяет отдельное определение роли, а не эффективные права пользователя с несколькими ролями.

## Тестирование
Файл `examples/cases.json` содержит корректные и нарушающие требования определения. Модуль `tests/roles_test.rego` включает положительные и отрицательные тесты с изолированной подменой data. Интеграционный скрипт проверяет чтение реальных ролей из Elasticsearch, синхронизацию data и ответы работающего OPA.

## Результаты фактического запуска

- [GitHub Actions — успешный workflow](https://github.com/ltael/devops-labs/actions/runs/50009774279).
- [Модульные тесты Rego](https://github.com/ltael/devops-labs/actions/runs/50009774279/job/154156174117): **PASS: 21/21**.
- [Интеграционное развёртывание](https://github.com/ltael/devops-labs/actions/runs/50009774279/job/154156266839): **PASS: 17/17**, Elasticsearch 8.17.3 и OPA 1.4.2 запущены в контейнерах. Из Elasticsearch получены 16 ролей и существующий data stream `logs`.

| Проверяемый случай | Ожидание | Решение OPA |
| --- | --- | --- |
| writer_ok — create_doc в logs | true | true |
| writer_read — добавлено read | false | false |
| writer_cluster — добавлено monitor | false | false |
| writer_other_stream — другой поток | false | false |
| writer_wildcard — logs* для записи | false | false |
| writer_broad_write — широкое write | false | false |
| reader_ok — read в logs* | true | true |
| reader_write — добавлена запись | false | false |
| reader_all_indices — все индексы | false | false |
| reader_cluster — кластерные права | false | false |
| reader_second_index — посторонний индекс | false | false |
| admin_ok — monitor и manage | true | true |
| admin_index_read — доступ к индексам | false | false |
| admin_all — all | false | false |
| admin_impersonate — run_as | false | false |
| admin_security — manage_security | false | false |
| отсутствующая роль | false | false |

## Скриншоты выполнения

![История запусков](screenshots/01-workflow-runs.webp)

*Рисунок 1 — Успешные запуски GitHub Actions для ветки lab5.*

![Схема пайплайна](screenshots/02-pipeline.webp)

*Рисунок 2 — Последовательность policy-tests → integration.*

![Модульные тесты Rego](screenshots/03-rego-tests.webp)

*Рисунок 3 — Результаты модульного тестирования: PASS 21/21.*

![Развёртывание OPA и Elasticsearch](screenshots/04-deployment.webp)

*Рисунок 4 — Запуск контейнеров, получение 16 ролей из Elasticsearch и обнаружение data stream logs.*

![Интеграционные проверки](screenshots/05-integration-results.webp)

*Рисунок 5 — Решения OPA для всех тестовых ролей, PASS 17/17 и завершение работы учебного стенда.*

## Запуск
При наличии Docker Compose и Python 3 (PowerShell):
```powershell
cd lab5
$env:ELASTIC_PASSWORD = [guid]::NewGuid().ToString("N")
docker compose up -d
python scripts/demo.py
```
Пока стенд работает, можно самостоятельно отправить запрос к OPA, например:
```powershell
$body = @{input=@{role_name='lab5_writer_ok';kind='writer'}} | ConvertTo-Json -Depth 4
Invoke-RestMethod -Uri 'http://localhost:8181/v1/data/lab5/roles/allow' -Method Post -ContentType 'application/json' -Body $body
```
Ожидается `result: True`. Для отрицательного случая замените имя на `lab5_writer_read`: результат `False`. После демонстрации остановите только учебный стенд (удаляются его контейнеры и тома):
```powershell
docker compose down -v
Remove-Item Env:ELASTIC_PASSWORD
```
Для модульных тестов в PowerShell:
```powershell
docker run --rm -v "${PWD}:/work:ro" openpolicyagent/opa:1.4.2 test -v /work/policies /work/tests /work/examples/cases.json
```
Стенд запускается и автоматически проверяется также в [GitHub Actions](https://github.com/ltael/devops-labs/actions). Результаты первого запуска подтверждены журналами и скриншотами выше.

## Вывод

Политики проверяют реальные определения ролей и инвентарь потоков из Elasticsearch. OPA оценивает кандидатов, но не является прокси Elasticsearch и не блокирует запросы к нему сам по себе; для автоматического enforcement результат проверки должен использовать процесс выдачи ролей. В данном стенде тестовые роли не назначаются пользователям, контейнеры GitHub Actions останавливаются после проверки. Все модульные и интеграционные проверки успешно завершены.

Источники: [OPA External Data](https://www.openpolicyagent.org/docs/external-data), [Elasticsearch security privileges](https://www.elastic.co/docs/reference/elasticsearch/security-privileges), [OPA Docker](https://www.openpolicyagent.org/docs/deploy/docker).
