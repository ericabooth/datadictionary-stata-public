# datadictionary

Build an Excel codebook that lets a researcher size up a dataset at a glance: a
modern `descsave`.

Point `datadictionary` at the data in memory and it writes one row per
variable that puts the statistics, **% missing**, distinct count, common
values, variable and value labels, and stored `notes` side by side in a
`Variables` worksheet. On one screen you see each variable's type, how complete
it is, what its codes mean, and what values are common in it. Assembling that by
hand means running `describe`, `summarize`, `codebook`, and `tab` and comparing
the outputs. Everything goes to the screen, to a
machine-readable `.dta`, and to the Excel workbook, including the
`char varname[source]` provenance stamp written by the companion `srctag` and
`combineall` tools (shown in the `srctag` column).

That works on any cross-sectional dataset. When a study runs in waves, point
`datadictionary` at the wave files (`files()` or `folder()`) and it stacks a
per-wave row for every variable and adds a `changed` column that flags a
variable whose label was reworded or whose categories shifted since the
previous wave. That is the signal that a variable may have stopped meaning what
it used to mean.
Change detection needs the original wave files: stitching waves into one file
destroys per-wave value labels, since after `append` only one definition per
label name survives. Run it before or alongside stitching to keep that
history.

In-memory mode documents the dataset in memory (optionally restricted by
`varlist`/`if`/`in`), and with `wave(varname)` documents a stitched file with
one codebook row per variable per wave. A variable that is all-missing within a
wave shows `pctmiss` 100 for that wave, meaning *absent or never answered*: in a
stitched file the two cannot be told apart. The caller's data are preserved and
restored untouched in both modes. There are no dependencies beyond
Stata 16.0.

In-memory mode also writes a **relabel do-file** (`dofile()`), the classic
`descsave` idea, which re-applies each variable's label, value label, format,
storage type, notes, and characteristics after a dataset has been round-tripped
through CSV/Excel and another package (R, Python, a collaborator's
spreadsheet). It is `capture`-guarded and prints a re-ingestion receipt, so a
renamed or dropped column is skipped and reported rather than silently
mislabeled. An optional `dictionary()` writes a legacy `infile` dictionary
(`.dct`) for a typed whitespace-delimited read.

## Install

```stata
ssc install datadictionary
```

To install the development version from this repository instead:

```stata
net install datadictionary, from("https://raw.githubusercontent.com/ericabooth/datadictionary-stata-public/main/") replace
help datadictionary
```

## Quick start

```stata
* CROSS-SECTIONAL (the simple case): one dataset -> one codebook row per
* variable, statistics and % missing side by side, to screen + .dta + Excel
sysuse auto, clear
datadictionary
datadictionary, excel(auto_codebook) saving(auto_codebook) replace
return list

* a varlist and an if restriction work as usual
datadictionary price mpg rep78 foreign if foreign == 1, excel(imports) replace

* OVER TIME: three wave files -> per-wave rows + change detection; the Variables
* sheet gains a "changed" column flagging any variable whose label or category
* set shifted from the previous wave (put your own file, folder, and variable
* names in place of staff_*, waves, and wave below)
datadictionary, files("staff_w1.dta staff_w2.dta staff_w3.dta") ///
    wavenames("2019 2021 2023")                           ///
    excel(staff_codebook) saving(staff_codebook) replace

* the same, taking every matching file in a folder (sorted by filename)
datadictionary, folder("waves") pattern("staff_*.dta") excel(staff_codebook) replace

* an already-stitched panel: per-wave statistics and missingness
datadictionary, wave(wave) excel(stitched_codebook) replace

* portability: also write a do-file that re-applies labels/formats/notes/chars
* after a CSV round-trip, and a dictionary for a typed infile read
datadictionary, excel(auto_codebook) dofile(auto_relabel) dictionary(auto) replace
```

After each run, `datadictionary` prints clickable links to open the workbook,
the other outputs, and their containing folder.

### Round-tripping data through R, Python, or Excel

A CSV or Excel file contains the values but none of the labels, formats, notes, and
characteristics Stata attaches to them. `dofile()` writes those as runnable
code, so a dataset can leave Stata and come back with each variable's metadata
restored. The dataset's own label, notes, and characteristics are not part of the
do-file, so set those again yourself:

