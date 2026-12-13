import * as React from 'react';
import { createRoot, type Root } from 'react-dom/client';
import { definePlugin, Field, findClassModule } from '@steambrew/client';
import { PluginNavIcon, RigShieldIcon } from './icons';
import { RigShieldModal } from './RigShieldModal';
import { injectStyles } from './styles';
import {
    RigShieldScanResult,
    runRigShieldScan,
    saveRigShieldConfig,
    SaveRigShieldPatch,
} from './types';

const CONTROLS_ATTR = 'data-rs-controls';
const PSV_CONTROLS_ATTR = 'data-psv-controls';

interface MountedEntry {
    root: Root;
}

interface VisibleButtonsTarget {
    container: HTMLElement;
    firstNativeBtn: HTMLElement | null;
    psvHost: HTMLElement | null;
}

// Shared global Rig Shield scan state across all mounted PlayBar instances
let globalScanState: RigShieldScanResult | null = null;
let globalScanning = false;
let inFlightScan: Promise<void> | null = null;
const stateSubscribers = new Set<() => void>();

function notifySubscribers(): void {
    stateSubscribers.forEach((fn) => {
        try {
            fn();
        } catch {
            // ignore subscriber error
        }
    });
}

async function refreshGlobalScan(): Promise<void> {
    if (inFlightScan) {
        return inFlightScan;
    }
    globalScanning = true;
    notifySubscribers();
    inFlightScan = runRigShieldScan()
        .then((res) => {
            if (res.ok) {
                globalScanState = res;
            }
        })
        .catch((err) => {
            console.error('[RigShield] Scan failed:', err);
        })
        .finally(() => {
            globalScanning = false;
            inFlightScan = null;
            notifySubscribers();
        });
    return inFlightScan;
}

async function applyGlobalConfigPatch(patch: SaveRigShieldPatch): Promise<void> {
    const res = await saveRigShieldConfig(patch);
    if (!res.ok) {
        throw new Error(res.error || 'Failed to save Rig Shield configuration');
    }
    globalScanState = res;
    notifySubscribers();
}

function isInGameDetailsPage(win: Window): boolean {
    const g = globalThis as Record<string, any>;
    const desktopPath: string | undefined = g.MainWindowBrowserManager?.m_lastLocation?.pathname;
    const gamepadPath: string | undefined = win?.opener?.location?.pathname;
    const rawPath = desktopPath ?? gamepadPath;
    if (!rawPath) return false;
    const normalized = rawPath.replace(/^\/routes/, '');
    return /^\/library\/app\/\d+/.test(normalized);
}

function isVisibleInPageContainer(el: HTMLElement): boolean {
    if (!el.isConnected) return false;
    if (el.closest('[class*="StickyHeader"]')) return false;
    if (el.offsetParent === null) return false;
    const rect = el.getBoundingClientRect();
    return rect.width > 0 && rect.height > 0;
}

function findVisiblePlayBarButtonsContainers(doc: Document): VisibleButtonsTarget[] {
    const overviewMod = findClassModule?.((m: Record<string, any>) =>
        Boolean(m.AppButtonsContainer && m.GameInfoButton && m.InPage),
    ) as Record<string, string> | undefined;

    const inPageClass = overviewMod?.InPage;
    const buttonsClass = overviewMod?.AppButtonsContainer;
    const menuBtnClass = overviewMod?.MenuButton;

    const results: VisibleButtonsTarget[] = [];
    const seen = new Set<HTMLElement>();

    const collectFrom = (container: HTMLElement) => {
        if (seen.has(container) || !isVisibleInPageContainer(container)) return;
        seen.add(container);
        const firstNativeBtn = menuBtnClass
            ? container.querySelector<HTMLElement>(`.${menuBtnClass}`)
            : container.querySelector<HTMLElement>('.MenuButton, button, [role="button"]');
        const psvHost = container.querySelector<HTMLElement>(`:scope > [${PSV_CONTROLS_ATTR}]`);
        results.push({ container, firstNativeBtn, psvHost });
    };

    if (inPageClass && buttonsClass) {
        const inPageEls = doc.querySelectorAll(`.${inPageClass}`);
        for (const inPageEl of inPageEls) {
            const containers = inPageEl.querySelectorAll<HTMLElement>(`.${buttonsClass}`);
            for (const c of containers) {
                collectFrom(c);
            }
        }
    }

    if (results.length === 0) {
        const fallback = doc.querySelectorAll<HTMLElement>('.Container.InPage .AppButtonsContainer');
        for (const c of fallback) {
            collectFrom(c);
        }
    }

    return results;
}

