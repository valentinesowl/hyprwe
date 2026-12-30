# hyprwe — Hyprland Workstation Environment

[English](README.md) · **Русский**

[![License: GPL-3.0](https://img.shields.io/badge/License-GPL--3.0-blue.svg)](LICENSE)
[![Arch Linux](https://img.shields.io/badge/Arch_Linux-1793D1?logo=archlinux&logoColor=white)](https://archlinux.org)
[![Ubuntu](https://img.shields.io/badge/Ubuntu_27.04_experimental-E95420?logo=ubuntu&logoColor=white)](https://ubuntu.com)
[![Hyprland](https://img.shields.io/badge/Hyprland-58E1FF?logo=hyprland&logoColor=black)](https://hyprland.org)
[![Release](https://img.shields.io/badge/release-v3.5.1-blue)](../../releases/latest)
[![CI](https://github.com/valentinesowl/hyprwe/actions/workflows/ci.yml/badge.svg)](../../actions/workflows/ci.yml)

**hyprwe — рабочее окружение на Hyprland и Quickshell для Arch Linux и Ubuntu.**

Выбери тему и обои, настрой горячие клавиши и сохрани раскладку окон.
Перед установкой на свой компьютер можно попробовать всё в одноразовой виртуальной машине.

[Установка](#установка) · [Попробовать в VM](#попробовать-в-vm) · [Документация](#документация)

<p align="center">
  <picture>
    <source media="(prefers-reduced-motion: reduce)" srcset="assets/hero.png">
    <img src="assets/demo.webp" alt="Демо hyprwe — выбор тем и обоев, подсветка активного окна и командный центр" width="100%">
  </picture>
  <br>
  <strong><a href="assets/demo.mp4?raw=true">Скачать демо</a></strong> · 44 с · MP4 · 1080p · <a href="assets/screenshots/README.md">18 скриншотов</a> · <a href="assets/hero.png">Обложка Void</a>
</p>

## Двенадцать тем

В Void вдоль окна стелется туман. В Garden по краю скользят солнечные блики.
В Neon бирюзовый свет перетекает в алый. Подсветка следует за фокусом,
а отступы и скругления остаются одинаковыми во всех темах.

[![Garden с двумя окнами Kitty](assets/screenshots/garden-desktop.webp)](assets/screenshots/garden-desktop.webp) | [![Neon с открытым командным центром](assets/screenshots/command-center.webp)](assets/screenshots/command-center.webp)
:---: | :---:
Garden · два окна Kitty | Neon · командный центр

Нажми **Super+Shift+T** и выбери тему стрелками **↑↓**. Стрелки **←→** листают её обои.
**Enter** применяет оба выбора, **Esc** закрывает меню без изменений.

[![Все 12 тем hyprwe от Void до Paper](assets/themes.png)](assets/screenshots/README.md)

В каждой теме есть [три оригинальных изображения](assets/wallpaper-previews/README.md).
В [галерее](assets/screenshots/README.md) и [демо](assets/demo.mp4?raw=true) есть кадры
с личными обоями. Их исходники в поставку не входят. Добавь свои изображения
в `~/.config/hwe/themes/<имя темы>/wallpapers/`, и они появятся в меню.

## Почему hyprwe

- **Единое оформление** — оболочка Quickshell показывает уведомления, меню и индикаторы
  в полосе тумана у края экрана. Один `theme.toml` задаёт палитру и шрифты
  для оболочки, Kitty, экрана блокировки и других компонентов.
- **Именованные снимки сессий** — сохранение и восстановление приложений, воркспейсов и
  геометрии окон через `hwe session`.
- **Личные настройки переживают обновления** — мониторы, бинды, пакеты и переопределения
  живут вне репозитория и никогда молча не переписываются.
- **Безопасное сопровождение** — прежние конфиги сохраняются, обновления идут через
  `--ff-only`, а `hwe doctor` показывает расхождения, ничего не меняя.
- **Репетиция в одноразовой VM** — развёртывание ветки или текущего незакоммиченного дерева
  в Arch- или Ubuntu-виртуалку через libvirt и cloud-init.

## Установка

Основная цель — Arch. Ubuntu 27.04 экспериментальна и требует Hyprland 0.57 или новее.

```bash
git clone https://github.com/valentinesowl/hyprwe.git ~/hwe
cd ~/hwe
./bin/hwe install
```

Запускай установщик из **TTY** (`Ctrl+Alt+F2`), а не из работающей графической сессии.
Прежние конфиги сохраняются как `*.hwe-bak.*`. Изменения login-shell, сети и настройки NVIDIA
можно отключить.

После установки войди в сессию и нажми `SUPER + A` для командного центра
или `SUPER + /` для шпаргалки по горячим клавишам.

[Опции установки, источники Ubuntu, GPU и откат →](docs/INSTALL.ru.md)

## Попробовать в VM

```bash
./bin/hwe doctor vm
./bin/hwe vm up --uncommitted
```

VM запускает тот же `hwe install`, что и реальная машина. Рабочее дерево передаётся через
одноразовый снимок: индекс, ветки и история не меняются, а публиковать что-либо на GitHub
не требуется.

Для Ubuntu 27.04:

```bash
./bin/build-ubuntu-cloud
HWE_VM_DISTRO=ubuntu ./bin/hwe vm up --uncommitted
```

[VM-воркфлоу, проверка образов и переопределения →](docs/VM.ru.md)

## Основные команды

| Команда | Что делает |
|---|---|
| `hwe center` | открыть темы, сессии, диагностику, VM и утилиты рабочего стола |
| `hwe theme pick` | выбрать тему и обои |
| `hwe demo` | запустить в терминале анимацию из демо в цветах текущей темы |
| `hwe session save 1` / `hwe session restore 1` | сохранить или восстановить сессию |
| `hwe update` | подтянуть репозиторий и привести машину в соответствие |
| `hwe update --check` | показать расхождения, ничего не меняя |
| `hwe doctor` | проверить конфиги, пакеты, личный слой и стек сессии |
| `hwe vm ssh` / `hwe vm destroy` | войти в VM или удалить её |
| `hwe keys` | открыть шпаргалку по горячим клавишам |

[Полный справочник CLI, темы, обои и разработка →](docs/CLI.ru.md)

## Сделать окружение своим

Настройки конкретной машины живут в `~/.config/hwe/`, вне checkout. Собственные темы — в
`~/.local/share/hwe/themes/`. И то и другое переживает обновления и замену репозитория.

[Личный слой, мониторы, reduced motion и модули Hyprland →](docs/CUSTOMIZATION.ru.md)

## Документация

| Руководство | Что внутри |
|---|---|
| [Установка и обновления](docs/INSTALL.ru.md) | опции, Ubuntu, GPU, откат и контроль расхождений |
| [Персонализация](docs/CUSTOMIZATION.ru.md) | личные настройки, мониторы, модули и бинды |
| [CLI и рабочий стол](docs/CLI.ru.md) | команды, сессии, темы, обои, структура репозитория |
| [Одноразовые VM](docs/VM.ru.md) | cloud-init, снимки working tree, проверка образов |
| [Создание темы](themes/README.ru.md) | семантические роли, типографика, стили обоев |
| [Разработка](CONTRIBUTING.ru.md) | воркфлоу, гейты качества и тесты |
| [Changelog](CHANGELOG.md) | изменения в каждом релизе (на английском) |

## Статус

`v3.5.1` — текущий релиз. Эталонная проверенная цель — Arch с Hyprland 0.57.2;
Ubuntu 27.04 остаётся экспериментальной и не прошла полную релизную VM-матрицу, а пока
Ubuntu не пакетирует Quickshell, она работает без оболочки рабочего стола.

В наборе **889 тестов на Python и 377 на Bats**. hyprwe установлен на чистый Arch
на реальной машине с NVIDIA и там же обновляется через `hwe update`; переход с 2.2 проверен
в VM для 3.0.

## Лицензия

[GPL-3.0](LICENSE) © 2026 valentinesowl.

Вдохновлено собственной системой автора для AwesomeWM и [HyDE](https://github.com/HyDE-Project/HyDE).