```stata
* 1. document + generate the relabel do-file
use staff_w1, clear
datadictionary, excel(staff_codebook) dofile(staff_relabel) replace

* 2. export the NUMERIC CODES (nolabel) so value labels reattach cleanly, and
*    quote text so a value with a line break stays in one row; then share
*    staff.csv + staff_codebook.xlsx with a collaborator
export delimited using staff.csv, nolabel quote replace

* 3. ...collaborator edits staff.csv in R / Python / Excel and returns it...

* 4. re-import and restore each variable's labels, format, notes, and characteristics
*    (the header of staff_relabel.do gives this line with stringcols() filled in
*    when the data have text columns)
import delimited using staff.csv, varnames(1) case(preserve) ///
    bindquote(strict) encoding("utf-8") asdouble clear
do staff_relabel
```

The generated do-file sets `varabbrev off`, and each line that refers to a column is
guarded with `capture`, so a column the collaborator renamed or dropped is **skipped, not
fuzzily relabeled**, and a *receipt* at the foot lists which expected variables
went missing, which extra columns appeared, and which columns came back as text
instead of numbers or the reverse. Export with `nolabel`, which
writes numeric codes. If you export the text labels instead, the column comes
back as a string and the do-file cannot re-encode it. Export with `quote` and
import with `bindquote(strict)`: without them a free-text value that contains a
line break comes back split across extra rows. Name the text columns in
`stringcols()`, or a text id such as `007` comes back as the number 7. Import with `asdouble`, or
numbers with decimals are rounded to about 7 digits. Give each
date variable a numeric format before the export (`format mydate %18.0g`), because
`export delimited` writes a formatted date as text; the do-file puts the date
format back.

The optional `dictionary()` writes a legacy free-format `infile` dictionary
(`.dct`) that `infile` uses to read a **whitespace-delimited** export in one typed step. A
`.dct` records storage type and variable label only, with no value labels,
notes, or characteristics, so the do-file is the complete tool. The dictionary
is there for teams that want one:

```stata
datadictionary, dictionary(staff) replace
export delimited using staff.txt, delimiter(tab) nolabel quote replace
infile using staff.dct, clear
```

Use this route only when no number is missing. `export delimited` writes a missing
number as an empty field, `infile` skips it, and the later values in that row move
one column to the left without an error. `datadictionary` prints a note that names
the numeric variables with missing values. For those data, use the CSV file and the
`dofile()` steps above.

The Excel workbook contains an `Overview` sheet (sources, N and variable
count per wave, generation date, notes count); a `Variables` sheet, **the
codebook**, giving one row per variable (per variable-wave over time) with
statistics, **% missing**, distinct count, common values, labels, and notes
side by side; a `ValueLabels` sheet (label name, value, text); and, in files
mode, a
`Changes` sheet (one row per detected change: wave-pair, variable, change type,
before, after). Header rows are bold.

There is **no separate Missingness sheet**: `% missing` is a column in the
`Variables` codebook, so over time you read a variable's missingness down its
wave rows. Over-time modes also add a **`changed`** column that flags any
variable whose label was reworded or whose value-label categories shifted from
the previous wave. Treat that flag as a signal that the variable may have
stopped meaning what it used to mean. (A stitched panel keeps only one label set per variable, so in-memory
`wave()` mode leaves `changed` blank; run files mode over the original wave
files to populate it.)

## Syntax

```
in-memory:  datadictionary [varlist] [if] [in] [, wave(varname) shared_options]

files mode: datadictionary, files("w1.dta w2.dta ...") [wavenames("n1 n2 ...") shared_options]
            datadictionary, folder(dirpath) [pattern(str) wavenames("n1 n2 ...") shared_options]

shared_options: excel(filename) saving(filename) replace
                examples(#) top(#) nochars nonotes flow(filename)

in-memory only: dofile(filename) dictionary(filename) norecast
```

`excel()` and `examples()` share the stem `ex`: `ex()` is `excel()`, and
`examples()` must be spelled `exam()` or longer.

`flow(filename)` reads a journal written by the companion `surveymap` package
(a tab-separated file, one row per survey event) and appends two columns to the
codebook rows, matched on variable name: `pct_answered_sm`, the percent of
respondents in scope who answered the item, and `skipped_by_sm`, the skip logic
that routes respondents around it (for example `voted==0`). Codebook variables
absent from the journal get missing values; journal items absent from the
codebook are counted in one note line. A file that is not a surveymap journal
stops the command with error 459. It works in every mode.

See `help datadictionary` for details on every option.

