*! version 1.0.1  21aug2026  Eric A. Booth and Elizabeth Teas
*! _dd_open -- open one of the files datadictionary just wrote, using the
*! operating system's own handler.  Called from the click-to-run links the
*! command prints when it finishes.
*!
*! It uses the operating system's own opener rather than SMCL's {browse},
*! because the opener picks the right application for a .xlsx, a .dta, or a
*! folder.  The printed links are {stata ...} links that run this program.
*!
*! The path arrives through a global rather than as a literal argument so the
*! SMCL directive stays free of quotes, spaces, and colons: a Windows path
*! begins "C:", and a colon inside {stata ...} separates command from label.

program define _dd_open
    version 16.0
    args n
    if "`n'" == "" local n 1
    local f `"${DD_OPEN`n'}"'
    if `"`f'"' == "" {
        di as err "datadictionary: nothing to open"
        exit 198
    }
    capture confirm file `"`f'"'
    if _rc {
        * a folder, or something already moved
        mata: st_local("isdir", strofreal(direxists(st_local("f"))))
        if "`isdir'" != "1" {
            di as err `"datadictionary: `f' not found"'
            exit 601
        }
    }
    local q = char(34)
    if "`c(os)'" == "MacOSX" {
        shell open `q'`f'`q'
    }
    else if "`c(os)'" == "Windows" {
        winexec cmd /c start "" `q'`f'`q'
    }
    else {
        shell xdg-open `q'`f'`q' &
    }
end
