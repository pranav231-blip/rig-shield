local fs = require("fs")
local logger = require("logger")
local utils = require("utils")

local ffi_ok, ffi = pcall(require, "ffi")
local win32_ready = false
local shell32 = nil
local user32 = nil
local advapi32 = nil
local gdi32 = nil

if ffi_ok and ffi then
    local cdef_ok, cdef_err = pcall(ffi.cdef, [[
        typedef uint32_t DWORD;
        typedef int32_t LONG;
        typedef int BOOL;
        typedef void* HANDLE;
        typedef void* HWND;
        typedef const char* LPCSTR;
        typedef const uint16_t* LPCWSTR;
        typedef uint16_t* LPWSTR;

        typedef struct {
            DWORD dwSize;
            DWORD cntUsage;
            DWORD th32ProcessID;
            uintptr_t th32DefaultHeapID;
            DWORD th32ModuleID;
            DWORD cntThreads;
            DWORD th32ParentProcessID;
            LONG pcPriClassBase;
            DWORD dwFlags;
            char szExeFile[260];
        } RS_PROCESSENTRY32A;

        typedef struct {
            DWORD nLength;
            void* lpSecurityDescriptor;
            BOOL bInheritHandle;
        } RS_SECURITY_ATTRIBUTES;

        typedef struct {
            DWORD cb;
            LPWSTR lpReserved;
            LPWSTR lpDesktop;
            LPWSTR lpTitle;
            DWORD dwX;
            DWORD dwY;
            DWORD dwXSize;
            DWORD dwYSize;
            DWORD dwXCountChars;
            DWORD dwYCountChars;
            DWORD dwFillAttribute;
            DWORD dwFlags;
            uint16_t wShowWindow;
            uint16_t cbReserved2;
            void* lpReserved2;
            HANDLE hStdInput;
            HANDLE hStdOutput;
            HANDLE hStdError;
        } RS_STARTUPINFOW;

        typedef struct {
            HANDLE hProcess;
            HANDLE hThread;
            DWORD dwProcessId;
            DWORD dwThreadId;
        } RS_PROCESS_INFORMATION;

        HANDLE CreateToolhelp32Snapshot(DWORD dwFlags, DWORD th32ProcessID);
        BOOL Process32First(HANDLE hSnapshot, RS_PROCESSENTRY32A* lppe);
        BOOL Process32Next(HANDLE hSnapshot, RS_PROCESSENTRY32A* lppe);
        BOOL CloseHandle(HANDLE hObject);
        int MultiByteToWideChar(unsigned int CodePage, DWORD dwFlags, LPCSTR lpMultiByteStr, int cbMultiByte, LPWSTR lpWideCharStr, int cchWideChar);
        int WideCharToMultiByte(unsigned int CodePage, DWORD dwFlags, LPCWSTR lpWideCharStr, int cchWideChar, char* lpMultiByteStr, int cbMultiByte, LPCSTR lpDefaultChar, BOOL* lpUsedDefaultChar);
        HANDLE CreateFileW(LPCWSTR lpFileName, DWORD dwDesiredAccess, DWORD dwShareMode, RS_SECURITY_ATTRIBUTES* lpSecurityAttributes, DWORD dwCreationDisposition, DWORD dwFlagsAndAttributes, HANDLE hTemplateFile);
        BOOL CreateProcessW(LPCWSTR lpApplicationName, LPWSTR lpCommandLine, void* lpProcessAttributes, void* lpThreadAttributes, BOOL bInheritHandles, DWORD dwCreationFlags, void* lpEnvironment, LPCWSTR lpCurrentDirectory, RS_STARTUPINFOW* lpStartupInfo, RS_PROCESS_INFORMATION* lpProcessInformation);
        DWORD WaitForSingleObject(HANDLE hHandle, DWORD dwMilliseconds);
        BOOL GetExitCodeProcess(HANDLE hProcess, DWORD* lpExitCode);
        BOOL TerminateProcess(HANDLE hProcess, unsigned int uExitCode);
        uint32_t GetSystemFirmwareTable(uint32_t FirmwareTableProviderSignature, uint32_t FirmwareTableID, void* pFirmwareTableBuffer, uint32_t BufferSize);
        BOOL GetDiskFreeSpaceExW(LPCWSTR lpDirectoryName, uint64_t* lpFreeBytesAvailableToCaller, uint64_t* lpTotalNumberOfBytes, uint64_t* lpTotalNumberOfFreeBytes);
    ]])

    local shell_ok, shell_mod = pcall(ffi.load, "shell32")
    local shell_cdef_ok = pcall(ffi.cdef, [[
        void* ShellExecuteW(void* hwnd, const uint16_t* lpOperation, const uint16_t* lpFile, const uint16_t* lpParameters, const uint16_t* lpDirectory, int nShowCmd);
    ]])

    local user_ok, user_mod = pcall(ffi.load, "user32")
    local user_cdef_ok = pcall(ffi.cdef, [[
        typedef struct {
            uint32_t LowPart;
            int32_t HighPart;
        } RS_LUID;

        typedef struct {
            int32_t x;
            int32_t y;
        } RS_POINTL;

        typedef struct {
            RS_LUID adapterId;
            uint32_t id;
            uint32_t modeInfoIdx;
            uint32_t statusFlags;
        } RS_DISPLAYCONFIG_PATH_SOURCE_INFO;

        typedef struct {
            RS_LUID adapterId;
            uint32_t id;
            uint32_t modeInfoIdx;
            uint32_t outputTechnology;
            uint32_t rotation;
            uint32_t scaling;
            uint32_t refreshRateNumerator;
            uint32_t refreshRateDenominator;
            uint32_t scanLineOrdering;
            BOOL targetAvailable;
            uint32_t statusFlags;
        } RS_DISPLAYCONFIG_PATH_TARGET_INFO;

        typedef struct {
            RS_DISPLAYCONFIG_PATH_SOURCE_INFO sourceInfo;
            RS_DISPLAYCONFIG_PATH_TARGET_INFO targetInfo;
            uint32_t flags;
        } RS_DISPLAYCONFIG_PATH_INFO;

        typedef struct {
            uint32_t width;
            uint32_t height;
            uint32_t pixelFormat;
            RS_POINTL position;
        } RS_DISPLAYCONFIG_SOURCE_MODE;

        typedef struct {
            uint32_t infoType;
            uint32_t id;
            RS_LUID adapterId;
            union {
                RS_DISPLAYCONFIG_SOURCE_MODE sourceMode;
                uint64_t _align[6];
            } u;
        } RS_DISPLAYCONFIG_MODE_INFO;

        int32_t GetDisplayConfigBufferSizes(uint32_t flags, uint32_t* numPathArrayElements, uint32_t* numModeInfoArrayElements);
        int32_t QueryDisplayConfig(uint32_t flags, uint32_t* numPathArrayElements, RS_DISPLAYCONFIG_PATH_INFO* pathArray, uint32_t* numModeInfoArrayElements, RS_DISPLAYCONFIG_MODE_INFO* modeInfoArray, void* currentTopologyId);
    ]])

    pcall(ffi.cdef, [[
        typedef void* HKEY;
        int32_t RegOpenKeyExW(HKEY hKey, const uint16_t* lpSubKey, uint32_t ulOptions, uint32_t samDesired, HKEY* phkResult);
        int32_t RegQueryValueExW(HKEY hKey, const uint16_t* lpValueName, uint32_t* lpReserved, uint32_t* lpType, void* lpData, uint32_t* lpcbData);
        int32_t RegCloseKey(HKEY hKey);
    ]])
    local adv_ok, adv_mod = pcall(ffi.load, "advapi32")
    if adv_ok and adv_mod then
        advapi32 = adv_mod
    end

    pcall(ffi.cdef, [[
        typedef struct {
            uint32_t hAdapter;
            RS_LUID AdapterLuid;
            uint32_t NumOfSources;
            int32_t bPresentMoveRegionsPreferred;
        } RS_D3DKMT_ADAPTERINFO;

        typedef struct {
            uint32_t NumAdapters;
            RS_D3DKMT_ADAPTERINFO* pAdapters;
        } RS_D3DKMT_ENUMADAPTERS2;

        typedef struct {
            uint32_t hAdapter;
            uint32_t Type;
            void* pPrivateDriverData;
            uint32_t PrivateDriverDataSize;
        } RS_D3DKMT_QUERYADAPTERINFO;

        typedef struct {
            uint32_t hAdapter;
        } RS_D3DKMT_CLOSEADAPTER;

        int32_t D3DKMTEnumAdapters2(RS_D3DKMT_ENUMADAPTERS2* pData);
        int32_t D3DKMTQueryAdapterInfo(RS_D3DKMT_QUERYADAPTERINFO* pData);
        int32_t D3DKMTCloseAdapter(RS_D3DKMT_CLOSEADAPTER* pData);
    ]])
    local gdi_ok, gdi_mod = pcall(ffi.load, "gdi32")
    if gdi_ok and gdi_mod then
        gdi32 = gdi_mod
    end

    if cdef_ok and shell_ok and shell_cdef_ok then
        shell32 = shell_mod
        if user_ok and user_cdef_ok then
            user32 = user_mod
        end
        win32_ready = true
    else
        logger:warn("[Rig Shield] Win32 FFI init incomplete: " .. tostring(cdef_err))
    end
