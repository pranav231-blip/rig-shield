local fs = require("fs")
local json = require("json")
local logger = require("logger")
local millennium = require("millennium")
local utils = require("utils")
local win32 = require("win32")

local GUARD_IDS = {
    "ddr5_xmp",
    "afterburner_rtss",
    "rebar",
    "hags",
    "display_refresh_vrr",
    "game_mode_windowed",
    "nvidia_driver_pcie",
    "power_plan",
    "drive_space",
}

local POWER_SAVER_GUID = "a1841308-3541-4fab-bc81-f71556f20b4a"

local cached_ext_probe = nil
local last_autostart_attempt_ts = 0
local cached_tool_paths = {}

local function get_plugin_dir()
    local backend_path = utils.get_backend_path and utils.get_backend_path() or nil
    if type(backend_path) == "string" and backend_path ~= "" then
        local trimmed = backend_path:gsub("[/\\]+$", "")
        if trimmed:lower():match("%.lua$") then
            trimmed = fs.parent_path(trimmed)
        end
        if fs.filename(trimmed):lower() == "backend" then
            return fs.parent_path(trimmed)
        end
        return trimmed
    end
    local install_dir = millennium.get_install_path and millennium.get_install_path() or ""
    return fs.join(install_dir, "plugins", "rig-shield")
end

local function get_data_dir()
    return fs.join(get_plugin_dir(), "data")
end

local function get_tmp_dir()
    return fs.join(get_data_dir(), "tmp")
end

local function get_config_path()
    return fs.join(get_data_dir(), "config.json")
end

local function decode_args(payload)
    if type(payload) == "table" then
        return payload
    end
    if type(payload) ~= "string" or payload == "" then
        return {}
    end
    local ok, decoded = pcall(json.decode, payload)
    if ok and type(decoded) == "table" then
        return decoded
    end
    return {}
end

local function clamp_int(val, min_v, max_v, fallback)
    local n = tonumber(val)
    if not n then
        return fallback
    end
    n = math.floor(n + 0.5)
    if n < min_v then return min_v end
    if n > max_v then return max_v end
    return n
end

local function ensure_config_defaults(cfg)
    if type(cfg) ~= "table" then
        cfg = {}
    end
    cfg.version = 1
    cfg.targetMt = clamp_int(cfg.targetMt, 1600, 16000, 7200)
    cfg.minDriveFreeGb = clamp_int(cfg.minDriveFreeGb, 1, 5000, 30)
    cfg.autoStartAfterburnerRtss = cfg.autoStartAfterburnerRtss == true

    if type(cfg.guards) ~= "table" then
        cfg.guards = {}
    end
    for _, id in ipairs(GUARD_IDS) do
        local g = cfg.guards[id]
        if type(g) ~= "table" then
            cfg.guards[id] = { enabled = true }
        else
            g.enabled = g.enabled ~= false
        end
    end
    return cfg
end

local function load_config()
    local path = get_config_path()
    local cfg = {}
    if fs.exists(path) then
        local raw = utils.read_file(path)
        if raw and raw ~= "" then
            local ok, decoded = pcall(json.decode, raw)
            if ok and type(decoded) == "table" then
                cfg = decoded
            else
                logger:error("[Rig Shield] Failed to parse data/config.json")
            end
        end
    end
    return ensure_config_defaults(cfg)
end

local function save_config(cfg)
    ensure_config_defaults(cfg)
    local dir = get_data_dir()
    fs.create_directories(dir)
    local path = get_config_path()
    local tmp = path .. ".tmp"
    local encoded = json.encode(cfg)
    local ok, err = utils.write_file(tmp, encoded)
    if not ok then
        logger:error("[Rig Shield] Failed to write config.json.tmp: " .. tostring(err))
        return false, tostring(err)
    end
    if fs.exists(path) then
        fs.remove(path)
    end
    local renamed, rerr = fs.rename(tmp, path)
    if not renamed then
        logger:error("[Rig Shield] Failed to rename config.json.tmp: " .. tostring(rerr))
        return false, tostring(rerr)
    end
    return true, nil
