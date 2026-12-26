*! version 1.0.7  27dec2026  Eric A. Booth and Elizabeth Teas
*! datadictionary: enhanced, over-time-ready codebook generator
*! (a modern descsave)
* 1.0.7  27dec2026  excel() works in a folder with an accented name and saves a
*                   workbook that putexcel has open; paths that start with ~ or
*                   go through a linked folder are recognized as input files;
*                   with files() or folder(), the label of the saving()
*                   dataset names the files documented
* 1.0.6  27dec2026  relabel do-file: the import line has asdouble; labels, notes,
*                   and characteristics may start with an apostrophe or end in
*                   a backtick
* 1.0.5  27dec2026  relabel do-file: its header gives the import line with
*                   stringcols() for the text columns, and its receipt names a
*                   column that came back as text instead of numbers or the
*                   reverse; an output file may not be an input file
* 1.0.4  26dec2026  value-label sets are compared at full length; dictionary()
*                   prints a note when a numeric variable has missing values
* 1.0.3  10dec2026  relabel do-file and its messages fit 80 columns
* 1.0.2  09nov2026  srctag column reads char varname[source]; round-trip recipe
*                   keeps text with line breaks; open links accept ~ and \ paths
* 1.0.1  09nov2026  $ and backticks in labels, notes, characteristics, and string
*                   values kept as typed
* 1.0.0  14jul2026  first release
*
*  version 16.0 is the floor the package is tested against; no feature above
*  that baseline is required.  The caller's data are preserved and restored
*  untouched in both modes (restore happens automatically at program exit).

