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

## Запуск
При наличии Docker Compose и Python 3 (PowerShell):
```powershell
cd lab5
$env:ELASTIC_PASSWORD = [guid]::NewGuid().ToString("N")
docker compose up -d
python scripts/demo.py
docker compose down -v
```
Для модульных тестов в PowerShell:
```powershell
docker run --rm -v "${PWD}:/work:ro" openpolicyagent/opa:1.4.2 test -v /work/policies /work/tests /work/examples/cases.json
```
Стенд запускается и автоматически проверяется также в [GitHub Actions](https://github.com/ltael/devops-labs/actions). Результаты будут добавлены после завершения запуска.

Источники: [OPA External Data](https://www.openpolicyagent.org/docs/external-data), [Elasticsearch security privileges](https://www.elastic.co/docs/reference/elasticsearch/security-privileges), [OPA Docker](https://www.openpolicyagent.org/docs/deploy/docker).
