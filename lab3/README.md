# Лабораторная работа №3. Создание Docker-образа на базе Astra Linux

**Дисциплина:** Инфраструктура как код  
**Выполнила:** Арбузина Елена Романовна, ИСУ 465038  
**Уровень:** Advanced

## Цель работы

Автоматизировать создание виртуальной машины Astra Linux с помощью Packer и Vagrant, сформировать базовую файловую систему с использованием debootstrap и создать собственный Docker-образ.

Исходное задание: [Case №9](https://github.com/inview-club/devops-cases/tree/main/09-create-base-image).

## Используемые технологии

- Ubuntu 24.04 LTS
- Astra Linux Special Edition 1.8.7
- QEMU/KVM
- libvirt
- HashiCorp Packer
- HashiCorp Vagrant
- debootstrap
- Docker
- Bash

## Архитектура решения

```mermaid
flowchart LR
    A[OVA Astra Linux] --> B[QCOW2]
    B --> C[Packer]
    C --> D[Vagrant Box]
    D --> E[Vagrant VM]
    E --> F[debootstrap]
    F --> G[rootfs.tar.gz]
    G --> H[Docker import]
    H --> I[Docker-контейнер]
```

## Структура проекта

```text
lab3/
├── astra.pkr.hcl
├── Vagrantfile
├── scripts/
│   └── build-rootfs.sh
├── .gitignore
└── README.md
```

## Ход работы

### 1. Подготовка инфраструктуры

На хостовой системе Ubuntu были установлены QEMU/KVM, libvirt, Packer и Vagrant с плагином vagrant-libvirt.

### 2. Подготовка образа Astra Linux

Из официального репозитория Astra Linux был загружен образ `alse-1.8.7-base-virtualbox-mg16.7.0-amd64.ova`. Целостность файла проверена с помощью SHA-256.

После распаковки OVA диск VMDK был преобразован в формат QCOW2 с помощью qemu-img.

### 3. Сборка виртуальной машины через Packer

Конфигурация описана в файле `astra.pkr.hcl`.

В процессе сборки используются UEFI, Q35 и эмулируемый SATA-контроллер. Packer подключается к виртуальной машине по SSH, выполняет начальную настройку и формирует Vagrant Box для провайдера libvirt.

Для сборки необходимо подготовить исходный QCOW2-образ в каталоге `~/astra-lab3-media`, SSH-ключ `~/.ssh/astra-lab3` и передать пароль через переменную окружения.

```bash
export PKR_VAR_disk_sha256=$(sha256sum ~/astra-lab3-media/astra-base.qcow2 | cut -d ' ' -f1)

read -rsp "Astra password: " PKR_VAR_ssh_password
echo
export PKR_VAR_ssh_password

packer init .
packer validate .
packer build .
```

### 4. Запуск виртуальной машины через Vagrant

Конфигурация виртуальной машины описана в Vagrantfile.

```bash
vagrant box add --name astra-1.8.7 \
  --provider libvirt \
  artifacts/astra-1.8.7-libvirt.box
```

Подготовка UEFI:

```bash
sudo mkdir -p /var/lib/libvirt/qemu/nvram

sudo install -o libvirt-qemu -g kvm -m 600 \
  /usr/share/OVMF/OVMF_VARS_4M.fd \
  /var/lib/libvirt/qemu/nvram/lab3-astra_VARS.fd
```

Запуск:

```bash
vagrant up --provider=libvirt
```

### 5. Создание файловой системы

Скрипт `scripts/build-rootfs.sh` формирует chroot-окружение при помощи debootstrap.

Используется официальный репозиторий Astra Linux 1.8.7. Дополнительно устанавливаются пакеты nano, locales и ncurses-term.

Полученная файловая система архивируется в `astra-rootfs.tar.gz`.

### 6. Импорт Docker-образа

Архив передаётся на хостовую систему через SCP.

```bash
vagrant ssh-config > /tmp/astra-ssh-config

scp -F /tmp/astra-ssh-config \
  default:/home/astra/astra-rootfs.tar.gz \
  artifacts/
```

Импорт образа:

```bash
sudo docker import \
  --change 'CMD ["/bin/bash"]' \
  artifacts/astra-rootfs.tar.gz \
  astra-linux:1.8.7
```

### 7. Проверка результата

```bash
sudo docker images

sudo docker run --rm astra-linux:1.8.7 cat /etc/os-release

sudo docker run --rm -it astra-linux:1.8.7
```

Полученные результаты:

| Параметр | Значение |
|---|---|
| Название образа | astra-linux:1.8.7 |
| Размер архива | 162 МБ |
| Размер образа на диске | 430 МБ |
| Дистрибутив | Astra Linux |
| Запуск Bash | Успешно |

## Возникшие трудности

В процессе выполнения работы возникли проблемы с загрузкой виртуальной машины из-за несовпадения режима загрузки BIOS/UEFI и типа дискового контроллера.

Проблемы были решены переходом на UEFI, использование Q35 и подключение диска через эмулируемый SATA-контроллер.

Также были устранены сетевые проблемы при загрузке пакетов, связанные с VPN.

## Вывод

В ходе лабораторной работы был успешно создан собственный Docker-образ на основе Astra Linux. Использованы Packer и Vagrant для описания и развёртывания виртуальной инфраструктуры, debootstrap для создания файловой системы и Docker для импорта и запуска контейнера.

Все основные технические требования уровня Advanced выполнены. Автоматический запуск финального скрипта через обновлённый Vagrantfile требует отдельной проверки на чистой виртуальной машине.
