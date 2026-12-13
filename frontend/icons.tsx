import * as React from 'react';
import { RigGuardId } from './types';

export const RigShieldIcon: React.FC<{ size?: number; tone?: 'ok' | 'warn' | 'alert' }> = ({
    size = 19,
    tone = 'ok',
}) => {
    const uid = React.useId().replace(/:/g, '');
    const metalId = `rs-sh-m-${uid}`;
    const accentId = `rs-sh-a-${uid}`;
    return (
        <svg width={size} height={size} viewBox="0 0 24 24" fill="none" aria-hidden="true">
            <defs>
                <linearGradient id={metalId} x1="4" y1="3" x2="20" y2="21" gradientUnits="userSpaceOnUse">
                    <stop offset="0%" stopColor="#f8fafc" />
                    <stop offset="55%" stopColor="#cbd5e1" />
                    <stop offset="100%" stopColor="#94a3b8" />
                </linearGradient>
                <linearGradient id={accentId} x1="5" y1="4" x2="19" y2="20" gradientUnits="userSpaceOnUse">
                    {tone === 'ok' ? (
                        <>
                            <stop offset="0%" stopColor="#34d399" />
                            <stop offset="100%" stopColor="#06b6d4" />
                        </>
                    ) : tone === 'warn' ? (
                        <>
                            <stop offset="0%" stopColor="#fbbf24" />
                            <stop offset="100%" stopColor="#f59e0b" />
                        </>
                    ) : (
                        <>
                            <stop offset="0%" stopColor="#fb7185" />
                            <stop offset="100%" stopColor="#ef4444" />
                        </>
                    )}
                </linearGradient>
            </defs>
            <path
                d="M12 2.8L4.5 5.8v5.5c0 5.1 3.2 9.4 7.5 10.8 4.3-1.4 7.5-5.7 7.5-10.8V5.8L12 2.8z"
                fill={`url(#${accentId})`}
                fillOpacity="0.18"
                stroke={`url(#${metalId})`}
                strokeWidth="1.65"
                strokeLinejoin="round"
            />
            {tone === 'ok' ? (
                <path
                    d="M8.7 12.1l2.2 2.3 4.6-4.7"
                    stroke={`url(#${accentId})`}
                    strokeWidth="2.1"
                    strokeLinecap="round"
                    strokeLinejoin="round"
                />
            ) : (
                <path
                    d="M12 8.1v4.7M12 15.8v.4"
                    stroke={`url(#${accentId})`}
                    strokeWidth="2.2"
                    strokeLinecap="round"
                />
            )}
        </svg>
    );
};

export const RefreshIcon: React.FC<{ spinning?: boolean }> = ({ spinning }) => (
    <svg
        width="14"
        height="14"
        viewBox="0 0 24 24"
        fill="none"
        stroke="currentColor"
        strokeWidth="2"
        strokeLinecap="round"
        strokeLinejoin="round"
        className={spinning ? 'rs-spin' : undefined}
        aria-hidden="true"
    >
        <path d="M21 12a9 9 0 1 1-2.64-6.36" />
        <polyline points="21 3 21 9 15 9" />
    </svg>
);

export const PluginNavIcon: React.FC = () => (
    <svg viewBox="0 0 24 24" width="18" height="18" fill="currentColor" aria-hidden="true">
        <path d="M12 2L4 5v6.09c0 5.05 3.41 9.76 8 10.91 4.59-1.15 8-5.86 8-10.91V5l-8-3zm-1 13l-3.5-3.5 1.41-1.41L11 12.17l4.59-4.59L17 9l-6 6z" />
    </svg>
);

export const GuardGlyphIcon: React.FC<{ id: RigGuardId; size?: number }> = ({ id, size = 15 }) => {
    switch (id) {
        case 'ddr5_xmp':
            return (
                <svg width={size} height={size} viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="1.8" strokeLinecap="round" strokeLinejoin="round" aria-hidden="true">
                    <rect x="3" y="7" width="18" height="8" rx="1.5" />
                    <path d="M7 15v3M10.5 15v3M13.5 15v3M17 15v3M7 10.5h2M11 10.5h2M15 10.5h2" />
                </svg>
            );
        case 'afterburner_rtss':
            return (
                <svg width={size} height={size} viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="1.8" strokeLinecap="round" strokeLinejoin="round" aria-hidden="true">
                    <path d="M12 20a8 8 0 1 0-8-8" />
                    <path d="M12 12l4-4" />
                    <circle cx="12" cy="12" r="1.5" fill="currentColor" />
                    <path d="M4 17h5" />
                </svg>
            );
        case 'rebar':
            return (
                <svg width={size} height={size} viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="1.8" strokeLinecap="round" strokeLinejoin="round" aria-hidden="true">
                    <rect x="3" y="6" width="18" height="10" rx="2" />
                    <path d="M7 16v3M11 16v3M15 16v3M7 11h10" />
                </svg>
            );
        case 'hags':
            return (
                <svg width={size} height={size} viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="1.8" strokeLinecap="round" strokeLinejoin="round" aria-hidden="true">
                    <rect x="6" y="6" width="12" height="12" rx="2" />
                    <path d="M9 2v4M15 2v4M9 18v4M15 18v4M2 9h4M2 15h4M18 9h4M18 15h4" />
                </svg>
            );
        case 'display_refresh_vrr':
            return (
                <svg width={size} height={size} viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="1.8" strokeLinecap="round" strokeLinejoin="round" aria-hidden="true">
                    <rect x="3" y="4" width="18" height="12" rx="2" />
                    <path d="M8 20h8M12 16v4M8.5 10l2-2.5L13 12l2.5-3" />
                </svg>
            );
        case 'game_mode_windowed':
            return (
                <svg width={size} height={size} viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="1.8" strokeLinecap="round" strokeLinejoin="round" aria-hidden="true">
                    <rect x="3" y="5" width="18" height="14" rx="2.5" />
                    <path d="M7 12h4M9 10v4M15 11h.01M17 13h.01" />
                </svg>
            );
        case 'nvidia_driver_pcie':
            return (
                <svg width={size} height={size} viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="1.8" strokeLinecap="round" strokeLinejoin="round" aria-hidden="true">
                    <path d="M13 2L4.5 13h6.5l-1 9 9.5-12h-6.5l0-8z" />
                </svg>
            );
        case 'power_plan':
            return (
                <svg width={size} height={size} viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="1.8" strokeLinecap="round" strokeLinejoin="round" aria-hidden="true">
                    <path d="M18.36 6.64a9 9 0 1 1-12.73 0" />
                    <line x1="12" y1="2" x2="12" y2="12" />
                </svg>
            );
        case 'drive_space':
            return (
                <svg width={size} height={size} viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="1.8" strokeLinecap="round" strokeLinejoin="round" aria-hidden="true">
                    <rect x="3" y="5" width="18" height="14" rx="2.5" />
                    <path d="M3 13h18" />
                    <circle cx="17" cy="16" r="1" fill="currentColor" stroke="none" />
                </svg>
            );
    }
};
