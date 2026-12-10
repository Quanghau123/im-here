export type SkyFrame = 'dawn' | 'day' | 'dusk' | 'night';
export type SkyMode = 'auto' | SkyFrame;

export const SKY_MODE_OPTIONS: { value: SkyMode; title: string }[] = [
  { value: 'auto', title: 'Tự động' },
  { value: 'dawn', title: 'Sáng sớm' },
  { value: 'day', title: 'Ban ngày' },
  { value: 'dusk', title: 'Hoàng hôn' },
  { value: 'night', title: 'Đêm' },
];

export function skyForHour(hour: number): SkyFrame {
  if (hour >= 5 && hour < 10) return 'dawn';
  if (hour >= 10 && hour < 16) return 'day';
  if (hour >= 16 && hour < 19) return 'dusk';
  return 'night';
}

export function currentSky(mode: SkyMode, date: Date): SkyFrame {
  return mode === 'auto' ? skyForHour(date.getHours()) : mode;
}

export function skyTitle(sky: SkyFrame): string {
  switch (sky) {
    case 'dawn':
      return 'Sáng sớm';
    case 'day':
      return 'Ban ngày';
    case 'dusk':
      return 'Hoàng hôn';
    case 'night':
      return 'Đêm';
  }
}

export function skyGreeting(sky: SkyFrame): string {
  switch (sky) {
    case 'dawn':
      return 'Sáng sớm dịu nhẹ';
    case 'day':
      return 'Nắng chiều dịu';
    case 'dusk':
      return 'Hoàng hôn êm ả';
    case 'night':
      return 'Đêm yên tĩnh';
  }
}

export function settingsStatusText(sky: SkyFrame, mode: SkyMode): string {
  const suffix = mode === 'auto' ? 'Tự động' : 'Cố định';
  return `${skyTitle(sky)} · ${suffix}`;
}

const SKY_HEXES: Record<SkyFrame, [string, string, string]> = {
  dawn: ['#9EB3ED', '#FFCCA3', '#FFEBD6'],
  day: ['#7DB8F2', '#D6E9F7', '#FAF3EA'],
  dusk: ['#A796DB', '#F8A68E', '#FFBF8C'],
  night: ['#0E1230', '#272A63', '#2A2558'],
};

const TRANSITIONS: { boundaryMinute: number; from: SkyFrame; to: SkyFrame }[] = [
  { boundaryMinute: 5 * 60, from: 'night', to: 'dawn' },
  { boundaryMinute: 10 * 60, from: 'dawn', to: 'day' },
  { boundaryMinute: 16 * 60, from: 'day', to: 'dusk' },
  { boundaryMinute: 19 * 60, from: 'dusk', to: 'night' },
];

const BLEND_WINDOW_MINUTES = 45;

function hexToRgb(hex: string): [number, number, number] {
  const clean = hex.replace('#', '');
  const n = parseInt(clean, 16);
  return [(n >> 16) & 0xff, (n >> 8) & 0xff, n & 0xff];
}

function rgbToHex(r: number, g: number, b: number): string {
  const toHex = (v: number) => Math.round(Math.min(255, Math.max(0, v))).toString(16).padStart(2, '0');
  return `#${toHex(r)}${toHex(g)}${toHex(b)}`;
}

export function skyGradientColors(mode: SkyMode, date: Date): [string, string, string] {
  if (mode !== 'auto') return SKY_HEXES[mode];

  const minuteOfDay = date.getHours() * 60 + date.getMinutes();
  const halfWindow = BLEND_WINDOW_MINUTES / 2;

  for (const tr of TRANSITIONS) {
    const delta = minuteOfDay - tr.boundaryMinute;
    if (Math.abs(delta) < halfWindow) {
      const rawT = (delta + halfWindow) / BLEND_WINDOW_MINUTES;
      const t = rawT * rawT * (3 - 2 * rawT);
      const fromCols = SKY_HEXES[tr.from];
      const toCols = SKY_HEXES[tr.to];
      return [0, 1, 2].map((i) => {
        const a = hexToRgb(fromCols[i]);
        const b = hexToRgb(toCols[i]);
        return rgbToHex(a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t);
      }) as [string, string, string];
    }
  }

  return SKY_HEXES[skyForHour(date.getHours())];
}

