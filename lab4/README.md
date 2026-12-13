# Лабораторная работа №4 — CI/CD (Basic)

## Цель
Настроить автоматическое тестирование, сборку, проверку качества кода и учебный деплой Go-приложения с передачей артефактов.

Использован GitHub Actions, разрешённый условием лабораторной работы. Исходники взяты из [базовой части воркшопа](https://github.com/inview-club/workshops/tree/main/2026/04-ci-cd/basic).

## 1. Runner и базовый пайплайн
Вместо локального GitLab Runner используется GitHub-hosted runner `ubuntu-latest`. Go 1.25 устанавливается через `actions/setup-go` согласно `go.mod`. Конфигурация: [lab4.yml](../.github/workflows/lab4.yml).

Задание `test` выполняет `go test -v ./...`; задание `build` собирает программу. Зависимость `needs: test` гарантирует сборку после тестов.

**Результат:** [оба задания завершились успешно](https://github.com/ltael/devops-labs/actions/runs/49163219260).

![История запусков GitHub Actions](screenshots/01-workflow-runs.webp)

*Рисунок 1 — История запусков CI/CD.*

![Успешные тесты](screenshots/03-tests.webp)

*Рисунок 2 — Результаты тестов Go-приложения.*

## 2. Проверка качества кода
В отдельном задании `format` выполняется проверка:
```bash
files="$(gofmt -l .)"
printf '%s\n' "$files"
test -z "$files"
```

[Первый запуск со строгой проверкой](https://github.com/ltael/devops-labs/actions/runs/49163270143): обнаружены ошибки в `main.go` и `stats.go`, код возврата 1; сборка пропущена.

Затем настроен `continue-on-error: true` на шаге проверки, добавлено предупреждение и глобальная переменная `BUILD_PATH: bin/stats`. Учебные ошибки намеренно оставлены для демонстрации неблокирующей проверки.

[Лог проверки с предупреждением](https://github.com/ltael/devops-labs/actions/runs/49163316926/job/151237033065).

![Неблокирующая ошибка форматирования](screenshots/04-format.webp)

*Рисунок 3 — Ошибка форматирования не блокирует сборку.*

## 3. Артефакты и учебный деплой

```mermaid
flowchart LR
    test[Test] --> build[Build]
    format[Format — non-blocking] --> build
    build --> artifact[Artifact: stats-linux-amd64]
    artifact --> deploy[Deploy]
```

Задание `build` сохраняет бинарник через `actions/upload-artifact`. Задание `deploy` получает его через `actions/download-artifact` и запускает без повторной сборки:
```bash
chmod +x "$BUILD_PATH"
"./$BUILD_PATH" 10 20 30 40
```

Фактический вывод:
```text
Count:   4
Sum:     100
Min:     10
Max:     40
Average: 25.00
```

[Успешный итоговый пайплайн и артефакт](https://github.com/ltael/devops-labs/actions/runs/49163316926) (`stats-linux-amd64`, 1 380 630 байт, срок хранения 14 дней).

[Лог запуска скачанного бинарника](https://github.com/ltael/devops-labs/actions/runs/49163316926/job/151237322343).

![Итоговый пайплайн](screenshots/02-pipeline.webp)

*Рисунок 4 — Успешное завершение всех заданий пайплайна.*

![Сборка и публикация артефакта](screenshots/05-build-artifact.webp)

*Рисунок 5 — Сборка и загрузка бинарника в артефакт.*

![Скачивание артефакта и запуск](screenshots/06-deploy.webp)

*Рисунок 6 — Скачивание артефакта и запуск приложения.*

## 4. Условия запуска
```yaml
if: github.ref_name != 'main' || github.event_name == 'workflow_dispatch'
```

- В ветках разработки деплой автоматический; проверено в ветке `lab4`.
- При обычном push в `main` деплой пропускается.
- Для ручного запуска в `main`: Actions → Lab 4 — CI/CD → Run workflow → main → Run workflow. В этом запуске выполняется сборка, затем отдельная job запускает её артефакт.

Ручной сценарий настроен, но пока не проверен на основной ветке: workflow должен появиться в `main` после принятия Pull Request. Основная ветка не изменялась.

## Локальный запуск (при наличии Go 1.25)
```bash
cd lab4
go test ./...
mkdir -p bin
go build -o bin/stats .
./bin/stats 10 20 30 40
```

## Вывод
Настроены автоматические тесты, неблокирующая проверка форматирования, сборка бинарника, публикация артефакта и запуск приложения в отдельной job. Автоматический сценарий подтверждён журналами GitHub Actions; проверка ручного сценария отложена до слияния ветки.