program define datadictionary, rclass
    version 16.0

    syntax [varlist(default=none)] [if] [in] [,          ///
        WAve(varname) FILes(string) FOLder(string)       ///
        PATtern(string) WAVENames(string)                ///
        EXcel(string) SAVing(string) REPlace             ///
        DOfile(string) DICTionary(string) NORECast       ///
        EXAMples(integer 3) TOP(integer 5)               ///
        NOCHars NONotes FLOW(string) ]
    mata: _dd_plain("excel saving dofile dictionary")

    * ---- option validation ---------------------------------------------------
    if `examples' < 1 {
        di as err "examples() must be a positive integer"
        exit 198
    }
    if `top' < 1 {
        di as err "top() must be a positive integer"
        exit 198
    }
    if `"`files'"' != "" & `"`folder'"' != "" {
        di as err "files() and folder() may not be combined; use one or the other"
        exit 198
    }
    if `"`pattern'"' != "" & `"`folder'"' == "" {
        di as err "pattern() requires folder()"
        exit 198
    }
    local filesmode = (`"`files'"' != "" | `"`folder'"' != "")
    if !`filesmode' & `"`wavenames'"' != "" {
        di as err "wavenames() applies to files mode only; specify files() or folder()"
        exit 198
    }
    if `filesmode' {
        if "`wave'" != "" {
            di as err "wave() applies to in-memory mode only; in files mode each file is a wave (name them with wavenames())"
            exit 198
        }
        if `"`if'`in'"' != "" | "`varlist'" != "" {
            di as err "varlist, if, and in apply to in-memory mode only"
            exit 198
        }
        if `"`dofile'"' != "" | `"`dictionary'"' != "" {
            di as err "dofile() and dictionary() describe a single dataset and run in in-memory mode only; load one wave and run datadictionary without files()/folder()"
            exit 198
        }
    }
    if `filesmode' & "`norecast'" != "" {
        di as err "norecast applies to dofile() only"
        exit 198
    }

    * ---- output file names, checked before any work ---------------------------
    if `"`excel'"' != "" {
        if lower(substr(`"`excel'"', -5, .)) != ".xlsx" local excel `"`excel'.xlsx"'
        capture confirm new file `"`excel'"'
        if _rc & _rc != 602 {
            di as err `"cannot write excel file `excel'; check that its folder exists"'
            exit _rc
        }
        if _rc & "`replace'" == "" {
            di as err `"excel file `excel' already exists; specify the replace option"'
            exit 602
        }
    }
    if `"`saving'"' != "" {
        if lower(substr(`"`saving'"', -4, .)) != ".dta" local saving `"`saving'.dta"'
        capture confirm new file `"`saving'"'
        if _rc & _rc != 602 {
            di as err `"cannot write saving file `saving'; check that its folder exists"'
            exit _rc
        }
        if _rc & "`replace'" == "" {
            di as err `"saving file `saving' already exists; specify the replace option"'
            exit 602
        }
    }
    if `"`dofile'"' != "" {
        if lower(substr(`"`dofile'"', -3, .)) != ".do" local dofile `"`dofile'.do"'
        capture confirm new file `"`dofile'"'
        if _rc & _rc != 602 {
            di as err `"cannot write dofile `dofile'; check that its folder exists"'
            exit _rc
        }
        if _rc & "`replace'" == "" {
            di as err `"dofile `dofile' already exists; specify the replace option"'
            exit 602
        }
    }
    if `"`dictionary'"' != "" {
        if lower(substr(`"`dictionary'"', -4, .)) != ".dct" local dictionary `"`dictionary'.dct"'
        capture confirm new file `"`dictionary'"'
        if _rc & _rc != 602 {
            di as err `"cannot write dictionary `dictionary'; check that its folder exists"'
            exit _rc
        }
        if _rc & "`replace'" == "" {
            di as err `"dictionary `dictionary' already exists; specify the replace option"'
            exit 602
        }
    }

    if `"`flow'"' != "" {
        capture confirm file `"`flow'"'
        if _rc {
            di as err `"flow file `flow' not found"'
            exit 601
        }
    }

    * ---- resolve the file list (files mode) ------------------------------------
    local nfiles 0
    if `"`folder'"' != "" {
        if `"`pattern'"' == "" local pattern "*.dta"
        if substr(`"`folder'"', -1, .) == "/" {
            local folder = substr(`"`folder'"', 1, strlen(`"`folder'"') - 1)
        }
        local fnames : dir `"`folder'"' files `"`pattern'"'
        local fnames : list sort fnames
        * a name with a macro character would be changed when it is read back
        mata: st_local("badn", _dd_badname(st_local("fnames")))
        if `"`macval(badn)'"' != "" {
            di as err "file name " `"`macval(badn)'"' " contains a macro character (" ///
                char(36) " or " char(96) "); rename the file and run datadictionary again"
            exit 198
        }
        foreach f of local fnames {
            if substr(`"`f'"', 1, 2) == "._" continue
            local ++nfiles
            local file`nfiles' `"`folder'/`f'"'
        }
        if `nfiles' == 0 {
            di as err `"no files in folder(`folder') match pattern(`pattern')"'
            exit 601
        }
    }
    else if `"`files'"' != "" {
        local rest `"`files'"'
        gettoken f rest : rest
        while `"`f'"' != "" {
            local ++nfiles
            local file`nfiles' `"`f'"'
            gettoken f rest : rest
        }
    }
    if `filesmode' {
        forvalues i = 1/`nfiles' {
            confirm file `"`file`i''"'
        }
        * wave names: wavenames() tokens, else the file basename minus .dta
        local nwn 0
        local restwn `"`wavenames'"'
        gettoken w restwn : restwn
        while `"`w'"' != "" {
            local ++nwn
            local wn`nwn' `"`macval(w)'"'
            gettoken w restwn : restwn
        }
        if `nwn' > 0 & `nwn' != `nfiles' {
            di as err "wavenames() lists `nwn' names for `nfiles' files"
            exit 198
        }
        if `nwn' == 0 {
            forvalues i = 1/`nfiles' {
                local bn `"`file`i''"'
                local sl = max(strrpos(`"`bn'"', "/"), strrpos(`"`bn'"', char(92)))
                if `sl' > 0 local bn = substr(`"`bn'"', `sl' + 1, .)
                local dt = strrpos(`"`bn'"', ".")
                if `dt' > 0 local bn = substr(`"`bn'"', 1, `dt' - 1)
                local wn`i' `"`bn'"'
            }
        }
        local nw = `nfiles'
    }

    * ---- an output file may not be one of the files being documented ----------
    local nin 0
    if `filesmode' {
        forvalues i = 1/`nfiles' {
            local ++nin
            local in`nin' `"`file`i''"'
        }
    }
    else if `"`c(filename)'"' != "" {
        local ++nin
        local in`nin' `"`c(filename)'"'
    }
    if `"`flow'"' != "" {
        local ++nin
        local in`nin' `"`flow'"'
    }
    * (by name first; with replace, also a link to one of them)
    foreach how in same link {
      foreach o in excel saving dofile dictionary {
        if `"``o''"' == "" | ("`how'" == "link" & "`replace'" == "") continue
        forvalues i = 1/`nin' {
            mata: st_local("clash", strofreal(_dd_`how'(st_local("`o'"), st_local("in`i'"))))
            if `clash' {
                di as err `"`o'(): ``o'' is a file that this command reads; choose another name"'
                exit 198
            }
        }
      }
    }

    * ---- in-memory mode: sample selection ---------------------------------------
    if !`filesmode' {
        if "`varlist'" == "" {
            if c(k) == 0 {
                di as err "no variables to document: the dataset in memory is empty and no files() or folder() was specified"
                exit 2000
            }
            unab varlist : _all
        }
        if _N == 0 {
            di as err "no observations: the dataset in memory has variables but 0 observations;"
            di as err "    datadictionary needs at least one observation to document"
            exit 2000
        }
        marksample touse, novarlist strok
        quietly count if `touse'
        if r(N) == 0 {
            di as err "no observations selected by the varlist/if/in restriction"
            exit 2000
        }
    }

    * ---- everything below runs on scratch copies; the caller's data are
    * ---- restored automatically when the program exits --------------------------
    preserve
    local srcname = cond(`"`c(filename)'"' == "", "data in memory", `"`c(filename)'"')

    tempname MH VH CH FF WV BT AT
    tempfile MAIN VLAB CHG SIG CHGF
    postfile `MH' int wavenum str80 wave str128 name str12 type str49 format ///
        str320 varlab str128 vallab double n double pctmiss double distinct   ///
        double mean double sd double min double p50 double max              ///
        str2000 examples str2000 notes str2000 srctag str2000 chars         ///
        using `"`MAIN'"'
    postfile `VH' int wavenum str128 lname double value str2000 label using `"`VLAB'"'

    local totnotes 0
    local lbls ""

    * ============================ FILES MODE ======================================
    if `filesmode' {
        forvalues i = 1/`nfiles' {
            quietly use `"`file`i''"', clear
            local N`i' = _N
            mata: st_strscalar("`WV'", _dd_cut(st_local("wn`i'"), 80))
            _dd_rows, mh(`MH') wavenum(`i') wave(`WV')  ///
                examples(`examples') top(`top') `nochars' `nonotes'
            local k`i' = r(k)
            local totnotes = `totnotes' + r(nnotes)
            local flbl `"`r(lblnames)'"'
            if `"`flbl'"' != "" {
                _dd_postvl, vh(`VH') waves(`i') labels(`flbl')
            }
        }
        local nw = `nfiles'
    }

    * =========================== IN-MEMORY MODE ===================================
    else {
        quietly keep if `touse'
        local keepvars `varlist'
        if "`wave'" != "" local keepvars : list keepvars | wave
        quietly keep `keepvars'
        local NKEPT = _N

        * ---- relabel do-file and/or dictionary, from the full documented data
        * ---- in memory (harvesting below may subset or overwrite it) -----------
        if `"`dofile'"' != "" {
            _dd_dofile, dofile(`"`dofile'"') srcname(`"`srcname'"') ///
                `nochars' `nonotes' `norecast'
        }
        if `"`dictionary'"' != "" {
            _dd_dict, dictionary(`"`dictionary'"') srcname(`"`srcname'"')
        }

        if "`wave'" == "" {
            * ---- cross-sectional: one codebook row per variable ----
            _dd_rows, mh(`MH') wavenum(0) vars(`varlist') ///
                examples(`examples') top(`top') `nochars' `nonotes'
            local totnotes = r(nnotes)
            local lbls `"`r(lblnames)'"'
            local nw 0
            if `"`lbls'"' != "" {
                _dd_postvl, vh(`VH') waves(0) labels(`lbls')
            }
        }
        else {
            * ---- stitched panel: one codebook row per variable per wave.
            * ---- Stitching leaves one value-label set per variable, so per-wave
            * ---- value labels and label-change detection are not available here
            * ---- (use files mode for those); per-wave statistics and missingness
            * ---- are.  A variable all-missing within a wave shows 100% missing. -
            * Waves are numbered by egen group() (numeric order, or sorted
            * strings; missing waves left out, as levelsof does) and each
            * wave's name is read straight from the data, so a $ or a
            * backtick in a string wave value is never macro-expanded.
            capture confirm string variable `wave'
            local strwave = (_rc == 0)
            local wvallab : value label `wave'
            tempvar wg wrow
            quietly egen long `wg' = group(`wave')
            quietly summarize `wg', meanonly
            local nomiss = _N - r(N)
            local nw = cond(r(N) > 0, r(max), 0)
            if `nw' == 0 {
                di as err "wave(`wave') is missing in every selected observation"
                exit 2000
            }
            quietly gen long `wrow' = _n
            forvalues w = 1/`nw' {
                quietly summarize `wrow' if `wg' == `w', meanonly
                local o = r(min)
                if `strwave' {
                    local wn`w' = `wave'[`o']
                }
                else if "`wvallab'" != "" {
                    local wv = `wave'[`o']
                    local wn`w' : label (`wave') `wv'
                }
                else local wn`w' = strtrim(string(`wave'[`o'], "%18.0g"))
            }
            quietly drop `wrow'
            local gvars : list keepvars - wave
            tempfile MEMALL
            quietly save `"`MEMALL'"'
            forvalues w = 1/`nw' {
                quietly use `"`MEMALL'"', clear
                quietly keep if `wg' == `w'
                local N`w' = _N
                quietly keep `gvars'
                mata: st_strscalar("`WV'", _dd_cut(st_local("wn`w'"), 80))
                _dd_rows, mh(`MH') wavenum(`w') wave(`WV') vars(`gvars') ///
                    examples(`examples') top(`top') `nochars' `nonotes'
                local k`w' = r(k)
                local totnotes = `totnotes' + r(nnotes)
                local lbls `"`lbls' `r(lblnames)'"'
            }
            local lbls : list uniq lbls
            * surviving value labels (one set per variable in a stitched file);
            * repeated per wave so the ValueLabels sheet lines up with Variables
            quietly use `"`MEMALL'"', clear
            if `"`lbls'"' != "" & `nw' > 0 {
                _dd_postvl, vh(`VH') waves(1/`nw') labels(`lbls')
            }
        }
    }

    postclose `MH'
    postclose `VH'

    quietly use `"`MAIN'"', clear
    local nvars = _N

    * ---- change detection across waves (files mode only: stitching waves into
    * ---- one file destroys per-wave value labels, so this cannot be done on a
    * ---- combined in-memory file) ------------------------------------------------
    local nchanges 0
    if `filesmode' {
        * one signature string per (wave, value-label set): "v=label | v=label"
        local havesig 0
        quietly use `"`VLAB'"', clear
        if _N > 0 {
            sort wavenum lname value
            quietly gen strL _p = string(value, "%13.0g") + "=" + label
            quietly by wavenum lname: gen strL _s = _p if _n == 1
            quietly by wavenum lname: replace _s = _s[_n - 1] + " | " + _p if _n > 1
            quietly by wavenum lname: keep if _n == _N
            * the whole set is compared; the Changes sheet shows a part of it
            quietly gen strL vsig = _s
            keep wavenum lname vsig
            rename lname vallab
            quietly save `"`SIG'"'
            local havesig 1
        }
        quietly use `"`MAIN'"', clear
        if `havesig' {
            quietly merge m:1 wavenum vallab using `"`SIG'"', keep(1 3) ///
                keepusing(vsig) nogenerate
            quietly replace vsig = "" if vallab == ""
        }
        else quietly gen str1 vsig = ""
        tempfile MAINS
        quietly save `"`MAINS'"'

        postfile `CH' str244 wavepair str128 name str40 change ///
            str2000 before str2000 after using `"`CHG'"'
        postfile `FF' int wavenum str128 name str24 kind using `"`CHGF'"'
        forvalues i = 1/`= `nfiles' - 1' {
            local j = `i' + 1
            mata: st_strscalar("`WV'", _dd_cut(st_local("wn`i'"), 80) + " -> " + _dd_cut(st_local("wn`j'"), 80))
            quietly use `"`MAINS'"', clear
            quietly keep if wavenum == `i'
            keep name type format varlab vallab vsig
            foreach x in type format varlab vallab vsig {
                rename `x' `x'0
            }
            tempfile A
            quietly save `"`A'"'
            quietly use `"`MAINS'"', clear
            quietly keep if wavenum == `j'
            keep name type format varlab vallab vsig
            quietly merge 1:1 name using `"`A'"'
            sort name
            forvalues r = 1/`=_N' {
                local nm = name[`r']
                if _merge[`r'] == 2 {
                    post `CH' (`WV') ("`nm'") ("variable dropped") ("") ("")
                }
                else if _merge[`r'] == 1 {
                    post `CH' (`WV') ("`nm'") ("variable added") ("") ("")
                }
                else {
                    foreach x in type format varlab {
                        if `x'0[`r'] != `x'[`r'] {
                            if "`x'" == "type"   local ct "storage type changed"
                            if "`x'" == "format" local ct "display format changed"
                            if "`x'" == "varlab" local ct "variable label changed"
                            post `CH' (`WV') ("`nm'") ("`ct'") (`x'0[`r']) (`x'[`r'])
                            if "`x'" == "varlab" post `FF' (`j') ("`nm'") ("label")
                        }
                    }
                    local lb = vallab0[`r']
                    local la = vallab[`r']
                    local sb = vsig0[`r']
                    local sa = vsig[`r']
                    if vallab0[`r'] != vallab[`r'] | vsig0[`r'] != vsig[`r'] {
                        mata: _dd_window("sb", "sa")
                        mata: st_strscalar("`BT'", st_local("lb") == "" ? "(none)" : _dd_cut(st_local("lb") + ": " + st_local("sb"), 2000))
                        mata: st_strscalar("`AT'", st_local("la") == "" ? "(none)" : _dd_cut(st_local("la") + ": " + st_local("sa"), 2000))
                        post `CH' (`WV') ("`nm'") ("value label set changed") (`BT') (`AT')
                        post `FF' (`j') ("`nm'") ("categories")
                    }
                }
            }
        }
        postclose `CH'
        postclose `FF'
        quietly use `"`CHG'"', clear
        local nchanges = _N
    }

    * ---- attach a "changed since previous wave" flag to each codebook row.
    * ---- Only files mode can detect it: a stitched panel keeps one label set
    * ---- per variable, so a wave-to-wave label change leaves no trace.  The
    * ---- flag marks a variable whose meaning may have shifted between waves. --
    local haveflags 0
    if `filesmode' {
        quietly use `"`CHGF'"', clear
        if _N > 0 {
            quietly gen byte _lab = (kind == "label")
            quietly gen byte _cat = (kind == "categories")
            collapse (max) _lab _cat, by(wavenum name)
            quietly gen str24 changed = cond(_lab & _cat, "label+categories", ///
                cond(_lab == 1, "label", "categories"))
            keep wavenum name changed
            tempfile FLAGS
            quietly save `"`FLAGS'"'
            local haveflags 1
        }
    }
    quietly use `"`MAIN'"', clear
    quietly gen long _seq = _n
    if `haveflags' {
        quietly merge 1:1 wavenum name using `"`FLAGS'"', keep(1 3) nogenerate
    }
    sort _seq
    quietly drop _seq
    capture confirm variable changed
    if _rc quietly gen str24 changed = ""
    quietly replace changed = "" if changed == "."
    quietly save `"`MAIN'"', replace

    * ---- flow(): append surveymap's pct_answered_sm and skipped_by_sm to the
    * ---- codebook rows, matched on variable name.  Applied to `MAIN' here so
    * ---- both the Variables sheet and the saving() dataset carry the columns.
    if `"`flow'"' != "" {
        _dd_flow, flow(`"`flow'"') main(`"`MAIN'"')
    }

    * ---- display ---------------------------------------------------------------------
    local overtime = (`nw' > 0)
    di as txt _n "datadictionary 1.0.7"
    if `filesmode' {
        di as txt "  mode: " as res "files" as txt "    files: " as res `nfiles' ///
            as txt "    codebook rows: " as res `nvars'
        di as txt "  changes detected across waves: " as res `nchanges'
    }
    else {
        di as txt "  mode: " as res "in-memory" as txt "    source: " as res `"`srcname'"'
        di as txt "  observations: " as res `NKEPT' as txt "    variables documented: " as res `nvars'
        if `overtime' di as txt "  stitched waves (" as res "`wave'" as txt "): " as res `nw'
        if "`wave'" != "" {
            if `nomiss' > 0 di as txt "  observations with a missing wave, left out: " as res `nomiss'
        }
    }

    quietly use `"`MAIN'"', clear
    local lastw = -1
    forvalues r = 1/`=_N' {
        if wavenum[`r'] != `lastw' {
            local lastw = wavenum[`r']
            if `overtime' {
                di as txt _n "{hline 80}"
                mata: st_strscalar("`WV'", st_local("wn`lastw'"))
                di as txt "wave " as res `WV' as txt ///
                    "  (N = " as res `N`lastw'' as txt ", variables = " as res `k`lastw'' as txt ")"
            }
            di as txt "{hline 80}"
            di as txt %-13s "name" %-8s "type" %-9s "format" ///
                %8s "N" %7s "miss%" %6s "dist" "  " %-24s "label" ///
                cond(`overtime', "  changed", "")
            di as txt "{hline 80}"
        }
        local nm = name[`r']
        local ty = type[`r']
        local fm = format[`r']
        local cf = changed[`r']
        di as res %-13s abbrev("`nm'", 12) as txt %-8s "`ty'" ///
            %-9s abbrev("`fm'", 8) as res %8.0f n[`r'] %7.1f pctmiss[`r'] ///
            %6.0f distinct[`r'] as txt "  " %-24s abbrev(subinstr(varlab[`r'], char(10), " ", .), 24) _c
        if `overtime' & "`cf'" != "" di as err "  <- `cf'"
        else di ""
    }
    di as txt "{hline 80}"

    if `filesmode' & `nchanges' > 0 {
        di as txt _n "Changes detected across waves:"
        quietly use `"`CHG'"', clear
        forvalues r = 1/`=_N' {
            local nm = name[`r']
            local ct = change[`r']
            di as txt "  " %-16s wavepair[`r'] cond(strlen(wavepair[`r']) > 15, " ", "") ///
                as res %-13s abbrev("`nm'", 12) ///
                as txt %-26s "`ct'" _c
            if before[`r'] + after[`r'] != "" {
                di as txt "  " abbrev(subinstr(before[`r'], char(10), " ", .), 24) " -> " ///
                    abbrev(subinstr(after[`r'], char(10), " ", .), 24)
            }
            else di ""
        }
    }

    * ---- saving(): the machine-readable codebook -----------------------------------
    if `"`saving'"' != "" {
        quietly use `"`MAIN'"', clear
        if !`overtime' quietly drop wave wavenum changed
        else order wave name, first
        label variable name     "variable name"
        label variable type     "storage type"
        label variable format   "display format"
        label variable varlab   "variable label"
        label variable vallab   "value-label name"
        label variable n        "N nonmissing"
        label variable pctmiss  "% missing"
        label variable distinct "distinct nonmissing values"
        label variable mean     "mean"
        label variable sd       "std. dev."
        label variable min      "minimum"
        label variable p50      "median"
        label variable max      "maximum"
        label variable examples "example values / top categories"
        label variable notes    "stored notes"
        label variable srctag   "char [source] (srctag/combineall/projectbuilder)"
        label variable chars    "other characteristics"
        if `overtime' {
            label variable wave    "wave"
            label variable wavenum "wave order"
            capture label variable changed "changed vs previous wave"
        }
        * with files() or folder() the label names the files documented, or
        * their number when the names do not fit in the 80 characters
        if `filesmode' {
            local srcname ""
            forvalues i = 1/`nfiles' {
                local bn `"`file`i''"'
                local sl = max(strrpos(`"`bn'"', "/"), strrpos(`"`bn'"', char(92)))
                if `sl' > 0 local bn = substr(`"`bn'"', `sl' + 1, .)
                local srcname `"`srcname' `bn'"'
            }
            if ustrlen(`"`srcname'"') > 55 local srcname " `nfiles' files"
            local srcname = substr(`"`srcname'"', 2, .)
        }
        label data `"datadictionary codebook: `srcname'"'
        quietly compress
        quietly save `"`saving'"', replace
        di as txt _n "wrote " as res `"`saving'"'
    }

    * ---- excel(): multi-sheet workbook ------------------------------------------------
    if `"`excel'"' != "" {
        * a workbook of the user's that putexcel has open is saved first
        capture quietly putexcel save
        if _rc == 0 di as txt "note: the workbook that putexcel had open was saved and closed"
        * Stata cannot reopen a workbook in a folder with an accented name, so
        * that workbook is built in the temporary folder and then copied
        local xl `"`excel'"'
        local xltmp = (strlen(`"`excel'"') != ustrlen(`"`excel'"'))
        if `xltmp' {
            tempfile xlt
            local xl `"`xlt'.xlsx"'
            di as txt "(the workbook is built in the temporary folder and then copied)"
        }
        capture noisily {
        * Overview sheet (created first so it is the workbook's first sheet)
        * (a workbook that could not be saved earlier leaves a file handle that
        * -putexcel clear- keeps and that stops the next -putexcel set-)
        capture putexcel clear
        capture mata: rmexternal("__putexcel_open_fhandle")
        putexcel set `"`xl'"', sheet("Overview") replace open
        putexcel A1 = "datadictionary codebook", bold
        putexcel A2 = "Generated"
        putexcel B2 = "`c(current_date)' `c(current_time)'"
        putexcel A3 = "Mode"
        local modestr = cond(`filesmode', "files", "in-memory")
        putexcel B3 = "`modestr'"
        putexcel A4 = "Source"
        if `filesmode' {
            local srclist ""
            forvalues i = 1/`nfiles' {
                local srclist `"`srclist'`file`i''; "'
            }
            local srclist = substr(`"`srclist'"', 1, max(1, strlen(`"`srclist'"') - 2))
            putexcel B4 = `"`srclist'"'
        }
        else putexcel B4 = `"`srcname'"'
        putexcel A5 = "Codebook rows"
        putexcel B5 = `nvars'
        putexcel A6 = "Variable notes harvested"
        putexcel B6 = `totnotes'
        local rr 7
        if `filesmode' {
            putexcel A`rr' = "Changes detected"
            putexcel B`rr' = `nchanges'
            local ++rr
        }
        local ++rr
        if `overtime' {
            putexcel A`rr' = "Wave", bold
            putexcel B`rr' = "N", bold
            putexcel C`rr' = "Variables", bold
            forvalues w = 1/`nw' {
                local ++rr
                mata: st_strscalar("`WV'", st_local("wn`w'"))
                putexcel A`rr' = `WV'
                putexcel B`rr' = `N`w''
                putexcel C`rr' = `k`w''
            }
        }
        else {
            putexcel A`rr' = "N", bold
            putexcel B`rr' = "Variables", bold
            local ++rr
            putexcel A`rr' = `NKEPT'
            putexcel B`rr' = `nvars'
        }
        putexcel save
        putexcel clear

        * Variables sheet: the codebook.  % missing sits beside the statistics,
        * common values, labels, and notes; over-time modes add a wave column
        * and a "changed vs previous wave" flag.  (No separate Missingness sheet:
        * pctmiss is a column here.)
        quietly use `"`MAIN'"', clear
        quietly drop wavenum
        if !`overtime' quietly drop wave changed
        else order wave name, first
        if _N > 0 {
            quietly export excel using `"`xl'"', sheet("Variables") ///
                sheetreplace firstrow(variables)
        }
        _dd_bold, file(`"`xl'"') sheet("Variables")

        * ValueLabels sheet
        quietly use `"`VLAB'"', clear
        if `overtime' {
            quietly gen str80 wave = ""
            forvalues w = 1/`nw' {
                mata: st_strscalar("`WV'", _dd_cut(st_local("wn`w'"), 80))
                quietly replace wave = `WV' if wavenum == `w'
            }
            order wave lname value label
        }
        quietly drop wavenum
        if _N > 0 {
            quietly export excel using `"`xl'"', sheet("ValueLabels") ///
                sheetreplace firstrow(variables)
        }
        _dd_bold, file(`"`xl'"') sheet("ValueLabels")

        * Changes sheet (files mode only: see the change-detection note above)
        if `filesmode' {
            quietly use `"`CHG'"', clear
            if _N > 0 {
                quietly export excel using `"`xl'"', sheet("Changes") ///
                    sheetreplace firstrow(variables)
            }
            _dd_bold, file(`"`xl'"') sheet("Changes")
        }

        if `xltmp' quietly copy `"`xl'"' `"`excel'"', replace
        }
        local rc = _rc
        if `xltmp' capture erase `"`xl'"'
        if `rc' {
            * leave putexcel usable after a workbook that could not be saved
            capture putexcel clear
            capture mata: rmexternal("__putexcel_open_fhandle")
            exit `rc'
        }
        di as txt "wrote " as res `"`excel'"'
    }

    if `"`dofile'"' != ""     di as txt "wrote " as res `"`dofile'"' as txt " (relabel do-file)"
    if `"`dictionary'"' != "" di as txt "wrote " as res `"`dictionary'"' as txt " (infile dictionary)"

    * ---- clickable links to open the outputs and their folder --------------------------
    if `"`excel'`saving'`dofile'`dictionary'"' != "" {
        di as txt _n "Open:"
        global DD_NLINK ""
        if `"`excel'"'      != "" _dd_link, path(`"`excel'"')      tag("codebook (Excel)")
        if `"`saving'"'     != "" _dd_link, path(`"`saving'"')     tag("codebook (.dta)")
        if `"`dofile'"'     != "" _dd_link, path(`"`dofile'"')     tag("relabel do-file")
        if `"`dictionary'"' != "" _dd_link, path(`"`dictionary'"') tag("infile dictionary")
        _dd_link, path(`"`excel'`saving'`dofile'`dictionary'"') tag("containing folder") folder
    }

    * ---- stored results -----------------------------------------------------------------
    return scalar nvars    = `nvars'
    return scalar nchanges = `nchanges'
    if `"`excel'"' != ""      return local xlsx `"`excel'"'
    if `"`saving'"' != ""     return local dta `"`saving'"'
    if `"`dofile'"' != ""     return local dofile `"`dofile'"'
    if `"`dictionary'"' != "" return local dct `"`dictionary'"'