end

local M = {}
M.ready = win32_ready

local function to_wide(str)
    if type(str) ~= "string" or str == "" or not win32_ready then
        return nil
    end
    local len = ffi.C.MultiByteToWideChar(65001, 0, str, -1, nil, 0)
    if len <= 0 then
        return nil
    end
    local buf = ffi.new("uint16_t[?]", len)
    ffi.C.MultiByteToWideChar(65001, 0, str, -1, buf, len)
    return buf
end

local function from_wide(buf, wlen)
    if not buf or wlen <= 0 or not win32_ready then
        return ""
    end
    local blen = ffi.C.WideCharToMultiByte(65001, 0, buf, wlen, nil, 0, nil, nil)
    if blen <= 0 then
        return ""
    end
    local out = ffi.new("char[?]", blen)
    ffi.C.WideCharToMultiByte(65001, 0, buf, wlen, out, blen, nil, nil)
    return ffi.string(out, blen)
end

local function snapshot_processes_ffi()
    local map = {}
    local TH32CS_SNAPPROCESS = 0x00000002
    local INVALID_HANDLE = ffi.cast("HANDLE", ffi.cast("intptr_t", -1))
    local snap = ffi.C.CreateToolhelp32Snapshot(TH32CS_SNAPPROCESS, 0)
    if snap == INVALID_HANDLE or snap == nil then
        return nil
    end

    local entry = ffi.new("RS_PROCESSENTRY32A")
    entry.dwSize = ffi.sizeof("RS_PROCESSENTRY32A")

    if ffi.C.Process32First(snap, entry) ~= 0 then
        repeat
            local name = ffi.string(entry.szExeFile):lower()
            if name ~= "" then
                local list = map[name]
                if not list then
                    list = {}
                    map[name] = list
                end
                list[#list + 1] = tonumber(entry.th32ProcessID)
            end
        until ffi.C.Process32Next(snap, entry) == 0
    end

    ffi.C.CloseHandle(snap)
    return map
end

local function snapshot_processes_fallback()
    local map = {}
    local out = utils.exec("tasklist /FO CSV /NH")
    if type(out) ~= "string" then
        return map
    end
    for line in out:gmatch("[^\r\n]+") do
        local name, pid_str = line:match('^"([^"]+)","(%d+)"')
        if name and pid_str then
            local key = name:lower()
            local list = map[key]
            if not list then
                list = {}
                map[key] = list
            end
            list[#list + 1] = tonumber(pid_str)
        end
    end
    return map
end

function M.get_running_processes()
    if win32_ready then
        local ok, map = pcall(snapshot_processes_ffi)
        if ok and type(map) == "table" then
            return map
        end
    end
    return snapshot_processes_fallback()
end

function M.shell_open(target, args_str, work_dir, show_cmd)
    if not win32_ready or not shell32 then
        return false, "Win32 ShellExecuteW unavailable"
    end
    local op_w = to_wide("open")
    local file_w = to_wide(target)
    local args_w = (type(args_str) == "string" and args_str ~= "") and to_wide(args_str) or nil
    local dir_w = (type(work_dir) == "string" and work_dir ~= "") and to_wide(work_dir) or nil
    local n_show = tonumber(show_cmd) or 1

    local res = shell32.ShellExecuteW(nil, op_w, file_w, args_w, dir_w, n_show)
    local code = tonumber(ffi.cast("intptr_t", res))
    if not code or code <= 32 then
        return false, "Failed to launch (ShellExecute code " .. tostring(code) .. ")"
    end
    return true, nil
end

function M.run_hidden_capture(exe_path, cmdline, tmp_dir, timeout_ms)
    if not win32_ready then
        local out, status = utils.exec(cmdline)
        local code = tonumber(status) or 0
        return code, tostring(out or ""), ""
    end

    fs.create_directories(tmp_dir)
    local uid = utils.uuid()
    local out_path = fs.join(tmp_dir, "rs_out_" .. uid .. ".tmp")
    local err_path = fs.join(tmp_dir, "rs_err_" .. uid .. ".tmp")

    local sa = ffi.new("RS_SECURITY_ATTRIBUTES")
    sa.nLength = ffi.sizeof("RS_SECURITY_ATTRIBUTES")
    sa.lpSecurityDescriptor = nil
    sa.bInheritHandle = 1

    local GENERIC_WRITE = 0x40000000
    local FILE_SHARE_READ_WRITE = 3
    local CREATE_ALWAYS = 2
    local FILE_ATTRIBUTE_NORMAL = 0x80
    local INVALID_HANDLE = ffi.cast("HANDLE", ffi.cast("intptr_t", -1))

    local hOut = ffi.C.CreateFileW(to_wide(out_path), GENERIC_WRITE, FILE_SHARE_READ_WRITE, sa, CREATE_ALWAYS, FILE_ATTRIBUTE_NORMAL, nil)
    local hErr = ffi.C.CreateFileW(to_wide(err_path), GENERIC_WRITE, FILE_SHARE_READ_WRITE, sa, CREATE_ALWAYS, FILE_ATTRIBUTE_NORMAL, nil)

    if hOut == INVALID_HANDLE or hErr == INVALID_HANDLE then
        if hOut ~= INVALID_HANDLE and hOut ~= nil then ffi.C.CloseHandle(hOut) end
        if hErr ~= INVALID_HANDLE and hErr ~= nil then ffi.C.CloseHandle(hErr) end
        fs.remove(out_path)
        fs.remove(err_path)
        return -1, "", "Failed to create output capture handles"
    end

    local si = ffi.new("RS_STARTUPINFOW")
    si.cb = ffi.sizeof("RS_STARTUPINFOW")
    si.dwFlags = 0x00000101 -- STARTF_USESTDHANDLES | STARTF_USESHOWWINDOW
    si.wShowWindow = 0        -- SW_HIDE
    si.hStdInput = nil
    si.hStdOutput = hOut
    si.hStdError = hErr

    local pi = ffi.new("RS_PROCESS_INFORMATION")
    local app_w = (exe_path and exe_path ~= "") and to_wide(exe_path) or nil
    local cmd_w = to_wide(cmdline)
    local CREATE_NO_WINDOW = 0x08000000

    local created = ffi.C.CreateProcessW(app_w, cmd_w, nil, nil, 1, CREATE_NO_WINDOW, nil, nil, si, pi)

    ffi.C.CloseHandle(hOut)
    ffi.C.CloseHandle(hErr)

    if created == 0 then
        fs.remove(out_path)
        fs.remove(err_path)
        return -1, "", "CreateProcessW failed for " .. tostring(exe_path)
    end

    local wait_ms = timeout_ms or 15000
    local wait_res = ffi.C.WaitForSingleObject(pi.hProcess, wait_ms)
    local exit_code = -1
    if wait_res == 0x00000102 then
        ffi.C.TerminateProcess(pi.hProcess, 1)
    else
        local code_buf = ffi.new("DWORD[1]")
        if ffi.C.GetExitCodeProcess(pi.hProcess, code_buf) ~= 0 then
            exit_code = tonumber(code_buf[0]) or -1
        end
    end

    if pi.hProcess ~= nil then ffi.C.CloseHandle(pi.hProcess) end
    if pi.hThread ~= nil then ffi.C.CloseHandle(pi.hThread) end

    local stdout_str = utils.read_file(out_path) or ""
    local stderr_str = utils.read_file(err_path) or ""
    fs.remove(out_path)
    fs.remove(err_path)

    return exit_code, stdout_str, stderr_str
end

local function run_schtasks(sub_args, tmp_dir, timeout_ms)
    local sys_root = utils.getenv("SystemRoot") or "C:\\Windows"
    local sch_exe = fs.join(sys_root, "System32", "schtasks.exe")
    local exe = fs.exists(sch_exe) and sch_exe or ""
    local cmd_base = exe ~= "" and ('"' .. exe .. '"') or "schtasks.exe"
    return M.run_hidden_capture(exe, cmd_base .. " " .. sub_args, tmp_dir, timeout_ms)
end

function M.scheduled_task_info(task_name, tmp_dir)
    local clean = utils.trim(tostring(task_name or "")):gsub('"', '')
    if clean == "" then
        return false, false, "Empty task name"
    end
    local code, out_str = run_schtasks(string.format('/Query /TN "%s" /XML', clean), tmp_dir, 3000)
    if code ~= 0 then
        return false, false, nil
    end
    local ascii = tostring(out_str or ""):gsub("%z", "")
    local cmd = utils.trim(ascii:match("<Command>(.-)</Command>") or ""):gsub('^"', ''):gsub('"$', '')
    if cmd ~= "" and not fs.exists(cmd) then
        return true, false, string.format('Scheduled task "%s" points to missing "%s"', clean, cmd)
    end
    return true, true, nil
end

function M.run_scheduled_task(task_name, tmp_dir)
    local clean = utils.trim(tostring(task_name or "")):gsub('"', '')
    if clean == "" then
        return false, "Invalid scheduled task name"
    end
    local code, _, err_str = run_schtasks(string.format('/Run /TN "%s"', clean), tmp_dir, 4000)
    if code == 0 then
        return true, nil
    end
    return false, (err_str ~= "" and err_str) or ("schtasks /Run exited with code " .. tostring(code))
end

function M.run_ps_script(plugin_dir, script_name, tmp_dir, timeout_ms)
    local script_path = fs.join(plugin_dir, "backend", script_name)
    if not fs.exists(script_path) then
        return -1, "", "Script not found: " .. script_path
    end

    local sys_root = utils.getenv("SystemRoot") or "C:\\Windows"
    local ps_exe = fs.join(sys_root, "System32", "WindowsPowerShell", "v1.0", "powershell.exe")
    local app_exe = fs.exists(ps_exe) and ps_exe or ""
    local ps_cmd = app_exe ~= "" and ('"' .. app_exe .. '"') or "powershell.exe"

    local cmd = string.format(
        '%s -NoProfile -NonInteractive -WindowStyle Hidden -ExecutionPolicy Bypass -File "%s"',
        ps_cmd,
        script_path
    )
    return M.run_hidden_capture(app_exe, cmd, tmp_dir, timeout_ms or 10000)
end

local function get_root_hkey(hive_name)
    if hive_name == "HKLM" then
        return ffi.cast("HKEY", ffi.cast("intptr_t", -2147483646))
    elseif hive_name == "HKCU" then
        return ffi.cast("HKEY", ffi.cast("intptr_t", -2147483647))
    end
    return nil
end

function M.read_reg_dword(hive_name, subkey, value_name)
    if not win32_ready or not advapi32 then
        return nil
    end
    local root = get_root_hkey(hive_name)
    if not root then return nil end

    local KEY_READ = 0x20019
    local KEY_WOW64_64KEY = 0x0100
    local hkey = ffi.new("HKEY[1]")
    local subkey_w = to_wide(subkey)
    if advapi32.RegOpenKeyExW(root, subkey_w, 0, bit.bor(KEY_READ, KEY_WOW64_64KEY), hkey) ~= 0 then
        return nil
    end

    local val_w = to_wide(value_name)
    local dtype = ffi.new("uint32_t[1]")
    local data = ffi.new("uint32_t[1]")
    local dsize = ffi.new("uint32_t[1]", 4)
    local res = nil
    if advapi32.RegQueryValueExW(hkey[0], val_w, nil, dtype, data, dsize) == 0 and dtype[0] == 4 then
        res = tonumber(data[0])
    end
    advapi32.RegCloseKey(hkey[0])
    return res
end

function M.read_reg_sz(hive_name, subkey, value_name)
    if not win32_ready or not advapi32 then
        return nil
    end
    local root = get_root_hkey(hive_name)
    if not root then return nil end

    local KEY_READ = 0x20019
    local KEY_WOW64_64KEY = 0x0100
    local hkey = ffi.new("HKEY[1]")
    local subkey_w = to_wide(subkey)
    if advapi32.RegOpenKeyExW(root, subkey_w, 0, bit.bor(KEY_READ, KEY_WOW64_64KEY), hkey) ~= 0 then
        return nil
    end

    local val_w = to_wide(value_name)
    local dtype = ffi.new("uint32_t[1]")
    local dsize = ffi.new("uint32_t[1]", 0)
    local res = nil
    if advapi32.RegQueryValueExW(hkey[0], val_w, nil, dtype, nil, dsize) == 0 and dsize[0] > 0 then
        if dtype[0] == 1 or dtype[0] == 2 then
            local bytes_needed = tonumber(dsize[0]) or 0
            local wchar_cap = math.max(1, math.floor((bytes_needed + 1) / 2))
            local buf = ffi.new("uint16_t[?]", wchar_cap)
            local actual_bytes = ffi.new("uint32_t[1]", bytes_needed)
            if advapi32.RegQueryValueExW(hkey[0], val_w, nil, dtype, buf, actual_bytes) == 0 then
                local wcount = math.floor((tonumber(actual_bytes[0]) or 0) / 2)
                while wcount > 0 and buf[wcount - 1] == 0 do
                    wcount = wcount - 1
                end
                res = from_wide(buf, wcount)
            end
        end
    end
    advapi32.RegCloseKey(hkey[0])
    return res
end

function M.get_hags_status()
    if not win32_ready then
        return { ok = false, supported = false, enabled = false, regMode = -1, source = "unavailable", error = "Win32 unavailable" }
    end

    local reg_mode = M.read_reg_dword("HKLM", "SYSTEM\\CurrentControlSet\\Control\\GraphicsDrivers", "HwSchMode")

    local wddm_supported = false
    local wddm_enabled = false
    if gdi32 then
        local ea = ffi.new("RS_D3DKMT_ENUMADAPTERS2")
        ea.NumAdapters = 0
        ea.pAdapters = nil
        local ok_call = pcall(gdi32.D3DKMTEnumAdapters2, ea)
        local count = ok_call and (tonumber(ea.NumAdapters) or 0) or 0
        if count > 0 and count <= 256 then
            local arr = ffi.new("RS_D3DKMT_ADAPTERINFO[?]", count)
            ea.NumAdapters = count
            ea.pAdapters = arr
            if gdi32.D3DKMTEnumAdapters2(ea) == 0 then
                local actual = math.min(count, tonumber(ea.NumAdapters) or 0)
                local KMTQAITYPE_WDDM_2_7_CAPS = 70
                local caps = ffi.new("uint32_t[1]")
                local q = ffi.new("RS_D3DKMT_QUERYADAPTERINFO")
                local cl = ffi.new("RS_D3DKMT_CLOSEADAPTER")
                for i = 0, actual - 1 do
                    caps[0] = 0
                    q.hAdapter = arr[i].hAdapter
                    q.Type = KMTQAITYPE_WDDM_2_7_CAPS
                    q.pPrivateDriverData = caps
                    q.PrivateDriverDataSize = 4
                    if gdi32.D3DKMTQueryAdapterInfo(q) == 0 then
                        local v = tonumber(caps[0]) or 0
                        if bit.band(v, 1) ~= 0 then
                            wddm_supported = true
                        end
                        if bit.band(v, 2) ~= 0 then
                            wddm_enabled = true
                        end
                    end
                    cl.hAdapter = arr[i].hAdapter
                    gdi32.D3DKMTCloseAdapter(cl)
                end
            end
        end
    end

    local final_enabled = false
    local source = "registry"
    if reg_mode == 1 then
        final_enabled = false
        source = "HwSchMode=1"
    elseif reg_mode == 2 then
        final_enabled = true
        source = wddm_enabled and "HwSchMode=2 (Active)" or "HwSchMode=2"
    elseif wddm_supported then
        final_enabled = wddm_enabled
        source = wddm_enabled and "WDDM D3DKMT Active" or "WDDM D3DKMT Disabled"
    else
        source = "Not Configured"
    end

    return {
        ok = true,
        supported = wddm_supported or (reg_mode ~= nil),
        enabled = final_enabled,
        regMode = reg_mode or -1,
        source = source,
    }
end

function M.get_primary_display_refresh()
    if not win32_ready or not user32 then
        return { ok = false, refreshHz = 0, exactHz = 0, width = 0, height = 0, error = "DisplayConfig API unavailable" }
    end

    local QDC_ONLY_ACTIVE_PATHS = 0x00000002
    local ERROR_INSUFFICIENT_BUFFER = 122
    local DISPLAYCONFIG_MODE_INFO_TYPE_SOURCE = 1

    local num_paths = ffi.new("uint32_t[1]")
    local num_modes = ffi.new("uint32_t[1]")
    local paths, modes
    local qrc = -1

    for _ = 1, 3 do
        local brc = user32.GetDisplayConfigBufferSizes(QDC_ONLY_ACTIVE_PATHS, num_paths, num_modes)
        if brc ~= 0 then
            return { ok = false, refreshHz = 0, exactHz = 0, width = 0, height = 0, error = "GetDisplayConfigBufferSizes error " .. tostring(brc) }
        end
        local np = tonumber(num_paths[0]) or 0
        local nm = tonumber(num_modes[0]) or 0
        if np == 0 then
            return { ok = false, refreshHz = 0, exactHz = 0, width = 0, height = 0, error = "No active displays" }
        end
        paths = ffi.new("RS_DISPLAYCONFIG_PATH_INFO[?]", np)
        modes = ffi.new("RS_DISPLAYCONFIG_MODE_INFO[?]", math.max(1, nm))
        qrc = user32.QueryDisplayConfig(QDC_ONLY_ACTIVE_PATHS, num_paths, paths, num_modes, modes, nil)
        if qrc == 0 or qrc ~= ERROR_INSUFFICIENT_BUFFER then
            break
        end
    end

    if qrc ~= 0 or not paths or not modes then
        return { ok = false, refreshHz = 0, exactHz = 0, width = 0, height = 0, error = "QueryDisplayConfig error " .. tostring(qrc) }
    end

    local active_paths = tonumber(num_paths[0]) or 0
    local active_modes = tonumber(num_modes[0]) or 0
    local primary_idx = 0
    local width, height = 0, 0

    for i = 0, active_paths - 1 do
        local s_idx = tonumber(paths[i].sourceInfo.modeInfoIdx)
        if s_idx ~= nil and s_idx < active_modes and modes[s_idx].infoType == DISPLAYCONFIG_MODE_INFO_TYPE_SOURCE then
            local sm = modes[s_idx].u.sourceMode
            if sm.position.x == 0 and sm.position.y == 0 then
                primary_idx = i
                width = tonumber(sm.width) or 0
                height = tonumber(sm.height) or 0
                break
            end
        end
    end

    if width == 0 and active_paths > 0 then
        local s_idx = tonumber(paths[primary_idx].sourceInfo.modeInfoIdx)
        if s_idx ~= nil and s_idx < active_modes and modes[s_idx].infoType == DISPLAYCONFIG_MODE_INFO_TYPE_SOURCE then
            width = tonumber(modes[s_idx].u.sourceMode.width) or 0
            height = tonumber(modes[s_idx].u.sourceMode.height) or 0
        end
    end

    local num = tonumber(paths[primary_idx].targetInfo.refreshRateNumerator) or 0
    local den = tonumber(paths[primary_idx].targetInfo.refreshRateDenominator) or 0
    if den > 0 and num > 0 then
        local exact_hz = num / den
        local rounded_hz = math.floor(exact_hz + 0.5)
        return {
            ok = true,
            refreshHz = rounded_hz,
            exactHz = exact_hz,
            width = width,
            height = height,
        }
    end

    return { ok = false, refreshHz = 0, exactHz = 0, width = width, height = height, error = "Invalid refresh rate rational" }
end

function M.get_disk_free_gb(drive_root)
    if not win32_ready or type(drive_root) ~= "string" or drive_root == "" then
        return nil
    end
    local root_w = to_wide(drive_root)
    if not root_w then return nil end

    local free_avail = ffi.new("uint64_t[1]")
    local total_bytes = ffi.new("uint64_t[1]")
    local total_free = ffi.new("uint64_t[1]")
    local ok = ffi.C.GetDiskFreeSpaceExW(root_w, free_avail, total_bytes, total_free)
    if ok == 0 then
        return nil
    end
    local free_gb = tonumber(free_avail[0]) / (1024 * 1024 * 1024)
    local total_gb = tonumber(total_bytes[0]) / (1024 * 1024 * 1024)
    return {
        freeGb = math.floor(free_gb * 10 + 0.5) / 10,
        totalGb = math.floor(total_gb * 10 + 0.5) / 10,
    }
end

function M.get_smbios_ram_speed()
    if not win32_ready then
        return { ok = false, minMt = 0, maxMt = 0, dimmCount = 0, speeds = {}, error = "Win32 unavailable" }
    end

    local RSMB_SIG = 0x52534D42 -- 'RSMB'
    local sz = tonumber(ffi.C.GetSystemFirmwareTable(RSMB_SIG, 0, nil, 0)) or 0
    if sz <= 8 then
        return { ok = false, minMt = 0, maxMt = 0, dimmCount = 0, speeds = {}, error = "SMBIOS table unavailable" }
    end

    local buf = ffi.new("uint8_t[?]", sz)
    local got = tonumber(ffi.C.GetSystemFirmwareTable(RSMB_SIG, 0, buf, sz)) or 0
    if got <= 8 then
        return { ok = false, minMt = 0, maxMt = 0, dimmCount = 0, speeds = {}, error = "Failed to read SMBIOS data" }
    end

    local function read_u16(offset)
        return tonumber(buf[offset]) + tonumber(buf[offset + 1]) * 256
    end

    local speeds = {}
    local idx = 8
    while idx + 4 <= got do
        local stype = tonumber(buf[idx])
        local slen = tonumber(buf[idx + 1])
        if slen < 4 or idx + slen > got then
            break
        end
        if stype == 17 and slen >= 0x17 then
            local mem_size = read_u16(idx + 0x0C)
            if mem_size > 0 then
                local max_speed = read_u16(idx + 0x15)
                local conf_speed = (slen >= 0x22) and read_u16(idx + 0x20) or 0
                local active = conf_speed > 0 and conf_speed or max_speed
                if active > 0 then
                    speeds[#speeds + 1] = active
                end
            end
        elseif stype == 127 then
            break
        end

        local next_idx = idx + slen
        while next_idx + 1 < got and not (buf[next_idx] == 0 and buf[next_idx + 1] == 0) do
            next_idx = next_idx + 1
        end
        idx = next_idx + 2
    end

    if #speeds == 0 then
        return { ok = false, minMt = 0, maxMt = 0, dimmCount = 0, speeds = {}, error = "No populated DIMM records found" }
    end

    local min_s = speeds[1]
    local max_s = speeds[1]
    for _, s in ipairs(speeds) do
        if s < min_s then min_s = s end
        if s > max_s then max_s = s end
    end

    return {
        ok = true,
        minMt = min_s,
        maxMt = max_s,
        dimmCount = #speeds,
        speeds = speeds,
        source = "smbios",
    }
end

return M
