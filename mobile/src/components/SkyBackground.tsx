import { LinearGradient } from 'expo-linear-gradient';
import React, { useMemo } from 'react';
import { StyleSheet, View } from 'react-native';
import Svg, { Circle, Defs, Ellipse, Line, Path, RadialGradient, Stop } from 'react-native-svg';
import { currentSky, skyGradientColors, skyTokens, type SkyMode } from '../core/sky.ts';

interface SkyBackgroundProps {
  mode: SkyMode;
  now: Date;
  streakCount?: number;
}

const STARS = [
  { x: 0.14, y: 0.12, r: 1.4, warm: false },
  { x: 0.28, y: 0.08, r: 1.8, warm: true },
  { x: 0.42, y: 0.15, r: 1.2, warm: false },
  { x: 0.56, y: 0.09, r: 1.6, warm: false },
  { x: 0.72, y: 0.14, r: 1.5, warm: true },
  { x: 0.85, y: 0.10, r: 1.9, warm: false },
  { x: 0.22, y: 0.24, r: 1.3, warm: false },
  { x: 0.64, y: 0.22, r: 1.4, warm: true },
  { x: 0.88, y: 0.25, r: 1.2, warm: false },
];

export function SkyBackground({ mode, now, streakCount = 0 }: SkyBackgroundProps) {
  const sky = currentSky(mode, now);
  const tokens = skyTokens(sky);
  const colors = useMemo(() => skyGradientColors(mode, now), [mode, now]);

  const hour = mode === 'auto' ? now.getHours() + now.getMinutes() / 60 : sky === 'dawn' ? 7.5 : sky === 'day' ? 13.5 : sky === 'dusk' ? 17.5 : 22;
  const dayProgress = Math.min(1, Math.max(0, (hour - 5) / 14));
  const sunX = 12 + dayProgress * 76;
  const sunY = 26 - Math.sin(dayProgress * Math.PI) * 14;
  const constellationStars = Math.min(Math.max(streakCount, 0), 7);

  return (
    <View style={StyleSheet.absoluteFill} pointerEvents="none">
      <LinearGradient colors={colors} style={StyleSheet.absoluteFill} start={{ x: 0.2, y: 0 }} end={{ x: 0.8, y: 1 }} />
      <Svg width="100%" height="100%" viewBox="0 0 100 100" preserveAspectRatio="none" style={StyleSheet.absoluteFill}>
        <Defs>
          <RadialGradient id="sunGlow" cx="50%" cy="50%" r="50%">
            <Stop offset="0%" stopColor={tokens.sunGlow} stopOpacity="0.45" />
            <Stop offset="100%" stopColor={tokens.sunGlow} stopOpacity="0" />
          </RadialGradient>
          <RadialGradient id="horizonGlow" cx="50%" cy="100%" r="70%">
            <Stop offset="0%" stopColor={tokens.horizonGlow} stopOpacity="0.22" />
            <Stop offset="100%" stopColor={tokens.horizonGlow} stopOpacity="0" />
          </RadialGradient>
        </Defs>

        <Ellipse cx="50" cy="96" rx="70" ry="30" fill="url(#horizonGlow)" />

        {sky !== 'night' ? (
          <>
            <Circle cx={sunX} cy={sunY} r="20" fill="url(#sunGlow)" />
            <Circle cx={sunX} cy={sunY} r="4.2" fill={tokens.sunCore} opacity="0.82" />
            <Ellipse cx="24" cy="22" rx="16" ry="4.5" fill="#FFFFFF" opacity="0.12" />
            <Ellipse cx="74" cy="30" rx="18" ry="5" fill="#FFFFFF" opacity="0.10" />
          </>
        ) : (
          <>
            <Circle cx="78" cy="18" r="14" fill="url(#sunGlow)" />
            <Path
              d="M 79 13 A 5.2 5.2 0 1 0 83 21.5 A 4.3 4.3 0 1 1 79 13 Z"
              fill="#F4F1FF"
              opacity="0.88"
            />
            {STARS.map((s, idx) => (
              <Circle
                key={idx}
                cx={s.x * 100}
                cy={s.y * 100}
                r={s.r * 0.36}
                fill={s.warm ? '#FFE6C8' : '#F5F2FF'}
                opacity={0.45 + (idx % 3) * 0.14}
              />
            ))}
            {constellationStars >= 2 &&
              Array.from({ length: constellationStars - 1 }).map((_, idx) => {
                const a = STARS[idx];
                const b = STARS[idx + 1];
                return (
                  <Line
                    key={`c-${idx}`}
                    x1={a.x * 100}
                    y1={a.y * 100}
                    x2={b.x * 100}
                    y2={b.y * 100}
                    stroke="#F5F2FF"
                    strokeWidth="0.22"
                    opacity="0.24"
                  />
                );
              })}
          </>
        )}
      </Svg>
    </View>
  );
}