end


* ---------------------------------------------------------------------------
* _dd_link: print a clickable SMCL link that opens a file (or its folder) in
* the OS.  The path is made absolute against the current directory so the link
* works no matter where the Results window scrolls to.
* ---------------------------------------------------------------------------
program define _dd_link
    version 16.0
    syntax , PATH(string) TAG(string) [ FOLDER ]
    * absolute path.  A leading ~ is expanded the way Stata's own file
    * commands expand it (HOME; on Windows USERPROFILE, then HOMEDRIVE +
    * HOMEPATH, then HOME), and a path starting with / or \ (including a
    * \\server share) or a drive letter is already absolute.
    local p `"`path'"'
    if substr(`"`p'"', 1, 1) == "~" & inlist(substr(`"`p'"', 2, 1), "", "/", char(92)) {
        local hm : environment HOME
        if "`c(os)'" == "Windows" {
            local up : environment USERPROFILE
            local hd : environment HOMEDRIVE
            local hp : environment HOMEPATH
            if `"`up'"' != "" local hm `"`up'"'
            else if `"`hd'`hp'"' != "" local hm `"`hd'`hp'"'
        }
        local rest = substr(`"`p'"', 2, .)
        if `"`hm'"' != "" local p `"`hm'`rest'"'
    }
    if !inlist(substr(`"`p'"', 1, 1), "/", char(92)) & substr(`"`p'"', 2, 1) != ":" {
        local p `"`c(pwd)'/`p'"'
    }
    if "`folder'" != "" {
        * strip to the directory
        local sl = max(strrpos(`"`p'"', "/"), strrpos(`"`p'"', char(92)))
        if `sl' > 1 local p = substr(`"`p'"', 1, `sl' - 1)
    }
    * The link runs a command rather than handing a path to {browse}: SMCL
    * gives a {browse} target to the platform URL parser, and on macOS that
    * can abort Stata outright.  The OS opener also picks the right
    * application for a .xlsx or a folder, which a browser does not.
    * The path travels in a global so the directive itself carries no quote,
    * space, or colon (a Windows path starts "C:", and a colon inside
    * {stata ...} would split the command from its label).
    global DD_NLINK = cond("$DD_NLINK" == "", 1, $DD_NLINK + 1)
    global DD_OPEN${DD_NLINK} `"`p'"'
    di as txt `"  {stata _dd_open ${DD_NLINK}:`tag'}"'