let cachedPlayBarCompatCss: string | null = null;

function buildSteamPlayBarCompatCss(): string {
    if (cachedPlayBarCompatCss !== null) {
        return cachedPlayBarCompatCss;
    }
    const statsMod = findClassModule?.((m: Record<string, any>) =>
        Boolean(m.GameStatsSection && m.PlayBarCloudStatusContainer && m.SuperimposedGridItems && m.Visible),
    ) as Record<string, string> | undefined;

    const cloudContainer = statsMod?.PlayBarCloudStatusContainer;
    const gridItem = statsMod?.SuperimposedGridItems;
    const visible = statsMod?.Visible;
    if (!cloudContainer || !gridItem || !visible) {
        return '';
    }

    cachedPlayBarCompatCss = `.${cloudContainer} {
    align-self: stretch !important;
    max-height: 100% !important;
}
.${cloudContainer} > .${gridItem}:not(.${visible}) {
    padding-top: 0 !important;
    padding-bottom: 0 !important;
    margin-top: 0 !important;
    margin-bottom: 0 !important;
    border-top-width: 0 !important;
    border-bottom-width: 0 !important;
    height: 0 !important;
    min-height: 0 !important;
    overflow: hidden !important;
}`;
    return cachedPlayBarCompatCss;
}

function isInternalMutationTarget(target: Node): boolean {
    if (!(target instanceof Element)) return false;
    return Boolean(target.closest(`[${CONTROLS_ATTR}], .rs-modal-backdrop`));
}

function buildShieldTooltip(scan: RigShieldScanResult | null, scanning: boolean): string {
    if (!scan) {
        return scanning
            ? 'Rig Shield · Scanning hardware & drivers…'
            : 'Rig Shield · Click to inspect global hardware & driver guards';
    }
    const { totalEnabled, passingCount, failingCount } = scan.summary;
    const header =
        totalEnabled === 0
            ? 'Rig Shield · All guards disabled'
            : failingCount === 0
                ? `Rig Shield · All ${totalEnabled} guards passing`
                : `Rig Shield · ${failingCount} attention (${passingCount}/${totalEnabled} passing)`;
    const lines = [header];
    for (const g of scan.guards) {
        if (g.enabled && !g.passed) {
            lines.push(`! ${g.name}: ${g.statusText}`);
        }
    }
    return lines.join('\n');
}

class ControlsErrorBoundary extends React.Component<
    { children: React.ReactNode },
    { hasError: boolean }
> {
    constructor(props: { children: React.ReactNode }) {
        super(props);
        this.state = { hasError: false };
    }
    static getDerivedStateFromError(): { hasError: boolean } {
        return { hasError: true };
    }
    componentDidCatch(err: unknown): void {
        console.error('[RigShield] Render error:', err);
    }
    render(): React.ReactNode {
        if (this.state.hasError) return null;
        return this.props.children;
    }
}

