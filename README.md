# Genomic variant tools

Образ Ubuntu 22.04 для работы с SAM/BAM, VCF/BCF и индексированными FASTA.
Команда `assign-ref-alt` определяет порядок аллелей в таблице биаллельных SNP.
В репозитории есть исходная панель GRAF 2.4, результат для GRCh38.d1.vd1 и журнал запуска.

| Компонент | Версия | Назначение |
|---|---|---|
| [libdeflate](https://github.com/ebiggers/libdeflate/releases/tag/v1.27) | 1.27 | Сжатие и распаковка |
| [HTSlib](https://github.com/samtools/htslib/releases/tag/1.25) | 1.25 | Работа с форматами HTS, bgzip и tabix |
| [SAMtools](https://github.com/samtools/samtools/releases/tag/1.25) | 1.25 | Индексация FASTA, запросы по координатам |
| [BCFtools](https://github.com/samtools/bcftools/releases/tag/1.25) | 1.25 | Обработка VCF и BCF |
| [VCFtools](https://github.com/vcftools/vcftools/releases/tag/v0.1.17) | 0.1.17 | Фильтрация и статистика вариантов |
| [pysam](https://pypi.org/project/pysam/0.24.1/) | 0.24.1 | Доступ к FASTA из Python |

Архивы исходников проверяются по SHA-256. Каждый компонент устанавливается
в собственный каталог под `/soft`. SAMtools, BCFtools и pysam используют общую HTSlib.
Сборка C/C++ использует доступные ядра. Модули расширения pysam собираются последовательно,
поскольку часть из них линкуется с уже собранными модулями того же пакета.

## Сборка

Выполните из корня репозитория в PowerShell или Bash с работающим Docker в режиме Linux.

```sh
docker build -t variant-tools:local .
```

## Интерактивный запуск

```sh
docker run --rm -it variant-tools:local bash
```

Внутри контейнера можно проверить доступность программ по имени и полному пути.

```bash
samtools --help
"$SAMTOOLS" --version
"$BCFTOOLS" --version
"$VCFTOOLS" --version
"$BGZIP" --version
"$TABIX" --version
"$ASSIGNREFALT" --help
python3 -c 'import pysam; print(pysam.__version__)'
exit
```

Оба сценария запуска сохраняют недокачанный архив с расширением `.part`.
Если скорость падает ниже 1 КиБ/с на 45 секунд, curl прерывает попытку.
За один запуск предусмотрено до пяти попыток. Для продолжения после обрыва
повторите команду запуска. Перед переименованием файла проверяются размер и MD5.
Если MD5 не совпал, перенесите повреждённый файл из рабочей папки и повторите загрузку.

## Windows и Docker Desktop

В PowerShell из корня проекта запустите быструю проверку. Она собирает образ,
проверяет утилиты, запускает тесты на маленьких FASTA и повторяет подготовку GRAF.

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\run.ps1 -Quick
```

Для полного прогона после успешной сборки выполните следующую команду.

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\run.ps1 -SkipBuild
```

Без параметров `run.ps1` выполняет обе стадии. Для первой загрузки нужен `curl.exe`.
Архив GDC занимает около 875 МБ, распакованные хромосомы — около 3,1 ГБ.
Оставьте дополнительное место для образа и кэша Docker.
Если 25 пар FASTA/FAI уже находятся в `work/GRCh38.d1.vd1_mainChr/sepChrs`,
скрипт использует их повторно. При ошибке MD5 проверьте и замените архив в `work`.

## Linux и WSL 2

Из корня проекта в Bash можно собрать образ, проверить инструменты, подготовить GRAF,
получить референс и воспроизвести результат за один запуск. Нужны Docker и curl.
В WSL 2 при использовании Docker Desktop включите интеграцию со своим дистрибутивом.

```bash
bash run.sh
```

Сценарий использует готовый каталог `/mnt/data/ref/GRCh38.d1.vd1_mainChr/sepChrs`.
Если его нет, архив загружается в `work/ref`, проверяется MD5 и создаются 25 пар FASTA/FAI.
Задать иной корень можно командой `REF_ROOT=/path/to/ref bash run.sh`.
Путь в контейнере остаётся `/ref/GRCh38.d1.vd1_mainChr/sepChrs`. Результаты пишутся
в `work/results` от имени текущего пользователя.

- `bash run.sh --quick` собирает образ и проверяет программы, тесты и подготовку панели без генома.
- `bash run.sh --native` запускает анализ на хосте с Python 3.10+, pysam, samtools, awk и curl.
  Этот режим не проверяет сборку Docker и остальные утилиты образа.

### Ручной запуск с готовым референсом

```bash
docker run --rm -v "$PWD:/work:ro" variant-tools:local bash scripts/check.sh
docker run --rm -v "$PWD:/work" \
  -v /mnt/data/ref/GRCh38.d1.vd1_mainChr/sepChrs:/ref/GRCh38.d1.vd1_mainChr/sepChrs:ro \
  variant-tools:local bash scripts/reproduce.sh
```

Вторая команда предполагает готовый референс. [Подготовка FASTA и разбор результатов](FP_SNPs_README.md).
Повторный запуск пишет данные в `work/results/`, сравнивает каждую позицию с
`samtools faidx` и сверяет обе таблицы побайтно с `data/results/`.
Журнал содержит время запуска и при сравнении таблиц не учитывается.
GitHub Actions выполняет быструю проверку без загрузки генома.