end


* ---------------------------------------------------------------------------
* _dd_flow: merge the item rows of a surveymap journal into the codebook
* tempfile, adding pct_answered_sm (percent of respondents in scope who
* answered the item) and skipped_by_sm (the skip logic that routes
* respondents around it, e.g. "voted==0").  The journal is a tab-separated
* file read by column name; it must carry class, var, pct_answered, and
* gated_by columns or the command stops with error 459.  Codebook rows keep
* their order and their key column "name"; unmatched codebook rows get
* missing/empty values; journal items absent from the codebook are dropped
* and counted in one note line.  The _sm suffix keeps the new columns clear
* of the codebook's own.  Runs on scratch data; callers reload `MAIN' after.
* ---------------------------------------------------------------------------
program define _dd_flow
    version 16.0
    syntax , FLOW(string) MAIN(string)

    quietly import delimited `"`flow'"', delimiter(tab) varnames(1) ///
        stringcols(_all) encoding("utf-8") clear
    foreach c in class var pct_answered gated_by {
        capture confirm variable `c'
        if _rc {
            di as err `"flow(): `flow' is not a surveymap journal (no `c' column)"'
            exit 459
        }
    }
    quietly keep if class == "item"
    quietly gen name = var
    quietly gen double pct_answered_sm = real(pct_answered)
    quietly gen skipped_by_sm = gated_by
    quietly replace skipped_by_sm = "" if skipped_by_sm == "."
    quietly keep name pct_answered_sm skipped_by_sm
    quietly duplicates drop name, force
    tempfile FJ
    quietly save `"`FJ'"'

    quietly use `"`main'"', clear
    quietly gen long _seq = _n
    quietly merge m:1 name using `"`FJ'"'
    quietly count if _merge == 2
    local nun = r(N)
    quietly drop if _merge == 2
    quietly drop _merge
    sort _seq
    quietly drop _seq
    label variable pct_answered_sm "% answered (surveymap journal)"
    label variable skipped_by_sm   "routed around by (surveymap journal)"
    order pct_answered_sm skipped_by_sm, last
    quietly save `"`main'"', replace
    if `nun' > 0 {
        di as txt "flow(): " as res `nun' as txt ///
            " journal item(s) have no codebook row and were skipped"
    }