end

local function resolve_monitoring_tool_paths(needed_procs)
    local resolved = {}
    local prog86 = utils.getenv("ProgramFiles(x86)") or "C:\\Program Files (x86)"
    local prog64 = utils.getenv("ProgramFiles") or "C:\\Program Files"

    local candidates_by_proc = {
        ["msiafterburner.exe"] = {
            fs.join(prog86, "MSI Afterburner", "MSIAfterburner.exe"),
            "C:\\Program Files (x86)\\MSI Afterburner\\MSIAfterburner.exe",
            fs.join(prog64, "MSI Afterburner", "MSIAfterburner.exe"),
            "C:\\Program Files\\MSI Afterburner\\MSIAfterburner.exe",
        },
        ["rtss.exe"] = {
            fs.join(prog86, "RivaTuner Statistics Server", "RTSS.exe"),
            "C:\\Program Files (x86)\\RivaTuner Statistics Server\\RTSS.exe",
            fs.join(prog64, "RivaTuner Statistics Server", "RTSS.exe"),
            "C:\\Program Files\\RivaTuner Statistics Server\\RTSS.exe",
        },
    }

    for proc, wanted in pairs(needed_procs) do
        if wanted then
            local cached = cached_tool_paths[proc]
            if type(cached) == "string" and cached ~= "" and fs.exists(cached) then
                resolved[proc] = cached
            else
                for _, cand in ipairs(candidates_by_proc[proc] or {}) do
                    if cand ~= "" and fs.exists(cand) then
                        resolved[proc] = cand
                        cached_tool_paths[proc] = cand
                        break
                    end
                end
            end
        end
    end

    local need_ps = false
    for proc, wanted in pairs(needed_procs) do
        if wanted and not resolved[proc] then
            need_ps = true
            break
        end
    end

    if need_ps then
        local _, raw_ps = win32.run_ps_script(get_plugin_dir(), "detect_tools.ps1", get_tmp_dir(), 8000)
        local trimmed = utils.trim(tostring(raw_ps or ""))
        if trimmed ~= "" then
            local ok_dec, decoded = pcall(json.decode, trimmed)
            if ok_dec and type(decoded) == "table" then
                local map_key_to_proc = {
                    msiafterburner = "msiafterburner.exe",
                    rtss = "rtss.exe",
                }
                for key, proc in pairs(map_key_to_proc) do
                    local entry = decoded[key]
                    if needed_procs[proc] and not resolved[proc] and type(entry) == "table"
                        and type(entry.exe) == "string" and entry.exe ~= "" and fs.exists(entry.exe) then
                        resolved[proc] = entry.exe
                        cached_tool_paths[proc] = entry.exe
                    end
                end
            end
        end
    end

    return resolved
end

