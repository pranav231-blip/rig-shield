export const STYLE_ID = 'rs-styles';

export const RS_CSS = `
.rs-controls {
    display: inline-flex !important;
    align-items: center !important;
    gap: 8px !important;
    margin-right: 10px !important;
    flex-shrink: 0 !important;
    visibility: visible !important;
    opacity: 1 !important;
    position: relative !important;
    z-index: 2 !important;
}

.rs-icon-btn {
    position: relative !important;
    z-index: 2 !important;
    display: inline-flex !important;
    align-items: center !important;
    justify-content: center !important;
    visibility: visible !important;
    opacity: 1 !important;
    width: 38px !important;
    height: 38px !important;
    padding: 0 !important;
    box-sizing: border-box !important;
    border-radius: 11px !important;
    border: 1.5px solid rgba(255, 255, 255, 0.22);
    background: linear-gradient(180deg, rgba(255, 255, 255, 0.16) 0%, rgba(28, 36, 52, 0.82) 48%, rgba(14, 19, 29, 0.94) 100%) !important;
    backdrop-filter: blur(12px) saturate(150%) !important;
    -webkit-backdrop-filter: blur(12px) saturate(150%) !important;
    box-shadow:
        0 4px 12px rgba(0, 0, 0, 0.5),
        inset 0 1px 0 rgba(255, 255, 255, 0.34),
        inset 0 -2px 0 rgba(0, 0, 0, 0.55);
    color: var(--aika-fg, #ede9e3);
    cursor: pointer;
    flex-shrink: 0 !important;
    transition:
        transform 120ms ease,
        box-shadow 150ms ease,
        border-color 150ms ease,
        background 150ms ease;
}

.rs-icon-btn:hover {
    transform: translateY(-1px);
}

.rs-icon-btn:active {
    transform: translateY(1px);
    box-shadow:
        0 2px 6px rgba(0, 0, 0, 0.5),
        inset 0 1px 0 rgba(255, 255, 255, 0.22) !important;
}

.rs-icon-btn--ok {
    border: 1.5px solid rgba(34, 197, 94, 0.72) !important;
    box-shadow:
        0 4px 12px rgba(0, 0, 0, 0.5),
        0 0 12px rgba(34, 197, 94, 0.34),
        inset 0 1px 0 rgba(255, 255, 255, 0.34),
        inset 0 -2px 0 rgba(0, 0, 0, 0.55) !important;
}

.rs-icon-btn--ok:hover {
    border-color: rgba(74, 222, 128, 0.92) !important;
    box-shadow:
        0 6px 16px rgba(0, 0, 0, 0.6),
        0 0 16px rgba(34, 197, 94, 0.48),
        inset 0 1px 0 rgba(255, 255, 255, 0.42),
        inset 0 -2px 0 rgba(0, 0, 0, 0.55) !important;
}

.rs-icon-btn--warn {
    border: 1.5px solid rgba(245, 158, 11, 0.72) !important;
    box-shadow:
        0 4px 12px rgba(0, 0, 0, 0.5),
        0 0 12px rgba(245, 158, 11, 0.32),
        inset 0 1px 0 rgba(255, 255, 255, 0.34),
        inset 0 -2px 0 rgba(0, 0, 0, 0.55) !important;
}

.rs-icon-btn--warn:hover {
    border-color: rgba(251, 191, 36, 0.92) !important;
    box-shadow:
        0 6px 16px rgba(0, 0, 0, 0.6),
        0 0 16px rgba(245, 158, 11, 0.46),
        inset 0 1px 0 rgba(255, 255, 255, 0.42),
        inset 0 -2px 0 rgba(0, 0, 0, 0.55) !important;
}

.rs-icon-btn--alert {
    border: 1.5px solid rgba(239, 68, 68, 0.74) !important;
    box-shadow:
        0 4px 12px rgba(0, 0, 0, 0.5),
        0 0 13px rgba(239, 68, 68, 0.36),
        inset 0 1px 0 rgba(255, 255, 255, 0.34),
        inset 0 -2px 0 rgba(0, 0, 0, 0.55) !important;
}

.rs-icon-btn--alert:hover {
    border-color: rgba(248, 113, 113, 0.94) !important;
    box-shadow:
        0 6px 16px rgba(0, 0, 0, 0.6),
        0 0 18px rgba(239, 68, 68, 0.5),
        inset 0 1px 0 rgba(255, 255, 255, 0.42),
        inset 0 -2px 0 rgba(0, 0, 0, 0.55) !important;
}

.rs-status-dot {
    position: absolute;
    top: 4px;
    right: 4px;
    width: 7px;
    height: 7px;
    border-radius: 50%;
    border: 1.5px solid var(--aika-bg-elevated, #0e0d0c);
    pointer-events: none;
    transition: background-color 200ms ease, box-shadow 200ms ease;
}

.rs-status-dot--ok {
    background: #22c55e;
    box-shadow: 0 0 6px rgba(34, 197, 94, 0.75);
}

.rs-status-dot--warn {
    background: #f59e0b;
    box-shadow: 0 0 6px rgba(245, 158, 11, 0.75);
}

.rs-status-dot--alert {
    background: #ef4444;
    box-shadow: 0 0 6px rgba(239, 68, 68, 0.75);
}

/* Modal Shell (Aika Dark-Glass) */
.rs-modal-backdrop {
    position: fixed;
    inset: 0;
    z-index: 9999;
    -webkit-app-region: no-drag;
    background: rgba(5, 5, 7, 0.74);
    backdrop-filter: blur(8px);
    display: flex;
    align-items: center;
    justify-content: center;
    padding: 20px;
    box-sizing: border-box;
    font-family: var(--aika-font-ui, "Inter", "Segoe UI", system-ui, sans-serif);
    color: var(--aika-fg, #ede9e3);
}

.rs-modal {
    width: min(980px, 94vw);
    max-height: 88vh;
    display: flex;
    flex-direction: column;
    border-radius: var(--aika-radius-xl, 16px);
    background: var(--aika-bg-elevated, #0e0d0c);
    background-image: var(--aika-card-bg, linear-gradient(to bottom, rgba(255, 246, 236, 0.05), rgba(255, 246, 236, 0.01)));
    border: 1px solid var(--aika-border-accent, rgba(139, 127, 240, 0.32));
    box-shadow:
        0 20px 60px rgba(0, 0, 0, 0.75),
        0 0 36px var(--aika-accent-haze, rgba(139, 127, 240, 0.12)),
        var(--aika-highlight-top, inset 0 1px 0 rgba(255, 255, 255, 0.06));
    overflow: hidden;
}

.rs-modal-header {
    display: flex;
    align-items: center;
    justify-content: space-between;
    gap: 14px;
    flex-wrap: wrap;
    flex-shrink: 0;
    padding: 16px 22px;
    border-bottom: 1px solid var(--aika-border, rgba(255, 246, 236, 0.07));
    background: var(--aika-bg-raised, #161514);
}

.rs-modal-header-left {
    display: flex;
    align-items: center;
    gap: 12px;
    flex: 1 1 auto;
    min-width: 0;
}

.rs-modal-icon-badge {
    width: 38px;
    height: 38px;
    border-radius: 10px;
    display: inline-flex;
    align-items: center;
    justify-content: center;
    flex-shrink: 0;
    background: linear-gradient(135deg, rgba(16, 185, 129, 0.16), rgba(139, 127, 240, 0.16));
    border: 1px solid rgba(255, 255, 255, 0.12);
    box-shadow:
        inset 0 1px 0 rgba(255, 255, 255, 0.16),
        0 4px 12px rgba(0, 0, 0, 0.35);
}

.rs-modal-title-wrap {
    display: flex;
    flex-direction: column;
    gap: 3px;
    min-width: 0;
}

.rs-modal-title-row {
    display: flex;
    align-items: center;
    gap: 10px;
    flex-wrap: wrap;
}

.rs-modal-title {
    font-size: 16px;
    font-weight: 600;
    color: var(--aika-fg, #ede9e3);
    margin: 0;
}

.rs-modal-subtitle {
    font-size: 12px;
    color: var(--aika-fg-muted, #948f88);
    line-height: 1.35;
}

.rs-modal-actions {
    display: flex;
    align-items: center;
    justify-content: flex-end;
    flex-wrap: wrap;
    gap: 8px;
    flex-shrink: 0;
}

.rs-modal-body {
    padding: 18px 22px 20px;
    flex: 1 1 auto;
    min-height: 0;
    overflow-y: auto;
    overscroll-behavior: contain;
    display: flex;
    flex-direction: column;
    gap: 14px;
    scrollbar-width: thin;
    scrollbar-color: rgba(255, 246, 236, 0.18) transparent;
}

.rs-modal-body::-webkit-scrollbar {
    width: 7px;
}

.rs-modal-body::-webkit-scrollbar-track {
    background: transparent;
}

.rs-modal-body::-webkit-scrollbar-thumb {
    background: rgba(255, 246, 236, 0.16);
    border-radius: 999px;
    border: 2px solid transparent;
    background-clip: padding-box;
}

.rs-pill {
    display: inline-flex;
    align-items: center;
    gap: 6px;
    padding: 3px 10px;
    border-radius: var(--aika-radius-full, 999px);
    font-size: 11px;
    font-weight: 600;
    font-family: var(--aika-font-mono, ui-monospace, monospace);
    border: 1px solid var(--aika-border, rgba(255, 246, 236, 0.1));
    background: rgba(255, 255, 255, 0.05);
    color: var(--aika-fg-muted, #948f88);
}

.rs-pill--ok {
    background: rgba(16, 185, 129, 0.16);
    border-color: rgba(52, 211, 153, 0.42);
    color: #6ee7b7;
}

.rs-pill--warn {
    background: rgba(245, 158, 11, 0.16);
    border-color: rgba(245, 158, 11, 0.45);
    color: #fcd34d;
}

.rs-pill--alert {
    background: rgba(239, 68, 68, 0.16);
    border-color: rgba(239, 68, 68, 0.45);
    color: #fca5a5;
}

.rs-btn {
    display: inline-flex;
    align-items: center;
    justify-content: center;
    gap: 6px;
    height: 32px;
    padding: 0 13px;
    box-sizing: border-box;
    border: none;
    border-radius: var(--aika-radius-md, 8px);
    background: var(--aika-surface-hover, rgba(255, 255, 255, 0.07));
    box-shadow: var(--aika-shadow-secondary, inset 0 0 0 1px rgba(255, 255, 255, 0.11));
    color: var(--aika-fg, #ede9e3);
    font-family: inherit;
    font-size: 12px;
    font-weight: 500;
    cursor: pointer;
    transition: background-color 140ms ease, box-shadow 140ms ease, opacity 140ms ease;
}

.rs-btn:hover:not(:disabled) {
    background: var(--aika-surface-active, rgba(255, 255, 255, 0.12));
    box-shadow: var(--aika-shadow-secondary-hover, inset 0 0 0 1px rgba(255, 255, 255, 0.2));
}

.rs-btn:disabled {
    opacity: 0.5;
    cursor: default;
}

.rs-btn--primary {
    background: var(--aika-accent-fill, #6c5ce7);
    color: var(--aika-on-accent, #fffaf5);
    box-shadow: var(--aika-shadow-cta, 0 0 0 1px rgba(139, 127, 240, 0.5), 0 4px 12px rgba(139, 127, 240, 0.28));
}

.rs-btn--primary:hover:not(:disabled) {
    background: var(--aika-accent-fill-hover, #7b6cf0);
    box-shadow: var(--aika-shadow-cta-hover, 0 0 0 1px rgba(139, 127, 240, 0.6), 0 6px 20px rgba(139, 127, 240, 0.35));
}

.rs-error {
    padding: 9px 12px;
    border-radius: var(--aika-radius-md, 8px);
    background: rgba(239, 68, 68, 0.14);
    border: 1px solid rgba(239, 68, 68, 0.35);
    color: #fca5a5;
    font-size: 12px;
}

/* 3x3 Global Guard Grid */
.rs-guard-grid {
    display: grid;
    grid-template-columns: repeat(3, minmax(0, 1fr));
    gap: 12px;
}

@media (max-width: 860px) {
    .rs-guard-grid {
        grid-template-columns: repeat(2, minmax(0, 1fr));
    }
}

@media (max-width: 580px) {
    .rs-guard-grid {
        grid-template-columns: 1fr;
    }
}

.rs-guard-card {
    display: flex;
    flex-direction: column;
    justify-content: space-between;
    gap: 10px;
    padding: 13px 14px;
    border-radius: 12px;
    background: rgba(255, 255, 255, 0.025);
    border: 1px solid rgba(255, 255, 255, 0.08);
    transition: border-color 150ms ease, background 150ms ease, opacity 150ms ease;
    min-width: 0;
}

.rs-guard-card--ok {
    border-color: rgba(52, 211, 153, 0.34);
    background: linear-gradient(145deg, rgba(16, 185, 129, 0.09), rgba(255, 255, 255, 0.02));
}

.rs-guard-card--warn {
    border-color: rgba(245, 158, 11, 0.44);
    background: linear-gradient(145deg, rgba(245, 158, 11, 0.1), rgba(255, 255, 255, 0.02));
}

.rs-guard-card--alert {
    border-color: rgba(239, 68, 68, 0.46);
    background: linear-gradient(145deg, rgba(239, 68, 68, 0.11), rgba(255, 255, 255, 0.02));
}

.rs-guard-card--disabled {
    border-color: rgba(255, 255, 255, 0.06);
    background: rgba(255, 255, 255, 0.015);
    opacity: 0.62;
}

.rs-guard-head {
    display: flex;
    align-items: flex-start;
    justify-content: space-between;
    gap: 8px;
}

.rs-guard-title-wrap {
    display: flex;
    align-items: center;
    gap: 8px;
    min-width: 0;
}

.rs-guard-icon {
    display: inline-flex;
    align-items: center;
    justify-content: center;
    width: 26px;
    height: 26px;
    border-radius: 7px;
    flex-shrink: 0;
    background: rgba(255, 255, 255, 0.05);
    border: 1px solid rgba(255, 255, 255, 0.08);
    color: var(--aika-fg-muted, #948f88);
}

.rs-guard-card--ok .rs-guard-icon {
    background: rgba(16, 185, 129, 0.14);
    border-color: rgba(52, 211, 153, 0.28);
    color: #6ee7b7;
}

.rs-guard-card--warn .rs-guard-icon {
    background: rgba(245, 158, 11, 0.14);
    border-color: rgba(245, 158, 11, 0.32);
    color: #fcd34d;
}

.rs-guard-card--alert .rs-guard-icon {
    background: rgba(239, 68, 68, 0.14);
    border-color: rgba(239, 68, 68, 0.34);
    color: #fca5a5;
}

.rs-guard-title {
    font-size: 12.5px;
    font-weight: 600;
    color: var(--aika-fg, #ede9e3);
    line-height: 1.28;
}

.rs-guard-toggle {
    display: inline-flex;
    align-items: center;
    gap: 5px;
    height: 24px;
    padding: 0 8px;
    border-radius: 999px;
    border: 1px solid rgba(255, 255, 255, 0.14);
    background: rgba(255, 255, 255, 0.05);
    color: var(--aika-fg-muted, #948f88);
    font-family: var(--aika-font-mono, ui-monospace, monospace);
    font-size: 10px;
    font-weight: 700;
    letter-spacing: 0.04em;
    cursor: pointer;
    flex-shrink: 0;
    transition: border-color 140ms ease, background 140ms ease, color 140ms ease;
}

.rs-guard-toggle:hover:not(:disabled) {
    border-color: rgba(139, 127, 240, 0.55);
}

.rs-guard-toggle--on {
    background: rgba(16, 185, 129, 0.18);
    border-color: rgba(52, 211, 153, 0.45);
    color: #6ee7b7;
}

.rs-guard-readout {
    display: flex;
    flex-direction: column;
    gap: 4px;
    min-width: 0;
}

.rs-guard-status-line {
    display: flex;
    align-items: center;
    gap: 7px;
    min-width: 0;
}

.rs-guard-dot {
    width: 7px;
    height: 7px;
    border-radius: 50%;
    flex-shrink: 0;
    background: rgba(255, 255, 255, 0.25);
}

.rs-guard-dot--ok {
    background: #22c55e;
    box-shadow: 0 0 6px rgba(34, 197, 94, 0.7);
}

.rs-guard-dot--warn {
    background: #f59e0b;
    box-shadow: 0 0 6px rgba(245, 158, 11, 0.7);
}

.rs-guard-dot--alert {
    background: #ef4444;
    box-shadow: 0 0 6px rgba(239, 68, 68, 0.7);
}

.rs-guard-status-text {
    font-size: 13px;
    font-weight: 600;
    font-family: var(--aika-font-mono, ui-monospace, monospace);
    color: var(--aika-fg, #ede9e3);
    white-space: nowrap;
    overflow: hidden;
    text-overflow: ellipsis;
}

.rs-guard-detail {
    font-size: 11px;
    font-family: var(--aika-font-mono, ui-monospace, monospace);
    color: var(--aika-fg-muted, #948f88);
    line-height: 1.35;
    word-break: break-word;
}

.rs-guard-controls {
    display: flex;
    align-items: center;
    justify-content: space-between;
    gap: 8px;
    padding-top: 8px;
    border-top: 1px solid rgba(255, 255, 255, 0.06);
}

.rs-inline-label {
    font-size: 11px;
    color: var(--aika-fg-muted, #948f88);
    white-space: nowrap;
}

.rs-inline-input-wrap {
    display: inline-flex;
    align-items: center;
    gap: 5px;
}

.rs-inline-input {
    width: 70px;
    height: 26px;
    padding: 0 8px;
    box-sizing: border-box;
    border-radius: 6px;
    border: 1px solid rgba(255, 255, 255, 0.14);
    background: var(--aika-bg-raised, #161514);
    color: var(--aika-fg, #ede9e3);
    font-family: var(--aika-font-mono, ui-monospace, monospace);
    font-size: 11.5px;
    font-weight: 600;
    text-align: right;
    outline: none;
    transition: border-color 140ms ease, box-shadow 140ms ease;
}

.rs-inline-input:focus {
    border-color: var(--aika-accent, #8b7ff0);
    box-shadow: 0 0 0 2px rgba(139, 127, 240, 0.22);
}

.rs-inline-unit {
    font-size: 10.5px;
    font-family: var(--aika-font-mono, ui-monospace, monospace);
    color: var(--aika-fg-subtle, rgba(237, 233, 227, 0.56));
}

.rs-footer-bar {
    display: flex;
    align-items: center;
    justify-content: space-between;
    gap: 10px;
    flex-wrap: wrap;
    font-size: 11px;
    font-family: var(--aika-font-mono, ui-monospace, monospace);
    color: var(--aika-fg-subtle, rgba(237, 233, 227, 0.52));
}

.rs-spin {
    animation: rs-rotate 0.8s linear infinite;
}

@keyframes rs-rotate {
    to { transform: rotate(360deg); }
}

.rs-settings-note {
    font-size: 12px;
    opacity: 0.8;
    line-height: 1.45;
}
`;

export function injectStyles(doc: Document, extraCss = ''): void {
    const fullCss = extraCss ? `${RS_CSS}\n${extraCss}` : RS_CSS;
    let styleEl = doc.getElementById(STYLE_ID) as HTMLStyleElement | null;
    if (!styleEl) {
        styleEl = doc.createElement('style');
        styleEl.id = STYLE_ID;
        (doc.head ?? doc.documentElement).appendChild(styleEl);
    }
    if (styleEl.textContent !== fullCss) {
        styleEl.textContent = fullCss;
    }
}