end


* ---------------------------------------------------------------------------
* _dd_rows: harvest one codebook row per variable of the dataset in memory
* and post it to the main postfile.  Returns r(k) (variables documented),
* r(nnotes) (variable notes seen), and r(lblnames) (value labels attached).
* The routine sorts the data while computing distinct counts and example
* values; callers must not rely on row order afterward.
* ---------------------------------------------------------------------------
program define _dd_rows, rclass
    version 16.0
    syntax , MH(name) WAVENUM(integer) EXAMPLES(integer) TOP(integer) ///
        [ WAVE(string) VARS(string) NOCHARS NONOTES ]

    if `"`vars'"' == "" unab vars : _all
    local NT = _N
    * text goes to -post- in string scalars, so no quote in it is parsed
    tempname SW SL SE SN ST SC
    scalar `SW' = ""
    if "`wave'" != "" scalar `SW' = `wave'
    local nnotes 0
    local lblnames ""
    local k 0

    foreach v of local vars {
        local ++k
        local ty : type `v'
        local fm : format `v'
        local vl : variable label `v'
        local ll : value label `v'
        if "`ll'" != "" local lblnames `lblnames' `ll'
        local isstr = (strpos("`ty'", "str") == 1)

        * N nonmissing and % missing
        if `isstr' quietly count if `v' != ""
        else quietly count if !missing(`v')
        local nn = r(N)
        local pctm = cond(`NT' > 0, 100 * (`NT' - `nn') / `NT', .)

        * distinct nonmissing values
        local dist 0
        if `nn' > 0 {
            tempvar tg
            if `isstr' {
                quietly bysort `v': gen byte `tg' = (_n == 1 & `v' != "")
            }
            else quietly bysort `v': gen byte `tg' = (_n == 1 & !missing(`v'))
            quietly count if `tg'
            local dist = r(N)
            drop `tg'
        }

        * numeric summary statistics (blank for strings)
        local mn .
        local sd .
        local mi .
        local md .
        local mx .
        if !`isstr' & `nn' > 0 {
            quietly summarize `v', detail
            local mn = r(mean)
            local sd = r(sd)
            local mi = r(min)
            local md = r(p50)
            local mx = r(max)
        }

        * example values: distinct examples for strings; top categories by
        * frequency, as "label (n, pct%)", for value-labeled variables
        local ex ""
        if `isstr' & `nn' > 0 {
            sort `v'
            local ct 0
            local o 1
            * the data are sorted, so a new distinct value differs from the
            * row above; comparing in the data (not in macros) keeps $ and
            * backticks in a value from being expanded
            while `ct' < `examples' & `o' <= `NT' {
                if `v'[`o'] != "" & (`o' == 1 | `v'[`o'] != `v'[`o' - 1]) {
                    local cur = `v'[`o']
                    local ++ct
                    mata: _dd_add("ex", ", ", st_local("cur"))
                }
                local ++o
            }
        }
        else if "`ll'" != "" & `nn' > 0 {
            tempname F R
            capture quietly tabulate `v', sort matcell(`F') matrow(`R')
            if _rc == 0 {
                local tot = r(N)
                local take = min(`top', rowsof(`R'))
                forvalues j = 1/`take' {
                    local vv = `R'[`j', 1]
                    local ff = `F'[`j', 1]
                    local pc = strtrim(string(100 * `ff' / `tot', "%5.1f"))
                    capture local lb : label (`v') `vv'
                    if _rc local lb "`vv'"
                    mata: _dd_add("ex", ", ", st_local("lb") + " (`ff', `pc'%)")
                }
            }
        }

        * stored notes
        local ntxt ""
        if "`nonotes'" == "" {
            local k0 : char `v'[note0]
            capture local k0 = int(real("`k0'"))
            if "`k0'" == "" | "`k0'" == "." local k0 0
            forvalues j = 1/`k0' {
                local t : char `v'[note`j']
                * -notes drop- leaves an empty note behind
                if `: length local t' == 0 continue
                mata: _dd_add("ntxt", " | ", "`j'. " + st_local("t"))
                local ++nnotes
            }
        }

        * characteristics: the provenance stamp in the srctag column, all
        * others concatenated.  The stamp is char[source], which srctag,
        * combineall and projectbuilder write (1.0.2; 1.0.1 and earlier read
        * char[srctag], which none of them writes, so the column was empty).
        * A variable with no char[source] but a char[srctag] still has that
        * one shown in the column.
        local st ""
        local ch ""
        if "`nochars'" == "" {
            local stc "source"
            local st : char `v'[source]
            if `: length local st' == 0 {
                local stc "srctag"
                local st : char `v'[srctag]
            }
            local allc : char `v'[]
            foreach c of local allc {
                if "`c'" == "`stc'" continue
                if regexm("`c'", "^note[0-9]+$") | "`c'" == "note0" continue
                local cv : char `v'[`c']
                mata: _dd_add("ch", "; ", "`c'=" + st_local("cv"))
            }
        }

        mata: st_strscalar("`SL'", st_local("vl"))
        foreach p in "SE ex" "SN ntxt" "ST st" "SC ch" {
            gettoken s p : p
            local p = strtrim("`p'")
            mata: st_strscalar("``s''", _dd_cut(st_local("`p'"), 2000))
        }
        post `mh' (`wavenum') (`SW') ("`v'") ("`ty'") ("`fm'") ///
            (`SL') ("`ll'") (`nn') (`pctm') (`dist')          ///
            (`mn') (`sd') (`mi') (`md') (`mx')                            ///
            (`SE') (`SN') (`ST') (`SC')
    }

    local lblnames : list uniq lblnames
    return local lblnames `lblnames'
    return scalar nnotes = `nnotes'
    return scalar k = `k'
end


* ---------------------------------------------------------------------------
* _dd_postvl: post every value of the named value labels to the value-label
* postfile, once per wave in waves().  Reads the labels with st_vlload rather
* than -uselabel-, which runs -label save- output back through the macro
* expander and so turns a $name in label text into the global's contents.
* ---------------------------------------------------------------------------
program define _dd_postvl
    version 16.0
    syntax , VH(name) WAVES(numlist integer >=0) LABELS(namelist)
    * alphabetical by label name, the order -uselabel- produced
    local labels : list sort labels
    tempname TX
    foreach lname of local labels {
        mata: _dd_vlload("`lname'", 0)
        forvalues j = 1/`__dd_nv' {
            mata: st_strscalar("`TX'", st_local("__dd_t`j'"))
            foreach w of local waves {
                post `vh' (`w') ("`lname'") (`__dd_v`j'') (`TX')
            }
        }
    }
end


* ---------------------------------------------------------------------------
* _dd_bold: bold the header row of one sheet via putexcel.  Headers come from
* the dataset in memory (variable names, or variable labels with -labels-).
* putexcel creates the sheet when it does not exist yet, so this also writes
* header-only sheets for empty tables.
* ---------------------------------------------------------------------------
program define _dd_bold
    version 16.0
    syntax , FILE(string) SHEET(string) [ LABels ]
    unab allv : _all
    local k : word count `allv'
    putexcel set `"`file'"', sheet("`sheet'") modify open
    forvalues c = 1/`k' {
        local v : word `c' of `allv'
        if "`labels'" != "" {
            local h : variable label `v'
            if `"`h'"' == "" local h "`v'"
        }
        else local h "`v'"
        if `c' <= 26 local L = char(64 + `c')
        else local L = char(64 + int((`c' - 1) / 26)) + char(65 + mod(`c' - 1, 26))
        putexcel `L'1 = `"`macval(h)'"', bold
    }
    putexcel save
    putexcel clear
end


* ---------------------------------------------------------------------------
* _dd_dofile: write a do-file that re-applies variable labels, value labels,
* display formats, storage types, notes, and characteristics to a dataset
* after a CSV/Excel round-trip.  Runs on the documented data in memory.  Every
* restore is -capture-d so a renamed/dropped column is skipped, not fatal, and
* a receipt at the foot reports what did not match on re-ingestion.
* ---------------------------------------------------------------------------
program define _dd_dofile
    version 16.0
    syntax , DOfile(string) SRCname(string) [ NOCHars NONotes NORECast ]

    unab vars : _all

    * attached value labels, in variable order, unique
    local lblnames ""
    foreach v of local vars {
        local ll : value label `v'
        if "`ll'" != "" local lblnames `lblnames' `ll'
    }
    local lblnames : list uniq lblnames

    * basename for the -do- hint in the header
    local base `"`dofile'"'
    local sl = max(strrpos(`"`base'"', "/"), strrpos(`"`base'"', char(92)))
    if `sl' > 0 local base = substr(`"`base'"', `sl' + 1, .)

    * text columns, by position, and dates, for the lines in the header
    local strs ""
    local dates ""
    local cols ""
    local i 0
    local lo 0
    foreach v in `vars' "" {
        local ++i
        local ty ""
        local fm ""
        if "`v'" != "" {
            local ty : type `v'
            local fm : format `v'
        }
        if substr("`ty'", 1, 3) == "str" {
            local strs `strs' `v'
            if !`lo' local lo `i'
        }
        else {
            if `lo' == `i' - 1 & `lo' local cols `cols' `lo'
            else if `lo' local cols `cols' `lo'/`=`i' - 1'
            local lo 0
            if substr("`fm'", 1, 2) == "%t" | substr("`fm'", 1, 3) == "%-t" ///
                | substr("`fm'", 1, 2) == "%d" | substr("`fm'", 1, 3) == "%-d" local dates `dates' `v'
        }
    }

    tempname fh
    quietly file open `fh' using `"`dofile'"', write text replace
    file write `fh' `"*! Relabel do-file written by datadictionary 1.0.7"' _n
    file write `fh' `"*! Source: `srcname'"' _n
    file write `fh' `"*! Generated: `c(current_date)' `c(current_time)'"' _n
    file write `fh' `"*!"' _n
    file write `fh' `"*! Restores variable labels, value labels, display formats, storage types,"' _n
    file write `fh' `"*! notes, and characteristics after a CSV/Excel round-trip (e.g. a file sent"' _n
    file write `fh' `"*! to a collaborator working in R, Python, or Excel and returned as data)."' _n
    file write `fh' `"*! Typical round-trip:"' _n
    if "`dates'" != "" _dd_wrap, fh(`fh') lead("*!     format") text(`dates' %18.0g)
    file write `fh' `"*!     export delimited using "share.csv", nolabel quote replace"' _n
    file write `fh' `"*!     * ...collaborator edits share.csv in R/Python/Excel and returns it..."' _n
    file write `fh' `"*!     import delimited using "share.csv", varnames(1) case(preserve) ///"' _n
    if "`strs'" != "" _dd_wrap, fh(`fh') lead("*!         stringcols(") text(`cols') tail(") ///")
    file write `fh' `"*!         bindquote(strict) encoding("utf-8") asdouble clear"' _n
    file write `fh' `"*!     do `base'"' _n
    file write `fh' `"*! Export with -nolabel-, which saves value-labeled variables as numeric"' _n
    file write `fh' `"*! codes; this file reattaches the code-to-label mappings.  Every command"' _n
    file write `fh' `"*! below is -capture-d, so a column the collaborator renamed or dropped is"' _n
    file write `fh' `"*! skipped rather than stopping the run; the receipt at the foot reports what"' _n
    file write `fh' `"*! did not match.  -quote- on export and -bindquote(strict)- on import keep a"' _n
    file write `fh' `"*! text value that contains a line break (a free-text answer) in one row."' _n
    if "`strs'" != "" {
        file write `fh' `"*! -stringcols()- numbers the text columns, so 007 stays text; change the"' _n
        file write `fh' `"*! numbers if the columns were moved."' _n
    }
    if "`dates'" != "" {
        file write `fh' `"*! The -format- line sends dates as numbers; this file restores their format."' _n
    }
    file write `fh' "" _n

    * match column names exactly (not by abbreviation), so a renamed column is
    * skipped, never fuzzily relabeled; the prior setting is restored at the end
    file write `fh' `"local __dd_va = c(varabbrev)"' _n
    file write `fh' `"set varabbrev off"' _n
    file write `fh' "" _n

    * value-label definitions, one -label define ..., modify- line per value
    * (the form -label save- writes), with $ and backticks in the label text
    * escaped so that running the do-file does not macro-expand them
    if "`lblnames'" != "" {
        file write `fh' `"* ---- value-label definitions ----"' _n
        foreach lname of local lblnames {
            mata: _dd_vlload("`lname'", 1)
            forvalues j = 1/`__dd_nv' {
                mata: st_local("m", st_local("__dd_m`j'"))
                if "`m'" == "1" {
                    mata: st_local("L", "mata: st_vlmodify(" + char(34) + "`lname'" + char(34) + ", `__dd_v`j'', " + st_local("__dd_t`j'") + ")")
                }
                else {
                    local L `"label define `lname' `__dd_v`j'' `"`macval(__dd_t`j')'"', modify"'
                }
                file write `fh' `"`macval(L)'"' _n
            }
        }
        file write `fh' "" _n
    }

    * per-variable: storage type, variable label, format, value label
    file write `fh' `"* ---- variable labels, storage types, formats, value labels ----"' _n
    foreach v of local vars {
        local ty : type `v'
        local fm : format `v'
        local vl : variable label `v'
        local ll : value label `v'
        * the import reads decimals as double; a float column goes back to float
        local fc = cond("`ty'" == "float", ", force", "")
        if "`norecast'" == "" file write `fh' `"capture recast `ty' `v'`fc'"' _n
        if `: length local vl' > 0 {
            mata: st_local("m", strofreal(_dd_hard(st_local("vl"))))
            if `m' mata: st_local("L", "capture mata: st_varlabel(" + char(34) + "`v'" + char(34) + ", " + _dd_lit(st_local("vl")) + ")")
            else {
                mata: st_local("vl", _dd_esc(st_local("vl")))
                local L `"capture label variable `v' `"`macval(vl)'"'"'
            }
            file write `fh' `"`macval(L)'"' _n
        }
        file write `fh' `"capture format `v' `fm'"' _n
        if "`ll'" != "" file write `fh' `"capture label values `v' `ll'"' _n
    }
    file write `fh' "" _n

    * notes
    if "`nonotes'" == "" {
        local wrotehdr 0
        foreach v of local vars {
            local k0 : char `v'[note0]
            capture local k0 = int(real("`k0'"))
            if "`k0'" == "" | "`k0'" == "." local k0 0
            forvalues j = 1/`k0' {
                local t : char `v'[note`j']
                if `: length local t' == 0 continue
                if !`wrotehdr' {
                    file write `fh' `"* ---- notes ----"' _n
                    local wrotehdr 1
                }
                mata: st_local("m", strofreal(_dd_hard(st_local("t"))))
                if `m' mata: st_local("t", _dd_lit(st_local("t")))
                else mata: st_local("t", _dd_esc(st_local("t")))
                * -note- expands its text a second time, so no escaping
                * survives it; the note is appended through the note0 and
                * noteN characteristics instead.  nref holds a literal
                * reference to the local __dd_n, built from char() so that
                * it is written to the do-file unexpanded
                local nref = char(96) + "__dd_n" + char(39)
                local L1 `"capture confirm variable `v', exact"'
                local L2 `"if !_rc {"'
                local L3 `"    local __dd_n : char `v'[note0]"'
                local L4 `"    local __dd_n = cond(real("`macval(nref)'") < ., real("`macval(nref)'"), 0) + 1"'
                if `m' mata: st_local("L5", "    mata: st_global(" + char(34) + "`v'[note" + st_local("nref") + "]" + char(34) + ", " + st_local("t") + ")")
                else {
                    local L5 `"    char define `v'[note`macval(nref)'] `"`macval(t)'"'"'
                }
                local L6 `"    char define `v'[note0] `macval(nref)'"'
                local L7 `"}"'
                forvalues q = 1/7 {
                    file write `fh' `"`macval(L`q')'"' _n
                }
            }
        }
        if `wrotehdr' file write `fh' "" _n
    }

    * characteristics (the char[source] stamp and any others; notes above)
    if "`nochars'" == "" {
        local wrotehdr 0
        foreach v of local vars {
            local allc : char `v'[]
            foreach c of local allc {
                if regexm("`c'", "^note[0-9]+$") | "`c'" == "note0" continue
                local cv : char `v'[`c']
                mata: st_local("m", strofreal(_dd_hard(st_local("cv"))))
                if `m' {
                    * confirm first: st_global() would accept a missing column
                    mata: st_local("L", "capture confirm variable `v', exact" + char(10) + "if !_rc mata: st_global(" + char(34) + "`v'[`c']" + char(34) + ", " + _dd_lit(st_local("cv")) + ")")
                }
                else mata: st_local("cv", _dd_esc(st_local("cv")))
                if !`wrotehdr' {
                    file write `fh' `"* ---- characteristics (including the char[source] stamp) ----"' _n
                    local wrotehdr 1
                }
                if !`m' {
                    local L `"capture char define `v'[`c'] `"`macval(cv)'"'"'
                }
                file write `fh' `"`macval(L)'"' _n
            }
        }
        if `wrotehdr' file write `fh' "" _n
    }

    * re-ingestion receipt: what matched, what did not.  The receipt is plain
    * Stata that runs when the collaborator's file is re-imported.  It contains
    * `macro' references, which cannot be emitted through ordinary macro
    * expansion (the produced backtick would re-expand); each line is stored as
    * a template with @ standing for the open-quote ` and | for the close-quote
    * ', then subinstr swaps in the real characters and -macval- writes the
    * result verbatim.
    * -do- echoes every line with ". " or "> " in front, so no template line
    * is longer than 77 characters: the expected-variable list is wrapped
    * across /// continuation lines, the long receipt lines are split the
    * same way, and the variable lists they print are SMCL paragraphs,
    * which wrap between names instead of mid-word.
    local nT 0
    local T`++nT' `"* ---- re-ingestion receipt: what matched, what did not ----"'
    local T`++nT' `"local __dd_expected ///"'
    local vline "   "
    foreach v of local vars {
        if strlen(`"`vline' `v' ///"') > 77 {
            local T`++nT' `"`vline' ///"'
            local vline "   "
        }
        local vline `"`vline' `v'"'
    }
    local T`++nT' `"`vline'"'
    local T`++nT' `"local __dd_text ///"'
    local vline "   "
    foreach v of local strs {
        if strlen(`"`vline' `v' ///"') > 77 {
            local T`++nT' `"`vline' ///"'
            local vline "   "
        }
        local vline `"`vline' `v'"'
    }
    if "`strs'" == "" local T`nT' `"local __dd_text """'
    else local T`++nT' `"`vline'"'
    local T`++nT' `"local __dd_other """'
    local T`++nT' `"local __dd_missing """'
    local T`++nT' `"foreach __dd_v of local __dd_expected {"'
    local T`++nT' `"    capture confirm variable @__dd_v|, exact"'
    local T`++nT' `"    if _rc local __dd_missing "@__dd_missing| @__dd_v|""'
    local T`++nT' `"    else {"'
    local T`++nT' `"        local __dd_s : list __dd_v in __dd_text"'
    local T`++nT' `"        capture confirm string variable @__dd_v|, exact"'
    local T`++nT' `"        if (_rc == 0) != @__dd_s| ///"'
    local T`++nT' `"            local __dd_other "@__dd_other| @__dd_v|""'
    local T`++nT' `"    }"'
    local T`++nT' `"}"'
    local T`++nT' `"capture unab __dd_present : _all"'
    local T`++nT' `"local __dd_extra : list __dd_present - __dd_expected"'
    local T`++nT' `"local __dd_ne : word count @__dd_expected|"'
    local T`++nT' `"local __dd_nm : word count @__dd_missing|"'
    local T`++nT' `"local __dd_nr = @__dd_ne| - @__dd_nm|"'
    local T`++nT' `"display as text _n "{hline 64}""'
    local T`++nT' `"display as text "datadictionary relabel receipt""'
    local T`++nT' `"display as text "  expected variables : @__dd_ne|""'
    local T`++nT' `"display as text "  restored (matched) : @__dd_nr|""'
    local T`++nT' `"if "@__dd_missing|" != "" display as text ///"'
    local T`++nT' `"    "{p 2 4 2}NOT found (renamed or dropped?):@__dd_missing|{p_end}""'
    local T`++nT' `"if "@__dd_other|" != "" display as text ///"'
    local T`++nT' `"    "{p 2 4 2}text read as numbers, or numbers as text:@__dd_other|{p_end}""'
    local T`++nT' `"if "@__dd_extra|" != "" display as text ///"'
    local T`++nT' `"    "{p 2 4 2}extra columns (added, not in codebook): @__dd_extra|{p_end}""'
    local T`++nT' `"display as text "{hline 64}""'
    local T`++nT' `"set varabbrev @__dd_va|"'
    forvalues i = 1/`nT' {
        local L = subinstr(subinstr(`"`T`i''"', "@", char(96), .), "|", char(39), .)
        file write `fh' `"`macval(L)'"' _n
    }
    file close `fh'
end


* ---------------------------------------------------------------------------
* _dd_wrap: write a comment line, wrapped so that no line is over 77 characters
* ---------------------------------------------------------------------------
program define _dd_wrap
    version 16.0
    syntax , FH(name) LEAD(string) TEXT(string) [ TAIL(string) ]
    local line `"`lead'"'
    local sep = cond(substr(`"`lead'"', -1, 1) == "(", "", " ")
    foreach w of local text {
        if strlen(`"`line'`sep'`w' ///"') > 73 {
            file write `fh' `"`line' ///"' _n
            local line "*!            "
            local sep " "
        }
        local line `"`line'`sep'`w'"'
        local sep " "
    }
    file write `fh' `"`line'`tail'"' _n
end


* ---------------------------------------------------------------------------
* _dd_dict: write a free-format -infile- dictionary (.dct) describing storage
* type and variable label per variable, for teams that want a Stata dictionary
* for archival or single-step typed ingestion.  A dictionary is legacy and
* narrower than the relabel do-file: free-format -infile- is WHITESPACE- (not
* comma-) delimited and a dictionary carries type + variable label only (no
* value labels, notes, or chars).  It reads a tab/space-delimited file whose
* strings are quoted and whose value-labeled variables are exported as numeric
* codes, with the header row skipped by _first(2).  For the general CSV
* round-trip use -import delimited- plus the relabel do-file instead.
* ---------------------------------------------------------------------------
program define _dd_dict
    version 16.0
    syntax , DICTionary(string) SRCname(string)

    unab vars : _all

    * default data-file reference: same basename as the dictionary, .txt
    local dbase `"`dictionary'"'
    local sl = max(strrpos(`"`dbase'"', "/"), strrpos(`"`dbase'"', char(92)))
    if `sl' > 0 local dbase = substr(`"`dbase'"', `sl' + 1, .)
    local dt = strrpos(`"`dbase'"', ".")
    if `dt' > 0 local dbase = substr(`"`dbase'"', 1, `dt' - 1)
    local dataref `"`dbase'.txt"'

    tempname fh LB
    quietly file open `fh' using `"`dictionary'"', write text replace
    file write `fh' `"infile dictionary using "`dataref'" {"' _n
    file write `fh' `"    _first(2)"' _n
    file write `fh' `"    * datadictionary dictionary for `srcname'"' _n
    file write `fh' `"    * generated `c(current_date)' `c(current_time)'"' _n
    file write `fh' `"    * Storage type + variable label only.  Value labels, notes, and"' _n
    file write `fh' `"    * characteristics need the companion relabel do-file (datadictionary,"' _n
    file write `fh' `"    * dofile()).  Free-format -infile- is WHITESPACE-delimited, so prepare the"' _n
    file write `fh' `"    * data file with:"' _n
    file write `fh' `"    *     export delimited using "`dataref'", delimiter(tab) nolabel quote replace"' _n
    file write `fh' `"    * (numeric codes for labeled variables, strings quoted, tab separators)."' _n
    file write `fh' `"    * The header row is skipped by _first(2).  Read it back with:"' _n
    file write `fh' `"    *     infile using "`dictionary'", clear"' _n
    file write `fh' `"    * Use it only when no number is missing: -infile- skips an empty field, and"' _n
    file write `fh' `"    * the later values in that row then move one column to the left."' _n
    file write `fh' `"    * For a general comma-delimited CSV use import delimited + the do-file."' _n
    foreach v of local vars {
        local ty : type `v'
        local vl : variable label `v'
        * a dictionary quotes labels with "; embedded double quotes would break
        * the line, so soften them to single quotes (the do-file keeps them exact)
        mata: st_local("vl", subinstr(subinstr(subinstr(st_local("vl"), char(34), "'"), char(13), " "), char(10), " "))
        if `: length local vl' > 0 {
            mata: st_strscalar("`LB'", st_local("vl"))
            file write `fh' "    `ty' `v' " _char(34) (`LB') _char(34) _n
        }
        else file write `fh' `"    `ty' `v'"' _n
    }
    file write `fh' `"}"' _n
    file close `fh'
    * free-format -infile- skips an empty field, so a missing number shifts a row
    local missn ""
    local dates ""
    foreach v of local vars {
        capture confirm numeric variable `v'
        if _rc continue
        local fm : format `v'
        if regexm("`fm'", "^%-?[td]") local dates `dates' `v'
        quietly count if missing(`v')
        if r(N) > 0 local missn `missn' `v'
    }
    if "`missn'" != "" {
        display as txt "note: these numeric variables have missing values: " as res "`missn'"
        display as txt "      infile would misplace the values in those rows; use a CSV file and dofile()"
    }
    if "`dates'" != "" {
        display as txt "note: these variables are dates: " as res "`dates'"
        display as txt "      type " as res "format `dates' %18.0g" as txt " before the export; infile cannot read a formatted date"
    }