local function ensure_afterburner_rtss_running(proc_map)
    local missing = {}
    local any_missing = false
    for _, proc in ipairs({ "msiafterburner.exe", "rtss.exe" }) do
        local pids = proc_map[proc]
        if not (pids and #pids > 0) then
            missing[proc] = true
            any_missing = true
        end
    end

    if not any_missing then
        return proc_map, {}, {}
    end

    local tmp_dir = get_tmp_dir()
    local paths_cache = nil
    local launched = {}
    local errors = {}
    local task_names = {
        ["msiafterburner.exe"] = "PreFlight_MSIAfterburner",
        ["rtss.exe"] = "PreFlight_RTSS",
    }

    local function launch_proc(proc)
        local tn = task_names[proc]
        if tn then
            local task_exists, task_cmd_ok = win32.scheduled_task_info(tn, tmp_dir)
            if task_exists and task_cmd_ok then
                local ran_ok = win32.run_scheduled_task(tn, tmp_dir)
                if ran_ok then
                    launched[#launched + 1] = proc
                    return true
                end
            end
        end

        if not paths_cache then
            paths_cache = resolve_monitoring_tool_paths(missing)
        end
        local exe_path = paths_cache[proc]
        if exe_path and exe_path ~= "" then
            local work_dir = fs.parent_path(exe_path) or ""
            local ok_open, err = win32.shell_open(exe_path, "", work_dir, 7) -- SW_SHOWMINNOACTIVE
            if ok_open then
                launched[#launched + 1] = proc
                return true
            end
            errors[proc] = err or ("Failed to launch " .. proc)
        else
            errors[proc] = "Executable not found"
        end
        return false
    end

    if missing["msiafterburner.exe"] then
        if launch_proc("msiafterburner.exe") then
            utils.sleep(500)
            proc_map = win32.get_running_processes()
            local rtss_pids = proc_map["rtss.exe"]
            if rtss_pids and #rtss_pids > 0 then
                missing["rtss.exe"] = nil
            end
        end
    end

    if missing["rtss.exe"] then
        if launch_proc("rtss.exe") then
            utils.sleep(250)
            proc_map = win32.get_running_processes()
        end
    end

    return proc_map, launched, errors
end

local function read_directx_global_setting(setting_name)
    local subkey = "Software\\Microsoft\\DirectX\\UserGpuPreferences"
    local direct_dw = win32.read_reg_dword("HKCU", subkey, setting_name)
    if direct_dw ~= nil then
        return tostring(direct_dw)
    end
    local direct_sz = win32.read_reg_sz("HKCU", subkey, setting_name)
    if type(direct_sz) == "string" and direct_sz ~= "" then
        return utils.trim(direct_sz)
    end

    local global_str = win32.read_reg_sz("HKCU", subkey, "DirectXUserGlobalSettings")
    if type(global_str) == "string" and global_str ~= "" then
        local target_lower = setting_name:lower()
        for pair in global_str:gmatch("[^;]+") do
            local k, v = pair:match("^%s*([^=]+)%s*=%s*(.-)%s*$")
            if k and v and k:lower() == target_lower then
                return v
            end
        end
    end
    return nil
end

local function run_external_probe()
    local code, out_str, err_str = win32.run_ps_script(get_plugin_dir(), "rig_scan.ps1", get_tmp_dir(), 10000)
    local trimmed = utils.trim(tostring(out_str or ""))
    if trimmed ~= "" then
        local ok_dec, decoded = pcall(json.decode, trimmed)
        if ok_dec and type(decoded) == "table" then
            cached_ext_probe = decoded
            return decoded
        end
    end
    logger:warn("[Rig Shield] External probe returned code=" .. tostring(code) .. " err=" .. tostring(err_str))
    return cached_ext_probe or {}
end

local function evaluate_all_guards(cfg, ext_probe, proc_map, launch_notes)
    local guards = {}
    local total_enabled = 0
    local passing_count = 0
    local failing_count = 0

    local function push_guard(id, name, raw_passed, warn_only, status_text, detail, meta)
        local enabled = cfg.guards[id] and cfg.guards[id].enabled ~= false
        local severity
        local passed
        if not enabled then
            severity = "disabled"
            passed = true
        else
            total_enabled = total_enabled + 1
            passed = raw_passed == true
            if passed then
                passing_count = passing_count + 1
                severity = "ok"
            else
                failing_count = failing_count + 1
                severity = warn_only and "warn" or "alert"
            end
        end

        guards[#guards + 1] = {
            id = id,
            name = name,
            enabled = enabled,
            passed = passed,
            severity = severity,
            statusText = status_text,
            detail = detail,
            meta = meta or {},
        }
    end

    -- 1. DDR5 XMP Speed Guard
    do
        local ram = type(ext_probe.ram) == "table" and ext_probe.ram or nil
        if not (ram and ram.ok and tonumber(ram.minMt) and tonumber(ram.minMt) > 0) then
            local smbios = win32.get_smbios_ram_speed()
            if smbios.ok then
                ram = smbios
            end
        end
        local target_mt = cfg.targetMt
        if ram and ram.ok and tonumber(ram.minMt) and tonumber(ram.minMt) > 0 then
            local min_mt = tonumber(ram.minMt)
            local dimms = tonumber(ram.dimmCount) or 0
            local src = tostring(ram.source or "cim"):upper()
            local ok = min_mt >= target_mt
            local status_txt = string.format("%d MT/s", min_mt)
            local detail_txt = ok
                and string.format("%d DIMM%s · Target %d MT/s (%s)", dimms, dimms == 1 and "" or "s", target_mt, src)
                or string.format("Below %d MT/s target · Check XMP/EXPO (%s)", target_mt, src)
            push_guard("ddr5_xmp", "DDR5 XMP Speed Guard", ok, false, status_txt, detail_txt, {
                currentMt = min_mt,
                targetMt = target_mt,
                dimmCount = dimms,
            })
        else
            push_guard("ddr5_xmp", "DDR5 XMP Speed Guard", false, true, "Unavailable",
                "Could not read Win32_PhysicalMemory ConfiguredClockSpeed", {
                    currentMt = 0,
                    targetMt = target_mt,
                })
        end
    end

    -- 2. Afterburner Undervolt & RTSS
    do
        local ab_on = proc_map["msiafterburner.exe"] ~= nil and #proc_map["msiafterburner.exe"] > 0
        local rtss_on = proc_map["rtss.exe"] ~= nil and #proc_map["rtss.exe"] > 0
        local both_on = ab_on and rtss_on
        local status_txt
        if both_on then
            status_txt = "Both Active"
        elseif ab_on then
            status_txt = "RTSS Offline"
        elseif rtss_on then
            status_txt = "Afterburner Offline"
        else
            status_txt = "Offline"
        end
        local detail_txt = string.format("MSIAfterburner: %s · RTSS: %s", ab_on and "ON" or "OFF", rtss_on and "ON" or "OFF")
        if type(launch_notes) == "string" and launch_notes ~= "" and not both_on then
            detail_txt = detail_txt .. " · " .. launch_notes
        end
        push_guard("afterburner_rtss", "Afterburner & RTSS", both_on, ab_on or rtss_on, status_txt, detail_txt, {
            afterburnerRunning = ab_on,
            rtssRunning = rtss_on,
            autoStart = cfg.autoStartAfterburnerRtss,
        })
    end

    -- 3. Resizable BAR (ReBAR)
    do
        local rebar = type(ext_probe.rebar) == "table" and ext_probe.rebar or {}
        local bar1 = tonumber(rebar.bar1MiB) or 0
        if rebar.ok and bar1 > 0 then
            local ok = bar1 > 256
            local src = tostring(rebar.source or "nvidia-smi")
            local status_txt = ok
                and string.format("Active (%d MiB)", bar1)
                or string.format("Disabled (%d MiB)", bar1)
            local detail_txt = ok
                and string.format("BAR1 Aperture > 256 MB (%s)", src)
                or string.format("BAR1 <= 256 MB · Enable ReBAR in BIOS (%s)", src)
            push_guard("rebar", "Resizable BAR (ReBAR)", ok, false, status_txt, detail_txt, {
                bar1MiB = bar1,
                source = src,
            })
        else
            push_guard("rebar", "Resizable BAR (ReBAR)", false, true, "Unavailable",
                tostring(rebar.error or "Could not query GPU BAR1 memory aperture"), {
                    bar1MiB = 0,
                })
        end
    end

    -- 4. Hardware-Accelerated GPU Scheduling (HAGS)
    do
        local hags = win32.get_hags_status()
        if hags.ok then
            local ok = hags.enabled == true
            local mode_str = (hags.regMode ~= nil and hags.regMode >= 0) and tostring(hags.regMode) or "Unset"
            local status_txt = ok and ("Active (Mode " .. mode_str .. ")") or ("Disabled (Mode " .. mode_str .. ")")
            local detail_txt = "GraphicsDrivers\\HwSchMode · " .. tostring(hags.source or "")
            push_guard("hags", "Hardware GPU Scheduling", ok, false, status_txt, detail_txt, {
                regMode = hags.regMode,
            })
        else
            push_guard("hags", "Hardware GPU Scheduling", false, true, "Unavailable",
                tostring(hags.error or "Could not query HwSchMode"), {})
        end
    end

    -- 5. Primary Display Refresh Rate & VRR
    do
        local disp = win32.get_primary_display_refresh()
        local vrr_val = read_directx_global_setting("VRROptimizeEnable")
        local vrr_label = vrr_val == "1" and "VRR ON" or (vrr_val == "0" and "VRR OFF" or "VRR Default")
        local vrr_ok = vrr_val ~= "0"

        if disp.ok and disp.refreshHz > 0 then
            local hz_ok = disp.refreshHz > 60
            local ok = hz_ok and vrr_ok
            local status_txt
            if not hz_ok then
                status_txt = string.format("%d Hz (<= 60 Hz)", disp.refreshHz)
            elseif not vrr_ok then
                status_txt = string.format("%d Hz · VRR OFF", disp.refreshHz)
            else
                status_txt = string.format("%d Hz · %s", disp.refreshHz, vrr_label)
            end
            local res_part = (disp.width > 0 and disp.height > 0)
                and string.format("%dx%d @ %.2f Hz", disp.width, disp.height, disp.exactHz or disp.refreshHz)
                or string.format("%.2f Hz", disp.exactHz or disp.refreshHz)
            local detail_txt = string.format("%s · VRROptimizeEnable=%s", res_part, vrr_val or "Unset")
            push_guard("display_refresh_vrr", "Primary Display & VRR", ok, hz_ok and not vrr_ok, status_txt, detail_txt, {
                refreshHz = disp.refreshHz,
                width = disp.width,
                height = disp.height,
                vrrOptimizeEnable = vrr_val or "",
            })
        else
            push_guard("display_refresh_vrr", "Primary Display & VRR", false, true, "Unavailable",
                tostring(disp.error or "Could not query primary display refresh rate"), {})
        end
    end

    -- 6. Game Mode & Windowed Optimizations
    do
        local gm = win32.read_reg_dword("HKCU", "Software\\Microsoft\\GameBar", "AutoGameModeEnabled")
        local sw = read_directx_global_setting("SwapEffectUpgradeEnable")
        local gm_ok = gm ~= 0
        local sw_ok = sw ~= "0"
        local ok = gm_ok and sw_ok

        local gm_txt = gm == 1 and "ON" or (gm == 0 and "OFF" or "Default (ON)")
        local sw_txt = sw == "1" and "ON" or (sw == "0" and "OFF" or "Default")

        local status_txt = ok
            and string.format("Game Mode %s · WinOpt %s", gm == 0 and "OFF" or "ON", sw == "0" and "OFF" or "ON")
            or string.format("Game Mode %s · WinOpt %s", gm_txt, sw_txt)
        local detail_txt = string.format("AutoGameMode=%s · SwapEffectUpgrade=%s", gm ~= nil and tostring(gm) or "Unset", sw or "Unset")
        push_guard("game_mode_windowed", "Game Mode & Windowed Opt.", ok, true, status_txt, detail_txt, {
            autoGameMode = gm ~= nil and gm or -1,
            swapEffectUpgrade = sw or "",
        })
    end

    -- 7. NVIDIA Driver & PCIe Link Guard
    do
        local nv = type(ext_probe.nvDriver) == "table" and ext_probe.nvDriver or {}
        if nv.ok and type(nv.driverVersion) == "string" and nv.driverVersion ~= "" then
            local cur = tonumber(nv.pcieCurrent) or 0
            local max = tonumber(nv.pcieMax) or 0
            local pcie_ok = (cur > 0 and max > 0 and cur >= max)
            local status_txt = pcie_ok
                and string.format("v%s · PCIe Gen %d/%d", nv.driverVersion, cur, max)
                or string.format("v%s · Gen %d/%d (Low)", nv.driverVersion, cur, max)
            local detail_txt = pcie_ok
                and string.format("Driver %s · Link Gen %d (Max Gen %d)", nv.driverVersion, cur, max)
                or string.format("Driver %s · Running Gen %d of Max Gen %d", nv.driverVersion, cur, max)
            push_guard("nvidia_driver_pcie", "NVIDIA Driver & PCIe Link", pcie_ok, true, status_txt, detail_txt, {
                driverVersion = nv.driverVersion,
                pcieCurrent = cur,
                pcieMax = max,
            })
        else
            push_guard("nvidia_driver_pcie", "NVIDIA Driver & PCIe Link", false, true, "Unavailable",
                tostring(nv.error or "nvidia-smi query failed"), {})
        end
    end

    -- 8. Windows Power Plan Guard
    do
        local pp = type(ext_probe.powerPlan) == "table" and ext_probe.powerPlan or {}
        if pp.ok then
            local guid = tostring(pp.guid or ""):lower()
            local pname = tostring(pp.name or "")
            local is_saver = (guid == POWER_SAVER_GUID) or (pname:lower():find("power saver", 1, true) ~= nil)
            local ok = not is_saver
            local status_txt = pname ~= "" and pname or (ok and "Active" or "Power Saver")
            if is_saver then
                status_txt = status_txt .. " (Throttled)"
            end
            local detail_txt = guid ~= "" and ("Scheme GUID: " .. guid) or tostring(pp.raw or "")
            push_guard("power_plan", "Windows Power Plan", ok, false, status_txt, detail_txt, {
                guid = guid,
                planName = pname,
            })
        else
            push_guard("power_plan", "Windows Power Plan", false, true, "Unavailable",
                tostring(pp.error or "powercfg /getactivescheme failed"), {})
        end
    end

    -- 9. Game & Vault Drive Free Space
    do
        local min_gb = cfg.minDriveFreeGb
        local c_info = win32.get_disk_free_gb("C:\\")
        local x_info = win32.get_disk_free_gb("X:\\")

        local parts = {}
        local ok = false
        if c_info then
            parts[#parts + 1] = string.format("C: %.1f GB", c_info.freeGb)
            ok = c_info.freeGb >= min_gb
        else
            parts[#parts + 1] = "C: N/A"
        end
        if x_info then
            parts[#parts + 1] = string.format("X: %.1f GB", x_info.freeGb)
            if x_info.freeGb < min_gb then
                ok = false
            end
        else
            parts[#parts + 1] = "X: N/A"
        end

        local status_txt = table.concat(parts, " · ")
        local detail_txt = ok
            and string.format("Threshold >= %d GB free on C: & X:", min_gb)
            or string.format("Drive below %d GB threshold!", min_gb)
        push_guard("drive_space", "Game & Vault Drive Space", ok, false, status_txt, detail_txt, {
            cFreeGb = c_info and c_info.freeGb or -1,
            xFreeGb = x_info and x_info.freeGb or -1,
            minDriveFreeGb = min_gb,
        })
    end

    local overall_status = "ok"
    if failing_count > 0 then
        local has_alert = false
        for _, g in ipairs(guards) do
            if g.enabled and not g.passed and g.severity == "alert" then
                has_alert = true
                break
            end
        end
        overall_status = has_alert and "alert" or "warn"
    end

    return {
        ok = true,
        scannedAt = os.date("!%Y-%m-%dT%H:%M:%SZ"),
        config = cfg,
        guards = guards,
        summary = {
            totalEnabled = total_enabled,
            passingCount = passing_count,
            failingCount = failing_count,
            status = overall_status,
        },
    }
end

function RunRigShieldScan(payload)
    local args = decode_args(payload)
    local cfg = load_config()
    local proc_map = win32.get_running_processes()
    local launch_notes = ""

    if cfg.autoStartAfterburnerRtss and cfg.guards.afterburner_rtss.enabled then
        local ab_on = proc_map["msiafterburner.exe"] ~= nil and #proc_map["msiafterburner.exe"] > 0
        local rtss_on = proc_map["rtss.exe"] ~= nil and #proc_map["rtss.exe"] > 0
        local now = os.time()
        if (not ab_on or not rtss_on) and (args.forceLaunchTools == true or (now - last_autostart_attempt_ts) >= 10) then
            last_autostart_attempt_ts = now
            local next_map, _, errs = ensure_afterburner_rtss_running(proc_map)
            proc_map = next_map
            if errs["msiafterburner.exe"] or errs["rtss.exe"] then
                launch_notes = tostring(errs["msiafterburner.exe"] or errs["rtss.exe"])
            end
        end
    end

    local ext_probe = run_external_probe()
    local result = evaluate_all_guards(cfg, ext_probe, proc_map, launch_notes)
    return json.encode(result)
end

function SaveRigShieldConfig(payload)
    local args = decode_args(payload)
    local cfg = load_config()
    local prev_autostart = cfg.autoStartAfterburnerRtss == true

    if args.targetMt ~= nil then
        cfg.targetMt = clamp_int(args.targetMt, 1600, 16000, cfg.targetMt)
    end
    if args.minDriveFreeGb ~= nil then
        cfg.minDriveFreeGb = clamp_int(args.minDriveFreeGb, 1, 5000, cfg.minDriveFreeGb)
    end
    if type(args.autoStartAfterburnerRtss) == "boolean" then
        cfg.autoStartAfterburnerRtss = args.autoStartAfterburnerRtss
    end
    if type(args.guards) == "table" then
        for _, id in ipairs(GUARD_IDS) do
            local patch = args.guards[id]
            if type(patch) == "table" and type(patch.enabled) == "boolean" then
                cfg.guards[id].enabled = patch.enabled
            end
        end
    end

    local saved, save_err = save_config(cfg)
    if not saved then
        return json.encode({ ok = false, error = save_err or "Failed to save config.json" })
    end

    local proc_map = win32.get_running_processes()
    local launch_notes = ""
    if cfg.autoStartAfterburnerRtss and (not prev_autostart or args.triggerAutoStart == true) then
        last_autostart_attempt_ts = os.time()
        local next_map, _, errs = ensure_afterburner_rtss_running(proc_map)
        proc_map = next_map
        if errs["msiafterburner.exe"] or errs["rtss.exe"] then
            launch_notes = tostring(errs["msiafterburner.exe"] or errs["rtss.exe"])
        end
    end

    local ext_probe = cached_ext_probe or run_external_probe()
    local result = evaluate_all_guards(cfg, ext_probe, proc_map, launch_notes)
    return json.encode(result)
end

local function on_load()
    millennium.ready()
    local cfg = load_config()
    if cfg.autoStartAfterburnerRtss and cfg.guards.afterburner_rtss.enabled then
        local proc_map = win32.get_running_processes()
        local ab_on = proc_map["msiafterburner.exe"] ~= nil and #proc_map["msiafterburner.exe"] > 0
        local rtss_on = proc_map["rtss.exe"] ~= nil and #proc_map["rtss.exe"] > 0
        if not ab_on or not rtss_on then
            last_autostart_attempt_ts = os.time()
            ensure_afterburner_rtss_running(proc_map)
        end
    end
    logger:info("[Rig Shield] LuaJIT backend loaded (win32=" .. tostring(win32.ready) .. ")")
end

local function on_unload()
    logger:info("[Rig Shield] LuaJIT backend unloaded")
end

local function on_frontend_loaded()
    logger:info("[Rig Shield] Frontend loaded")
end

return {
    on_load = on_load,
    on_unload = on_unload,
    on_frontend_loaded = on_frontend_loaded,
}
