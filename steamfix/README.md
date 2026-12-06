# steamfix: black Steam window under Wine on macOS

The Windows Steam client draws its UI with an embedded Chromium
(`steamwebhelper.exe`). Under plain Wine 11 on macOS that window stays black
unless the browser process gets **both** `--disable-gpu` and
`--in-process-gpu`.

Steam passes `--disable-gpu` itself when started with
`-cef-disable-gpu -cef-disable-gpu-compositing`, but there is no switch for
`--in-process-gpu`. This tiny `winmm.dll` adds it:

- All 186 `winmm` exports are forwarded to `winmm_orig.dll`, which is a copy
  of Wine's own builtin `winmm.dll`.
- In `DllMain` it checks whether the process is the steamwebhelper **browser**
  process (exe name `steamwebhelper.exe`, no `--type=` switch). Only then it
  appends ` --in-process-gpu` to the command line in the PEB, and it points
  Wine's cached `GetCommandLineW` result at the new string. That cache is
  patched only if the code has the exact expected shape
  (`mov rax,[rip+disp32]; ret`), otherwise nothing is touched.
- It is loaded only by `steamwebhelper.exe`, through the Wine override
  `HKCU\Software\Wine\AppDefaults\steamwebhelper.exe\DllOverrides winmm=native,builtin`.
  Games and every other program keep using Wine's builtin `winmm`.

Steam's own files are never modified, so Steam can keep updating itself.

`install.sh` copies `winmm.dll` to `C:\windows\system32`, Wine's builtin
`winmm.dll` to `C:\windows\system32\winmm_orig.dll`, and sets the override.

Rebuild with `./build.sh` (needs `brew install mingw-w64`).
