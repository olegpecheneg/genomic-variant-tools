# Определение REF и ALT для панели GRAF 2.4

В исходном файле [FP_SNPs.txt](data/raw/FP_SNPs.txt) указаны два аллеля каждого SNP.
Их порядок сам по себе не определяет REF. Для каждой позиции скрипт читает основание
GRCh38.d1.vd1 и помещает совпавший аллель в REF, а второй в ALT.

## Подготовка панели

Источник — [NCBI GRAF 2.4](https://www.ncbi.nlm.nih.gov/projects/gap/cgi-bin/Software.cgi).
Исходник уже включён в репозиторий. Чтобы независимо проверить его, выполните
из корня проекта в Bash с curl, tar и awk следующие команды.

```bash
mkdir -p work
# Несмотря на параметр zip_name, сервер отдаёт архив tar.gz.
curl -fL --retry 3 'https://www.ncbi.nlm.nih.gov/projects/gap/cgi-bin/GetZip.cgi?zip_name=GRAF_files.zip' -o work/GrafPkg.tar.gz
# Извлекаем только таблицу SNP и сравниваем с сохранённой копией.
tar -xOzf work/GrafPkg.tar.gz data/FP_SNPs.txt > work/FP_SNPs.txt
cmp work/FP_SNPs.txt data/raw/FP_SNPs.txt
# Проверяем заголовок, число строк и распределение по хромосомам.
head -n 3 data/raw/FP_SNPs.txt
awk 'NR>1 {n[$2]++} END {for (c in n) print c,n[c]}' data/raw/FP_SNPs.txt | sort -n
# Получаем вход для assign-ref-alt без изменений в исходном файле.
bash scripts/prepare.sh data/raw/FP_SNPs.txt work/markers.tsv
cmp work/markers.tsv data/prepared/FP_SNPs_10k_GB38_twoAllelsFormat.tsv
```

[prepare.sh](scripts/prepare.sh) проверяет шесть исходных колонок, исключает 1 000 записей
с номером хромосомы 23 (X) и сохраняет 10 000 аутосомных SNP. Из колонок 2, 4, 1, 5 и 6
получаются `#CHROM`, `POS`, `ID`, `allele1`, `allele2`. К номеру хромосомы добавляется
`chr`, к идентификатору — `rs`. Координаты GRCh37 из третьей колонки отбрасываются.
Файл разделён табуляцией, позиции нумеруются с единицы.

Например, первая запись панели до и после отдельного шага Bash/awk выглядит так.

```text
rs#	chromosome	GB37_position	GB38_position	allele1	allele2
2887286	1	1156131	1220751	C	T

#CHROM	POS	ID	allele1	allele2
chr1	1220751	rs2887286	C	T
```

Проверить этот этап без Docker, Python и генома можно командой `bash tests/test_prepare.sh`.
Тест сравнивает результат с сохранённой таблицей, проверяет 22 аутосомы, варианты
окончаний строк и отказ при потере последней строки исходника.

## Референс

[Архив GDC](https://gdc.cancer.gov/about-data/data-harmonization-and-generation/gdc-reference-files)
содержит сборку GRCh38.d1.vd1. Следующие команды нужны на Linux, если индексов ещё нет.
Для Windows достаточно [run.ps1](run.ps1). Папка назначения должна быть новой.

```bash
mkdir -p /mnt/data/ref
curl -fL --retry 3 https://api.gdc.cancer.gov/data/254f697d-310d-4d7d-a27b-27fbf767a834 \
  -o /mnt/data/ref/GRCh38.d1.vd1.fa.tar.gz
docker run --rm -v "$PWD:/work:ro" -v /mnt/data/ref:/ref variant-tools:local \
  python3 scripts/prepare_reference.py --archive /ref/GRCh38.d1.vd1.fa.tar.gz \
  --out /ref/GRCh38.d1.vd1_mainChr/sepChrs
```

Скрипт сверяет MD5 архива с `3ffbcfe2d05d43206f57f81ebb251dc9`, потоково разбирает
FASTA и создаёт 25 пар файлов `chr*.fa` и `chr*.fa.fai` для 1–22, X, Y, M.
Для самой панели используются 22 аутосомы.

## Запуск конвертера

```bash
mkdir -p work/results
docker run --rm -v "$PWD:/work" \
  -v /mnt/data/ref/GRCh38.d1.vd1_mainChr/sepChrs:/ref/GRCh38.d1.vd1_mainChr/sepChrs:ro \
  variant-tools:local assign-ref-alt \
  -i data/prepared/FP_SNPs_10k_GB38_twoAllelsFormat.tsv \
  -o work/results/FP_SNPs_10k_GB38_REF_ALT.tsv \
  --rejects work/results/unmatched.tsv --log work/results/run.log
```

`-i/--input` и `-o/--output` обязательны. Родительские каталоги должны существовать.
Путь к FASTA внутри контейнера задаётся через `--ref-dir`. Справка доступна по `--help`.
Входной файл может иметь окончания строк LF, CRLF или CR и метку UTF-8 BOM.
При неверном заголовке, некорректном SNP, отсутствии индекса или выходе за границы
хромосомы выполнение прерывается с ненулевым кодом. До окончания проверки строк
запись ведётся во временные файлы.

## Результат

| Что обнаружено в позиции GRCh38 | Число SNP | Действие |
|---|---:|---|
| Совпал allele1 | 3 650 | Сохранён порядок |
| Совпал allele2 | 6 341 | Аллели поменяны местами |
| Оба аллеля отличаются от референса | 9 | Запись вынесена в отдельную таблицу |

В [основной таблице](data/results/FP_SNPs_10k_GB38_REF_ALT.tsv) 9 991 строка данных
(99,91 % панели). Первые три поля сохраняют хромосому, позицию и rsID.
Формат — пятиколоночный TSV. Для полного VCF потребовались бы дополнительные поля и метаданные.

В [таблице расхождений](data/results/unmatched.tsv) сохранены оба исходных аллеля
и прочитанное основание `genome_base`. Например, для rs2274617 в chr1:145899155
указаны T и C, а в сборке стоит G. Комплементарная пара A/G согласуется с G.
Для всех девяти позиций возможна такая интерпретация, но одна буква в референсе
не подтверждает ориентацию исходной записи. Автоматический разворот мог бы приписать
варианту неверный ALT. Для разрешения этих строк потребуется сверить ориентацию
и картирование конкретного rsID в GRCh38.

[Журнал](logs/run.log) содержит метки UTC, переходы между хромосомами, девять предупреждений
и итоговые счётчики. [Конвертер](src/assign_ref_alt.py) читает интервал
`[POS - 1, POS)` через `pysam.FastaFile`. [Проверка](scripts/verify.py) запрашивает
те же позиции через `samtools faidx` в записи `chr:POS-POS` и сравнивает все поля
обеих таблиц в исходном порядке. Это проверяет преобразование координат и порядок аллелей.
Оба способа используют HTSlib и одну сборку генома.