export interface SkyTokens {
  isDark: boolean;
  ink: string;
  inkSecondary: string;
  inkInverse: string;
  accent: string;
  accentLight: string;
  accentText: string;
  accentRingFill: string;
  track: string;
  tick: string;
  surface: string;
  glassCard: string;
  glassBorder: string;
  softCardSurface: string;
  softCardBorder: string;
  viewfinderBg: string;
  viewfinderBorder: string;
  companionTop: string;
  companionBottom: string;
  companionStroke: string;
  companionBlush: string;
  companionTopAccent: string;
  cloudBuddyTop: string;
  cloudBuddyBottom: string;
  sunCore: string;
  sunGlow: string;
  horizonGlow: string;
}

export function skyTokens(sky: SkyFrame): SkyTokens {
  const isDark = sky === 'night';
  const ink = isDark ? '#F7F2FF' : '#1C1A2E';
  return {
    isDark,
    ink,
    inkSecondary: isDark ? 'rgba(247, 242, 255, 0.8)' : 'rgba(28, 26, 46, 0.8)',
    inkInverse: isDark ? '#1C1A2E' : '#F7F2FF',
    accent: '#F26B33',
    accentLight: '#F5894E',
    accentText: isDark ? '#FFAD85' : '#8E2C06',
    accentRingFill: isDark ? 'rgba(242, 107, 51, 0.22)' : 'rgba(242, 107, 51, 0.14)',
    track: isDark ? 'rgba(247, 242, 255, 0.18)' : 'rgba(28, 26, 46, 0.12)',
    tick: isDark ? 'rgba(247, 242, 255, 0.42)' : 'rgba(28, 26, 46, 0.34)',
    surface: isDark ? 'rgba(255, 255, 255, 0.09)' : 'rgba(255, 255, 255, 0.55)',
    glassCard: isDark ? 'rgba(255, 255, 255, 0.10)' : 'rgba(255, 255, 255, 0.44)',
    glassBorder: isDark ? 'rgba(255, 255, 255, 0.18)' : 'rgba(255, 255, 255, 0.65)',
    softCardSurface: isDark ? 'rgba(255, 255, 255, 0.07)' : 'rgba(255, 255, 255, 0.34)',
    softCardBorder: isDark ? 'rgba(255, 255, 255, 0.14)' : 'rgba(255, 255, 255, 0.50)',
    viewfinderBg: isDark ? 'rgba(255, 255, 255, 0.10)' : '#252038',
    viewfinderBorder: isDark ? 'rgba(255, 255, 255, 0.18)' : 'rgba(255, 255, 255, 0.12)',
    companionTop:
      sky === 'dawn'
        ? '#FFF8EC'
        : sky === 'day'
          ? '#FFF8E8'
          : sky === 'dusk'
            ? '#FFF0E4'
            : '#EAE6FF',
    companionBottom:
      sky === 'dawn'
        ? '#FFD0A8'
        : sky === 'day'
          ? '#FFC896'
          : sky === 'dusk'
            ? '#F9B096'
            : '#B0ABFA',
    companionStroke: isDark ? 'rgba(255,255,255,0.45)' : 'rgba(242,107,51,0.28)',
    companionBlush: isDark ? 'rgba(255,158,181,0.42)' : 'rgba(242,107,51,0.34)',
    companionTopAccent: isDark ? '#FFE09E' : 'rgba(242,107,51,0.88)',
    cloudBuddyTop: isDark ? '#F2F0FF' : '#FFFFFF',
    cloudBuddyBottom:
      sky === 'dawn'
        ? '#F4DCEB'
        : sky === 'day'
          ? '#CFE6FF'
          : sky === 'dusk'
            ? '#F6D5D0'
            : '#C4C0F2',
    sunCore:
      sky === 'dawn'
        ? '#FFFDF2'
        : sky === 'day'
          ? '#FFFDF4'
          : sky === 'dusk'
            ? '#FFE7BA'
            : '#F4F1FF',
    sunGlow:
      sky === 'dawn'
        ? '#FFD8A8'
        : sky === 'day'
          ? '#FFE8B9'
          : sky === 'dusk'
            ? '#F8A68E'
            : '#A2A8F5',
    horizonGlow:
      sky === 'dawn'
        ? '#FFCEA6'
        : sky === 'day'
          ? '#FFD6AE'
          : sky === 'dusk'
            ? '#FFB385'
            : '#7260C4',
  };
}
