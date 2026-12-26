# Aurorae v2 — исправление состояния кнопок для Kubuntu 26.04

[English documentation](README.md)

Неофициальный backport [исправления KDE № 516227](https://bugs.kde.org/show_bug.cgi?id=516227) в штатный пакет Ubuntu Aurorae 6.6.6. Кнопки «Поверх остальных окон» и «Под остальными окнами» сохраняют графическое состояние после отпускания мыши, в том числе в SVG-темах оформления окон, например Violet Glass 1.5.

Это репозиторий патча и сценария сборки, а не форк полного исходного дерева Aurorae и не официальный пакет KDE/Ubuntu.

| Параметр | Значение |
| --- | --- |
| Система | Ubuntu / Kubuntu 26.04 LTS (resolute) |
| Исходный пакет Ubuntu | `aurorae=6.6.6-0ubuntu0.1` |
| Бинарный пакет | `kwin-style-aurorae` |
| Наша версия | `6.6.6-0ubuntu0.1+local1` |
| Исправление KDE | [955751185aa8d2f515c599c73d37c1cc47c398de](https://invent.kde.org/plasma/aurorae/-/commit/955751185aa8d2f515c599c73d37c1cc47c398de) |

## Сборка

1. Проверьте доступность исходных пакетов:

   ```bash
   apt-cache showsrc aurorae | grep '^Version:'
   ```

   Если источники отсутствуют, откройте через `sudoedit` файл `/etc/apt/sources.list.d/ubuntu.sources`, добавьте `deb-src` к `Types: deb` в официальных репозиториях Ubuntu (получится `Types: deb deb-src`), затем выполните `sudo apt update`.

2. Клонируйте репозиторий:

   ```bash
   git clone https://github.com/ndrco/Aurorae.git
   cd Aurorae
   ```

3. Запустите сборку **без sudo**:

   ```bash
   bash build-aurorae-6.6.6.sh --install-build-deps
   ```

   Флаг разрешает интерактивную установку инструментов и зависимостей сборки. Проверьте список предлагаемых APT изменений перед подтверждением. Удаление пакетов запрещено. Если зависимости уже установлены, флаг не нужен.

   По умолчанию используется восемь потоков, например `JOBS=16 bash build-aurorae-6.6.6.sh --install-build-deps` задаёт 16. Рабочие файлы сохраняются в новом каталоге `~/src/aurorae-fix/build.XXXXXXXX/`; корневой каталог можно изменить переменной `AURORAE_BUILD_ROOT`.

## Установка и откат

Сценарий загрузит точную версию исходников Ubuntu, сохранит официальный DEB, добавит патч через Debian quilt, скомпилирует пакет, проверит его метаданные и выполнит симуляцию установки. Он не устанавливает готовый DEB автоматически.

После успешной сборки используйте напечатанные сценарием команды установки и отката. После замены пакета сохраните работу, выйдите из сеанса KDE Plasma и войдите в него снова. Не завершайте принудительно `kwin_wayland`.

Проверка:

```bash
dpkg-query -W kwin-style-aurorae
kreadconfig6 --file kwinrc --group org.kde.kdecoration2 --key library
```

Ожидаемая версия — `6.6.6-0ubuntu0.1+local1`. При выбранном Aurorae v2 движок — `org.kde.kwin.aurorae.v2`. Проверяйте кнопки закрепления в SVG-теме, которая предоставляет файлы соответствующих кнопок.

## Состав и проверка

[Официальный патч в формате DEP-3](patches/kde-516227-visualize-checked-state.patch) также включён в сценарий сборки. Он изменяет два участка `v2/decorationbutton.cpp`: учитывает checked-состояние кнопки (кроме Maximize, у которой отдельная иконка) и обновляет отрисовку при его изменении.

```bash
bash tests/check-backport.sh
```

Проверено применение патча к upstream Aurorae v6.6.6 и через Debian quilt. Локальный DEB успешно собран и установлен на Kubuntu 26.04 (amd64). Сборка на других версиях дистрибутива не проверялась: если точная версия источников недоступна, остановитесь, не смешивайте ветки Plasma.

## Лицензия

Автор исправления KDE — Vlad Zahorodnii, лицензия GPL-2.0-or-later. Сценарий сборки и backport распространяются на тех же условиях. См. [LICENSE](LICENSE). Оригинальный проект — [KDE Aurorae](https://invent.kde.org/plasma/aurorae).