const RigShieldButton: React.FC<{ doc: Document }> = ({ doc }) => {
    const [, setTick] = React.useState(0);
    const [modalOpen, setModalOpen] = React.useState(false);

    React.useEffect(() => {
        const listener = () => setTick((t) => t + 1);
        stateSubscribers.add(listener);
        if (!globalScanState && !globalScanning) {
            void refreshGlobalScan();
        }
        return () => {
            stateSubscribers.delete(listener);
        };
    }, []);

    const scan = globalScanState;
    const tone: 'ok' | 'warn' | 'alert' = !scan
        ? 'ok'
        : scan.summary.failingCount === 0
            ? 'ok'
            : scan.summary.status === 'alert'
                ? 'alert'
                : 'warn';

    return (
        <>
            <button
                type="button"
                className={`rs-icon-btn rs-icon-btn--${tone}`}
                title={buildShieldTooltip(scan, globalScanning)}
                aria-label="Open Rig Shield"
                onClick={(ev) => {
                    ev.preventDefault();
                    ev.stopPropagation();
                    setModalOpen(true);
                }}
            >
                <RigShieldIcon size={19} tone={tone} />
                <span className={`rs-status-dot rs-status-dot--${tone}`} />
            </button>

            {modalOpen && (
                <RigShieldModal
                    doc={doc}
                    scanState={scan}
                    scanning={globalScanning}
                    onClose={() => setModalOpen(false)}
                    onRefresh={refreshGlobalScan}
                    onSaveConfig={applyGlobalConfigPatch}
                />
            )}
        </>
    );
};

