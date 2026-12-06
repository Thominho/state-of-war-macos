/*
 * winmm.dll proxy for Steam's steamwebhelper.exe under Wine on macOS.
 *
 * All exports are forwarded to winmm_orig.dll (a copy of Wine's builtin
 * winmm). On load, if the host process is the steamwebhelper *browser*
 * process (no "--type=" switch), " --in-process-gpu" is appended to the
 * process command line in the PEB, which is what GetCommandLineW returns.
 * This works around the black Steam window (Wine bug 56014-like behaviour).
 */
#include <windows.h>
#include <winternl.h>

static const WCHAR add_switch[] = L" --in-process-gpu";

static SIZE_T wlen(const WCHAR *s) { SIZE_T n = 0; while (s[n]) n++; return n; }

static WCHAR lower(WCHAR c) { return (c >= L'A' && c <= L'Z') ? (WCHAR)(c + 32) : c; }

static int ends_with_ci(const WCHAR *s, const WCHAR *suffix)
{
    SIZE_T a = wlen(s), b = wlen(suffix), i;
    if (b > a) return 0;
    for (i = 0; i < b; i++)
        if (lower(s[a - b + i]) != lower(suffix[i])) return 0;
    /* must be preceded by a path separator or be the whole string */
    return a == b || s[a - b - 1] == L'\\' || s[a - b - 1] == L'/';
}

static int contains(const WCHAR *s, SIZE_T slen, const WCHAR *needle)
{
    SIZE_T n = wlen(needle), i, j;
    if (n == 0 || n > slen) return 0;
    for (i = 0; i + n <= slen; i++) {
        for (j = 0; j < n && s[i + j] == needle[j]; j++) ;
        if (j == n) return 1;
    }
    return 0;
}

/*
 * Wine's kernelbase caches the command line: GetCommandLineW is
 *     48 8B 05 <disp32>    mov rax, [rip+disp32]
 *     C3                   ret
 * Point that cached pointer at our buffer too. Only done when the exact
 * instruction pattern matches; otherwise nothing is touched.
 */
static void patch_kernelbase_cache(WCHAR *buf)
{
    HMODULE kb = GetModuleHandleW(L"kernelbase.dll");
    const unsigned char *fn;
    WCHAR **slot;
    LONG disp;
    DWORD old;

    if (!kb) return;
    fn = (const unsigned char *)GetProcAddress(kb, "GetCommandLineW");
    if (!fn) return;
    if (fn[0] != 0x48 || fn[1] != 0x8B || fn[2] != 0x05 || fn[7] != 0xC3) return;

    disp = (LONG)((DWORD)fn[3] | ((DWORD)fn[4] << 8) | ((DWORD)fn[5] << 16) | ((DWORD)fn[6] << 24));
    slot = (WCHAR **)(fn + 7 + disp);

    if (!VirtualProtect(slot, sizeof(*slot), PAGE_READWRITE, &old)) return;
    *slot = buf;
    VirtualProtect(slot, sizeof(*slot), old, &old);
}

static void patch_command_line(void)
{
    WCHAR exe[MAX_PATH];
    PEB *peb = NtCurrentTeb()->ProcessEnvironmentBlock;
    UNICODE_STRING *cl;
    SIZE_T oldlen, addlen, i;
    WCHAR *buf;

    if (!GetModuleFileNameW(NULL, exe, MAX_PATH)) return;
    if (!ends_with_ci(exe, L"steamwebhelper.exe")) return;
    if (!peb || !peb->ProcessParameters) return;

    cl = &peb->ProcessParameters->CommandLine;
    if (!cl->Buffer) return;
    oldlen = cl->Length / sizeof(WCHAR);

    if (contains(cl->Buffer, oldlen, L"--type=")) return;          /* child process */
    if (contains(cl->Buffer, oldlen, L"--in-process-gpu")) return; /* already there */

    addlen = wlen(add_switch);
    if ((oldlen + addlen) * sizeof(WCHAR) >= 0xFFFE) return;

    buf = HeapAlloc(GetProcessHeap(), 0, (oldlen + addlen + 1) * sizeof(WCHAR));
    if (!buf) return;
    for (i = 0; i < oldlen; i++) buf[i] = cl->Buffer[i];
    for (i = 0; i <= addlen; i++) buf[oldlen + i] = add_switch[i];

    cl->Buffer = buf;
    cl->Length = (USHORT)((oldlen + addlen) * sizeof(WCHAR));
    cl->MaximumLength = (USHORT)(cl->Length + sizeof(WCHAR));

    patch_kernelbase_cache(buf);
}

BOOL WINAPI DllMain(HINSTANCE inst, DWORD reason, LPVOID reserved)
{
    (void)reserved;
    if (reason == DLL_PROCESS_ATTACH) {
        DisableThreadLibraryCalls(inst);
        patch_command_line();
    }
    return TRUE;
}

/* Ordinal-only stubs (ordinals 3 and 4 are stubs in Wine's winmm too). */
DWORD WINAPI proxy_stub3(void) { return 0; }
DWORD WINAPI proxy_stub4(void) { return 0; }