## Stored results

`datadictionary` stores the following in `r()`:

| Result        | Meaning                                                              |
| ------------- | -------------------------------------------------------------------- |
| `r(nvars)`    | number of codebook rows: variables documented (variable-waves in over-time modes) |
| `r(nchanges)` | number of changes detected across waves (0 outside files mode)        |
| `r(xlsx)`     | path of the Excel workbook written (only with `excel()`)              |
| `r(dta)`      | path of the codebook dataset written (only with `saving()`)           |
| `r(dofile)`   | path of the relabel do-file written (only with `dofile()`)            |
| `r(dct)`      | path of the dictionary written (only with `dictionary()`)             |

## Related work

- Roger Newson's `descsave` (SSC) exports variable-level attributes to a
  dataset or do-file; `datadictionary` adds over-time change detection, missingness
  patterns, example values, and the notes/chars/srctag harvest.
- Kishor Das's `codebookout` (SSC) writes a one-dataset codebook to Excel;
  `datadictionary` adds the multi-wave file comparison and the multi-sheet workbook
  (value labels and changes, with % missing in the codebook sheet).
- Built-in `codebook` prints a rich per-variable report but stores no
  machine-readable product; `datadictionary` writes one (`saving()`) plus the Excel
  workbook, and tracks how the file changes across waves.

## Limitations in v1.0.x

- Change detection compares consecutive waves; a variable that skips a wave
  is counted as dropped and then added.
- Each value label is cut at 2,000 characters in the `ValueLabels` sheet. When two
  long label sets start alike, the `Changes` sheet shows the text from just before
  the first difference.
- Example values and top categories are truncated to 2,000 characters per
  cell.
- A dataset with variables but 0 observations (an empty template) is refused
  with error 2000; add one placeholder row to document it.
- `dofile()` reattaches value labels only when the data was exported with
  `nolabel` (numeric codes); a column exported as its text labels comes back
  as a string it cannot re-encode.
- The value cell in the `ValueLabels` sheet is empty for an extended missing value
  (`.a`, `.b`).
- `dictionary()` produces a free-format `infile` dictionary, which is
  whitespace-delimited and records storage type and variable label only; for a
  general comma-delimited CSV round-trip with labels, notes, and chars, use
  `dofile()`.

## Changes

- **1.0.7** (2026-12-27): `excel()` works in a folder with an accented name, and it first saves a workbook that `putexcel` has open. A path that starts with `~` or goes through a linked folder is recognized as an input file. With `files()` or `folder()`, the label of the `saving()` dataset names the files that were documented.
- **1.0.6** (2026-12-27): the import line in the header of the relabel do-file has `asdouble`, so numbers are read in double precision. Labels, notes, and characteristics may start with an apostrophe or end in a backtick. `folder()` stops at a file name with a macro character.
- **1.0.5** (2026-12-27): the header of the relabel do-file gives the import line with `stringcols()` for the text columns, and its receipt names a column that came back as text instead of numbers or the reverse. An output file may not be a file that the command reads.
- **1.0.4** (2026-12-26): value-label sets are compared at full length, and `dictionary()` prints a note when a numeric variable has missing values.
- **1.0.3** (2026-12-10): the relabel do-file and its messages fit an 80-column window.
- **1.0.2** (2026-11-09): the `srctag` column shows the `source` tag that `srctag` and `combineall` write. The round-trip recipe keeps text with line breaks. The clickable open links accept `~` and Windows paths.
- **1.0.1** (2026-11-09): `$` and backticks in labels, notes, characteristics, and string values are kept as typed on screen, in the workbook, and in the relabel do-file.
- **1.0.0** (2026-07-14): first release.

## Companion book

`datadictionary` is used in Chapters 5, 6, and 13 of:

Booth, E. A., and E. Teas. January 2027. *Applied Program Evaluation Using Stata:
A Practical Workflow from Data to Deliverables*. Austin, TX: Applied Evidence Press.
<https://ericabooth.github.io/applied-evaluation-stata/>

## Authors

Eric A. Booth, Sr Researcher, Texas 2036 (eric.a.booth@gmail.com)

Elizabeth Teas, Sr Research Scientist, Far Harbor, LLC (easohns@gmail.com)

## License

MIT. See [LICENSE](LICENSE). Copyright (c) 2026 Eric A. Booth and Elizabeth Teas.

Support: eric.a.booth@gmail.com