export default definePlugin(() => {
    const mountedHosts = new Map<HTMLElement, MountedEntry>();
    const cleanups: Array<() => void> = [];
    let disposed = false;

    const unmountHost = (host: HTMLElement, entry?: MountedEntry) => {
        const target = entry ?? mountedHosts.get(host);
        if (target) {
            try {
                target.root.unmount();
            } catch {
                // ignore unmount race
            }
            mountedHosts.delete(host);
        }
        if (host.isConnected) {
            host.remove();
        }
    };

    const syncDocument = (doc: Document, win: Window) => {
        if (disposed) return;

        for (const [host, entry] of mountedHosts) {
            if (!host.isConnected) {
                try {
                    entry.root.unmount();
                } catch {
                    // ignore
                }
                mountedHosts.delete(host);
            }
        }

        if (!isInGameDetailsPage(win)) {
            for (const [host, entry] of mountedHosts) {
                if (host.ownerDocument === doc) {
                    unmountHost(host, entry);
                }
            }
            return;
        }

        injectStyles(doc, buildSteamPlayBarCompatCss());

        const targets = findVisiblePlayBarButtonsContainers(doc);
        if (targets.length === 0) return;

        for (const target of targets) {
            const existingHost = target.container.querySelector<HTMLElement>(`:scope > [${CONTROLS_ATTR}]`);
            if (existingHost) {
                if (target.psvHost && existingHost.previousElementSibling !== target.psvHost) {
                    target.psvHost.after(existingHost);
                }
                if (mountedHosts.has(existingHost)) {
                    continue;
                }
                const adoptedRoot = createRoot(existingHost);
                mountedHosts.set(existingHost, { root: adoptedRoot });
                adoptedRoot.render(
                    <ControlsErrorBoundary>
                        <RigShieldButton doc={doc} />
                    </ControlsErrorBoundary>,
                );
                continue;
            }

            const host = doc.createElement('div');
            host.setAttribute(CONTROLS_ATTR, 'true');
            host.className = 'rs-controls';

            if (target.psvHost) {
                target.psvHost.after(host);
            } else if (target.firstNativeBtn && target.firstNativeBtn.parentElement === target.container) {
                target.container.insertBefore(host, target.firstNativeBtn);
            } else {
                target.container.prepend(host);
            }

            const root = createRoot(host);
            mountedHosts.set(host, { root });
            root.render(
                <ControlsErrorBoundary>
                    <RigShieldButton doc={doc} />
                </ControlsErrorBoundary>,
            );
        }
    };

    const attachToPopup = (popup: any) => {
        const win: Window | undefined = popup?.window;
        const doc: Document | undefined = win?.document;
        if (!win || !doc) return;
        const name: string = win.name ?? '';
        if (!name.startsWith('SP Desktop_') && !name.startsWith('SP BPM_')) return;

        let lastPath = '';
        let rafId: number | null = null;

        const scheduleSync = () => {
            if (rafId !== null || disposed) return;
            rafId = win.requestAnimationFrame(() => {
                rafId = null;
                syncDocument(doc, win);
            });
        };

        const observer = new MutationObserver((records) => {
            const hasExternalMutation = records.some((rec) => !isInternalMutationTarget(rec.target));
            if (!hasExternalMutation) return;
            scheduleSync();
        });
        observer.observe(doc.body ?? doc.documentElement, { childList: true, subtree: true });

        const navPoll = win.setInterval(() => {
            const g = globalThis as Record<string, any>;
            const currentPath: string =
                g.MainWindowBrowserManager?.m_lastLocation?.pathname ??
                win?.opener?.location?.pathname ??
                '';
            if (currentPath !== lastPath) {
                lastPath = currentPath;
                scheduleSync();
                return;
            }

            if (!isInGameDetailsPage(win)) return;
            const targets = findVisiblePlayBarButtonsContainers(doc);
            const missingControls = targets.some((t) => !t.container.querySelector(`:scope > [${CONTROLS_ATTR}]`));
            if (missingControls) {
                scheduleSync();
            }
        }, 500);

        syncDocument(doc, win);

        cleanups.push(() => {
            observer.disconnect();
            if (rafId !== null) {
                win.cancelAnimationFrame(rafId);
                rafId = null;
            }
            win.clearInterval(navPoll);
            for (const [host, entry] of mountedHosts) {
                if (host.ownerDocument === doc) {
                    unmountHost(host, entry);
                }
            }
        });
    };

    // Initial background scan + periodic 60s refresh
    void refreshGlobalScan();
    const bgScanInterval = window.setInterval(() => {
        if (!disposed) {
            void refreshGlobalScan();
        }
    }, 60000);
    cleanups.push(() => window.clearInterval(bgScanInterval));

    const g = globalThis as Record<string, any>;
    const popupManager = g.g_PopupManager;
    const desktop = popupManager?.GetExistingPopup?.('SP Desktop_uid0');
    const gamepad = popupManager?.GetExistingPopup?.('SP BPM_uid0');
    if (desktop) attachToPopup(desktop);
    if (gamepad) attachToPopup(gamepad);
    if (popupManager?.AddPopupCreatedCallback) {
        const reg = popupManager.AddPopupCreatedCallback(attachToPopup);
        if (reg?.Unregister) {
            cleanups.push(() => reg.Unregister());
        }
    }

    return {
        title: 'Rig Shield',
        icon: <PluginNavIcon />,
        content: (
            <Field
                label="Rig Shield (v1.0.0)"
                description="Global Hardware & Driver Guards on Steam's PlayBar: DDR5 XMP Speed, Afterburner/RTSS, ReBAR, HAGS, Display Refresh & VRR, Game Mode & Windowed Opt., NVIDIA Driver & PCIe Link, Windows Power Plan, and Drive Free Space."
            >
                <div className="rs-settings-note">
                    Click the Shield button on any game&apos;s PlayBar to view all 9 global hardware &amp; driver guards, toggle individual guards ON/OFF, or adjust thresholds. Configuration is stored in rig-shield/data/config.json.
                </div>
            </Field>
        ),
        onDismount() {
            disposed = true;
            for (const fn of cleanups) {
                try {
                    fn();
                } catch {
                    // ignore cleanup errors on unload
                }
            }
            for (const [host, entry] of mountedHosts) {
                unmountHost(host, entry);
            }
            mountedHosts.clear();
        },
    } as ReturnType<Parameters<typeof definePlugin>[0]>;
});
