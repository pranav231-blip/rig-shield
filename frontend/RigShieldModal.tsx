import * as React from 'react';
import { createPortal } from 'react-dom';
import { GuardGlyphIcon, RefreshIcon, RigShieldIcon } from './icons';
import {
    RigGuardId,
    RigGuardResult,
    RigShieldScanResult,
    SaveRigShieldPatch,
} from './types';

interface RigShieldModalProps {
    doc: Document;
    scanState: RigShieldScanResult | null;
    scanning: boolean;
    onClose: () => void;
    onRefresh: () => Promise<void>;
    onSaveConfig: (patch: SaveRigShieldPatch) => Promise<void>;
}

function formatScannedTime(iso: string): string {
    if (!iso) return 'Not scanned yet';
    const d = new Date(iso);
    if (Number.isNaN(d.getTime())) return iso;
    return d.toLocaleTimeString([], { hour: '2-digit', minute: '2-digit', second: '2-digit' });
}

export const RigShieldModal: React.FC<RigShieldModalProps> = ({
    doc,
    scanState,
    scanning,
    onClose,
    onRefresh,
    onSaveConfig,
}) => {
    const [targetMtDraft, setTargetMtDraft] = React.useState<string>(() =>
        String(scanState?.config.targetMt ?? 7200),
    );
    const [minGbDraft, setMinGbDraft] = React.useState<string>(() =>
        String(scanState?.config.minDriveFreeGb ?? 30),
    );
    const [savingKey, setSavingKey] = React.useState<string | null>(null);
    const [errorMsg, setErrorMsg] = React.useState<string | null>(null);

    React.useEffect(() => {
        if (scanState?.config) {
            setTargetMtDraft(String(scanState.config.targetMt));
            setMinGbDraft(String(scanState.config.minDriveFreeGb));
        }
    }, [scanState?.config.targetMt, scanState?.config.minDriveFreeGb]);

    React.useEffect(() => {
        const onKeyDown = (ev: KeyboardEvent) => {
            if (ev.key === 'Escape') {
                ev.preventDefault();
                ev.stopPropagation();
                onClose();
            }
        };
        doc.addEventListener('keydown', onKeyDown, true);
        return () => doc.removeEventListener('keydown', onKeyDown, true);
    }, [doc, onClose]);

    React.useEffect(() => {
        void onRefresh();
    }, [onRefresh]);

    const runSave = async (key: string, patch: SaveRigShieldPatch) => {
        setErrorMsg(null);
        setSavingKey(key);
        try {
            await onSaveConfig(patch);
        } catch (err) {
            setErrorMsg(err instanceof Error ? err.message : 'Failed to save Rig Shield configuration.');
        } finally {
            setSavingKey(null);
        }
    };

    const handleToggleGuard = (guard: RigGuardResult) => {
        void runSave(`guard:${guard.id}`, {
            guards: { [guard.id]: { enabled: !guard.enabled } },
        });
    };

    const handleToggleAutoStart = () => {
        const current = Boolean(scanState?.config.autoStartAfterburnerRtss);
        const next = !current;
        void runSave('autostart', {
            autoStartAfterburnerRtss: next,
            triggerAutoStart: next,
        });
    };

    const commitTargetMt = () => {
        const parsed = Math.round(Number(targetMtDraft));
        if (!Number.isFinite(parsed) || parsed < 1600 || parsed > 16000) {
            setTargetMtDraft(String(scanState?.config.targetMt ?? 7200));
            return;
        }
        if (parsed === scanState?.config.targetMt) return;
        void runSave('targetMt', { targetMt: parsed });
    };

    const commitMinGb = () => {
        const parsed = Math.round(Number(minGbDraft));
        if (!Number.isFinite(parsed) || parsed < 1 || parsed > 5000) {
            setMinGbDraft(String(scanState?.config.minDriveFreeGb ?? 30));
            return;
        }
        if (parsed === scanState?.config.minDriveFreeGb) return;
        void runSave('minDriveFreeGb', { minDriveFreeGb: parsed });
    };

    const summary = scanState?.summary;
    const guards = scanState?.guards ?? [];
    const totalEnabled = summary?.totalEnabled ?? 0;
    const failingCount = summary?.failingCount ?? 0;
    const overallStatus = summary?.status ?? 'ok';

    const headerTone: 'ok' | 'warn' | 'alert' =
        totalEnabled === 0 ? 'ok' : failingCount === 0 ? 'ok' : overallStatus === 'alert' ? 'alert' : 'warn';

    const statusPillLabel =
        !scanState
            ? 'Scanning…'
            : totalEnabled === 0
                ? 'All Guards Off'
                : failingCount === 0
                    ? 'All Guards Passing'
                    : `${failingCount} Attention`;

    const statusPillClass =
        !scanState || totalEnabled === 0
            ? 'rs-pill'
            : failingCount === 0
                ? 'rs-pill rs-pill--ok'
                : overallStatus === 'alert'
                    ? 'rs-pill rs-pill--alert'
                    : 'rs-pill rs-pill--warn';

    const renderInlineControls = (guard: RigGuardResult) => {
        const id: RigGuardId = guard.id;
        if (id === 'ddr5_xmp') {
            return (
                <div className="rs-guard-controls">
                    <span className="rs-inline-label">Target MT/s</span>
                    <div className="rs-inline-input-wrap">
                        <input
                            type="number"
                            min={1600}
                            max={16000}
                            step={100}
                            className="rs-inline-input"
                            aria-label="DDR5 target MT/s"
                            value={targetMtDraft}
                            onChange={(ev) => setTargetMtDraft(ev.target.value)}
                            onBlur={commitTargetMt}
                            onKeyDown={(ev) => {
                                if (ev.key === 'Enter') {
                                    ev.preventDefault();
                                    commitTargetMt();
                                    (ev.currentTarget as HTMLInputElement).blur();
                                }
                            }}
                        />
                        <span className="rs-inline-unit">MT/s</span>
                    </div>
                </div>
            );
        }
        if (id === 'afterburner_rtss') {
            const autoStartOn = Boolean(scanState?.config.autoStartAfterburnerRtss);
            return (
                <div className="rs-guard-controls">
                    <span className="rs-inline-label">Launch if missing</span>
                    <button
                        type="button"
                        className={`rs-guard-toggle ${autoStartOn ? 'rs-guard-toggle--on' : ''}`}
                        aria-pressed={autoStartOn}
                        disabled={savingKey === 'autostart'}
                        onClick={handleToggleAutoStart}
                    >
                        {savingKey === 'autostart'
                            ? 'Starting…'
                            : `Auto-Start ${autoStartOn ? 'ON' : 'OFF'}`}
                    </button>
                </div>
            );
        }
        if (id === 'drive_space') {
            return (
                <div className="rs-guard-controls">
                    <span className="rs-inline-label">Min GB</span>
                    <div className="rs-inline-input-wrap">
                        <input
                            type="number"
                            min={1}
                            max={5000}
                            step={5}
                            className="rs-inline-input"
                            aria-label="Minimum drive free space in GB"
                            value={minGbDraft}
                            onChange={(ev) => setMinGbDraft(ev.target.value)}
                            onBlur={commitMinGb}
                            onKeyDown={(ev) => {
                                if (ev.key === 'Enter') {
                                    ev.preventDefault();
                                    commitMinGb();
                                    (ev.currentTarget as HTMLInputElement).blur();
                                }
                            }}
                        />
                        <span className="rs-inline-unit">GB</span>
                    </div>
                </div>
            );
        }
        return null;
    };

    return createPortal(
        <div
            className="rs-modal-backdrop"
            onClick={(ev) => {
                if (ev.target === ev.currentTarget) {
                    onClose();
                }
            }}
        >
            <div
                className="rs-modal"
                role="dialog"
                aria-modal="true"
                aria-label="Rig Shield"
                onClick={(ev) => ev.stopPropagation()}
            >
                <div className="rs-modal-header">
                    <div className="rs-modal-header-left">
                        <div className="rs-modal-icon-badge">
                            <RigShieldIcon size={21} tone={headerTone} />
                        </div>
                        <div className="rs-modal-title-wrap">
                            <div className="rs-modal-title-row">
                                <h2 className="rs-modal-title">Rig Shield</h2>
                                <span className={statusPillClass}>{statusPillLabel}</span>
                            </div>
                            <div className="rs-modal-subtitle">
                                Global Hardware &amp; Driver Guards
                            </div>
                        </div>
                    </div>

                    <div className="rs-modal-actions">
                        <button
                            type="button"
                            className="rs-btn rs-btn--primary"
                            disabled={scanning}
                            onClick={() => void onRefresh()}
                        >
                            <RefreshIcon spinning={scanning} />
                            <span>{scanning ? 'Scanning…' : 'Re-Scan Hardware'}</span>
                        </button>
                        <button type="button" className="rs-btn" onClick={onClose}>
                            Close
                        </button>
                    </div>
                </div>

                <div className="rs-modal-body">
                    {(errorMsg || scanState?.error) && (
                        <div className="rs-error">{errorMsg ?? scanState?.error}</div>
                    )}

                    <div className="rs-guard-grid">
                        {guards.map((guard) => {
                            const cardClass = `rs-guard-card rs-guard-card--${guard.severity}`;
                            const dotClass = `rs-guard-dot rs-guard-dot--${guard.severity}`;
                            return (
                                <div key={guard.id} className={cardClass}>
                                    <div>
                                        <div className="rs-guard-head">
                                            <div className="rs-guard-title-wrap">
                                                <span className="rs-guard-icon">
                                                    <GuardGlyphIcon id={guard.id} size={14} />
                                                </span>
                                                <span className="rs-guard-title">{guard.name}</span>
                                            </div>
                                            <button
                                                type="button"
                                                className={`rs-guard-toggle ${guard.enabled ? 'rs-guard-toggle--on' : ''}`}
                                                aria-pressed={guard.enabled}
                                                disabled={savingKey === `guard:${guard.id}`}
                                                onClick={() => handleToggleGuard(guard)}
                                            >
                                                {guard.enabled ? 'Guard ON' : 'Guard OFF'}
                                            </button>
                                        </div>
                                    </div>

                                    <div className="rs-guard-readout">
                                        <div className="rs-guard-status-line">
                                            <span className={dotClass} />
                                            <span className="rs-guard-status-text" title={guard.statusText}>
                                                {guard.statusText}
                                            </span>
                                        </div>
                                        <div className="rs-guard-detail">{guard.detail}</div>
                                    </div>

                                    {renderInlineControls(guard)}
                                </div>
                            );
                        })}
                    </div>

                    <div className="rs-footer-bar">
                        <span>
                            {scanState
                                ? `${summary?.passingCount ?? 0}/${summary?.totalEnabled ?? 0} enabled guards passing`
                                : 'Running initial hardware diagnostics…'}
                        </span>
                        <span>Last scan: {formatScannedTime(scanState?.scannedAt ?? '')}</span>
                    </div>
                </div>
            </div>
        </div>,
        doc.body,
    );
};