end


* ---------------------------------------------------------------------------
* Mata helpers for the relabel do-file.  Text written into a do-file is
* macro-expanded when that do-file runs, so a $ or a backtick in a label,
* note, or characteristic must be written as \$ or \` to survive.
* ---------------------------------------------------------------------------
version 16.0
mata:

// first file name in a dir list that macro expansion would change
string scalar _dd_badname(string scalar list)
{
    string rowvector w
    string scalar    b
    real scalar      j

    w = tokens(list)
    for (j = 1; j <= cols(w); j++) {
        b = w[j]
        if (substr(b, 1, 2) == char(96) + char(34)) b = substr(b, 3, strlen(b) - 4)
        else if (substr(b, 1, 1) == char(34))       b = substr(b, 2, strlen(b) - 2)
        if (substr(b, 1, 2) == "._") continue
        if (strpos(b, char(96)) | regexm(b, "[$][A-Za-z_{]")) return(b)
    }
    return("")
}
string scalar _dd_esc(string scalar s)
{
    s = subinstr(s, char(96), char(92) + char(96))
    return(subinstr(s, char(36), char(92) + char(36)))
}

// 1 when s cannot be written between compound quotes on one do-file line
real scalar _dd_hard(string scalar s)
{
    return(strpos(s, char(34) + char(39)) > 0 | strpos(s, char(96) + char(34)) > 0 |
        strpos(s, char(92) + char(36)) > 0 | strpos(s, char(92) + char(96)) > 0 |
        strpos(s, char(10)) > 0 | strpos(s, char(13)) > 0 |
        substr(s, -1, 1) == char(96) | substr(s, 1, 1) == char(39))
}

// s as a Mata string expression that a do-file can contain on one line
string scalar _dd_lit(string scalar s)
{
    real scalar   i
    real rowvector c
    string scalar q

    q = char(34)
    c = (34, 36, 96, 39, 10, 13)
    for (i = 1; i <= cols(c); i++) s = subinstr(s, char(c[i]), char(1) + strofreal(c[i]) + char(2))
    s = subinstr(subinstr(s, char(1), q + "+char("), char(2), ")+" + q)
    return(q + s + q)
}

// append text to a local
void _dd_add(string scalar name, string scalar sep, string scalar text)
{
    st_local(name, st_local(name) == "" ? text : st_local(name) + sep + text)
}

// the first n bytes of s, without half of a multi-byte character
string scalar _dd_cut(string scalar s, real scalar n)
{
    if (strlen(s) <= n) return(s)
    while (n > 0 & _dd_cont(s, n + 1)) n--
    return(substr(s, 1, n))
}

// 1 when two paths name the same file
real scalar _dd_same(string scalar a, string scalar b)
{
    return(ustrlower(ustrnormalize(_dd_abs(a), "nfc")) == ustrlower(ustrnormalize(_dd_abs(b), "nfc")))
}

// 1 when out is a link to the file in, or in is a link to out.  Two names with
// the same bytes are told apart by writing out again as a separate file, so
// that a later write to out cannot change in.
real scalar _dd_link(string scalar out0, string scalar in0)
{
    real scalar   fh, gone
    string scalar s, out, in

    out = _dd_abs(out0)
    in = _dd_abs(in0)
    if (!fileexists(out) | !fileexists(in)) return(0)
    s = _dd_bytes(out, .)
    if (s == "") return(0)
    if (s != _dd_bytes(in, strlen(s))) return(0)
    if (_unlink(out)) return(0)
    gone = !fileexists(in)
    fh = fopen(out, "w")
    fwrite(fh, s)
    fclose(fh)
    return(gone)
}

// all bytes of a file; "" if its size is not want, or is over 1 GB
string scalar _dd_bytes(string scalar f, real scalar want)
{
    real scalar   fh, n
    string scalar s

    fh = _fopen(f, "r")
    if (fh < 0) return("")
    fseek(fh, 0, 1)
    n = ftell(fh)
    fseek(fh, 0, -1)
    s = (n > 0 & n <= 1e9 & (want >= . | n == want) ? fread(fh, n) : "")
    fclose(fh)
    return(s)
}

// stop when the value of an option contains a character that Stata would expand
void _dd_plain(string scalar opts)
{
    string rowvector o
    string scalar    s
    real scalar      i

    o = tokens(opts)
    for (i = 1; i <= cols(o); i++) {
        s = st_local(o[i])
        if (strpos(s, char(96)) | regexm(s, "[" + char(36) + "]([A-Za-z_]|" + char(123) + ")")) {
            errprintf("%s() may not contain a backtick or a dollar sign followed by a letter\n", o[i])
            exit(198)
        }
    }
}

// the full path of f; the change of folder resolves ~ and linked folders
string scalar _dd_abs(string scalar f)
{
    string scalar old, d, b

    old = pwd()
    pathsplit(f, d, b)
    if (d == "") return(pathresolve(old, b))
    if (d == "~" | substr(d, 1, 2) == "~/" | substr(d, 1, 2) == "~" + char(92)) {
        if (_chdir("~") == 0) {
            d = pathjoin(pwd(), "." + substr(d, 2, .))
            (void) _chdir(old)
        }
    }
    d = pathresolve(old, d)
    // the last / matters: without it, _chdir() leaves out a .. at the end
    if (_chdir(d + "/") == 0) {
        d = pwd()
        (void) _chdir(old)
    }
    return(pathresolve(d, b))
}

// two label sets that share their first 1,800 characters are shown from just
// before the first difference, so the changed part fits in the Changes sheet
void _dd_window(string scalar lb, string scalar la)
{
    string scalar b, a
    real scalar   p, n, step

    b = st_local(lb)
    a = st_local(la)
    if (substr(b, 1, 1800) != substr(a, 1, 1800)) return
    if (b == a) return
    n = min((strlen(b), strlen(a)))
    p = 1800
    for (step = 4096; step >= 1; step = step / 2) {
        while (p + step <= n & substr(b, p + 1, step) == substr(a, p + 1, step)) p = p + step
    }
    p = p - 60
    // start on a whole UTF-8 character
    while (p > 1 & ((p <= strlen(b) & _dd_cont(b, p)) | (p <= strlen(a) & _dd_cont(a, p)))) p--
    st_local(lb, "... " + substr(b, p, .))
    st_local(la, "... " + substr(a, p, .))
}

// 1 when byte p of s continues a multi-byte character
real scalar _dd_cont(string scalar s, real scalar p)
{
    real scalar c
    c = ascii(substr(s, p, 1))
    return(c >= 128 & c < 192)
}

// load value label lname into locals __dd_nv, __dd_v#, __dd_t# (text cut
// to 2,000 characters; escaped for a do-file when esc != 0)
void _dd_vlload(string scalar lname, real scalar esc)
{
    real colvector    v
    string colvector  t
    real scalar       j

    st_vlload(lname, v, t)
    st_local("__dd_nv", strofreal(rows(v)))
    for (j = 1; j <= rows(v); j++) {
        st_local("__dd_v" + strofreal(j), strofreal(v[j], "%21.0g"))
        st_local("__dd_m" + strofreal(j), strofreal(_dd_hard(t[j])))
        if (!esc)              st_local("__dd_t" + strofreal(j), _dd_cut(t[j], 2000))
        else if (_dd_hard(t[j])) st_local("__dd_t" + strofreal(j), _dd_lit(t[j]))
        else                   st_local("__dd_t" + strofreal(j), _dd_esc(t[j]))
    }
}
end
