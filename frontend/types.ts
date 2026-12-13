import { callable } from '@steambrew/client';

export type RigGuardId =
    | 'ddr5_xmp'
    | 'afterburner_rtss'
    | 'rebar'
    | 'hags'
    | 'display_refresh_vrr'
    | 'game_mode_windowed'
    | 'nvidia_driver_pcie'
    | 'power_plan'
    | 'drive_space';

export type RigGuardSeverity = 'ok' | 'warn' | 'alert' | 'disabled';

export interface RigGuardConfigEntry {
    enabled: boolean;
}

export interface RigShieldConfig {
    version: number;
    targetMt: number;
    minDriveFreeGb: number;
    autoStartAfterburnerRtss: boolean;
    guards: Record<RigGuardId, RigGuardConfigEntry>;
}

export interface RigGuardResult {
    id: RigGuardId;
    name: string;
    enabled: boolean;
    passed: boolean;
    severity: RigGuardSeverity;
    statusText: string;
    detail: string;
    meta?: Record<string, unknown>;
}

export interface RigShieldSummary {
    totalEnabled: number;
    passingCount: number;
    failingCount: number;
    status: 'ok' | 'warn' | 'alert';
}

export interface RigShieldScanResult {
    ok: boolean;
    scannedAt: string;
    config: RigShieldConfig;
    guards: RigGuardResult[];
    summary: RigShieldSummary;
    error?: string;
}

export interface SaveRigShieldPatch {
    targetMt?: number;
    minDriveFreeGb?: number;
    autoStartAfterburnerRtss?: boolean;
    triggerAutoStart?: boolean;
    guards?: Partial<Record<RigGuardId, { enabled: boolean }>>;
}

const GUARD_IDS: RigGuardId[] = [
    'ddr5_xmp',
    'afterburner_rtss',
    'rebar',
    'hags',
    'display_refresh_vrr',
    'game_mode_windowed',
    'nvidia_driver_pcie',
    'power_plan',
    'drive_space',
];

function toArray<T>(val: unknown): T[] {
    if (Array.isArray(val)) return val as T[];
    if (val && typeof val === 'object') return Object.values(val) as T[];
    return [];
}

function normalizeConfig(raw: any): RigShieldConfig {
    const rawGuards = raw?.guards ?? {};
    const guards = {} as Record<RigGuardId, RigGuardConfigEntry>;
    for (const id of GUARD_IDS) {
        const entry = rawGuards[id];
        guards[id] = {
            enabled: entry?.enabled !== false,
        };
    }

    const rawMt = Number(raw?.targetMt);
    const rawGb = Number(raw?.minDriveFreeGb);

    return {
        version: Number(raw?.version) || 1,
        targetMt: Number.isFinite(rawMt) && rawMt > 0 ? Math.round(rawMt) : 7200,
        minDriveFreeGb: Number.isFinite(rawGb) && rawGb > 0 ? Math.round(rawGb) : 30,
        autoStartAfterburnerRtss: raw?.autoStartAfterburnerRtss === true,
        guards,
    };
}

function normalizeScanResult(raw: any): RigShieldScanResult {
    const config = normalizeConfig(raw?.config);
    const guards: RigGuardResult[] = toArray<any>(raw?.guards).map((g) => {
        const sev = String(g?.severity ?? 'ok');
        const severity: RigGuardSeverity =
            sev === 'ok' || sev === 'warn' || sev === 'alert' || sev === 'disabled' ? sev : 'warn';
        return {
            id: String(g?.id ?? 'ddr5_xmp') as RigGuardId,
            name: String(g?.name ?? ''),
            enabled: g?.enabled !== false,
            passed: Boolean(g?.passed),
            severity,
            statusText: String(g?.statusText ?? ''),
            detail: String(g?.detail ?? ''),
            meta: g?.meta && typeof g.meta === 'object' && !Array.isArray(g.meta) ? g.meta : {},
        };
    });

    const sumRaw = raw?.summary ?? {};
    const sumStatus = String(sumRaw?.status ?? 'ok');
    const summary: RigShieldSummary = {
        totalEnabled: Number(sumRaw?.totalEnabled) || 0,
        passingCount: Number(sumRaw?.passingCount) || 0,
        failingCount: Number(sumRaw?.failingCount) || 0,
        status: sumStatus === 'alert' ? 'alert' : sumStatus === 'warn' ? 'warn' : 'ok',
    };

    return {
        ok: Boolean(raw?.ok),
        scannedAt: String(raw?.scannedAt ?? ''),
        config,
        guards,
        summary,
        error: typeof raw?.error === 'string' ? raw.error : undefined,
    };
}

const rpcRunRigShieldScan = callable<[{ payload: string }], string>('RunRigShieldScan');
const rpcSaveRigShieldConfig = callable<[{ payload: string }], string>('SaveRigShieldConfig');

export async function runRigShieldScan(options?: { forceLaunchTools?: boolean }): Promise<RigShieldScanResult> {
    const raw = await rpcRunRigShieldScan({
        payload: JSON.stringify(options ?? {}),
    });
    return normalizeScanResult(JSON.parse(raw));
}

export async function saveRigShieldConfig(patch: SaveRigShieldPatch): Promise<RigShieldScanResult> {
    const raw = await rpcSaveRigShieldConfig({
        payload: JSON.stringify(patch),
    });
    return normalizeScanResult(JSON.parse(raw));
}
