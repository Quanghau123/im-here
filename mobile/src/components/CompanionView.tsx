import React from 'react';
import { View } from 'react-native';
import Svg, { Circle, Defs, Ellipse, LinearGradient, Path, Stop } from 'react-native-svg';
import { type SkyFrame, skyTokens } from '../core/sky.ts';
import type { CompanionKind } from '../services/attendanceStore.tsx';

export type CompanionMood = 'waiting' | 'happy' | 'joy' | 'sleeping';

interface CompanionViewProps {
  sky: SkyFrame;
  kind: CompanionKind;
  mood: CompanionMood;
  size?: number;
  hasCrown?: boolean;
  isPerched?: boolean;
}

export function CompanionView({
  sky,
  kind,
  mood,
  size = 44,
  hasCrown = false,
  isPerched = false,
}: CompanionViewProps) {
  if (kind === 'off') return null;

  const tokens = skyTokens(sky);
  const width = size;
  const height = size * (60 / 64);
  const isCloud = kind === 'cloud';

  return (
    <View style={{ width, height }} pointerEvents="none">
      <Svg width={width} height={height} viewBox="0 0 64 60">
        <Defs>
          <LinearGradient id="companionBody" x1="0%" y1="0%" x2="0%" y2="100%">
            <Stop offset="0%" stopColor={isCloud ? tokens.cloudBuddyTop : tokens.companionTop} />
            <Stop offset="100%" stopColor={isCloud ? tokens.cloudBuddyBottom : tokens.companionBottom} />
          </LinearGradient>
        </Defs>

        {hasCrown ? (
          <Path
            d="M 22.5 13.5 L 25.5 6.5 L 32 10.8 L 38.5 6.5 L 41.5 13.5 Z"
            fill="#FFB84D"
            stroke="#D97A18"
            strokeWidth="1.2"
            strokeLinejoin="round"
          />
        ) : !isCloud && sky === 'night' ? (
          <Path
            d="M 34 3.5 A 4.6 4.6 0 1 0 36 10.8 A 3.9 3.9 0 1 1 34 3.5 Z"
            fill={tokens.companionTopAccent}
          />
        ) : !isCloud ? (
          <Circle cx="32" cy="8.5" r="3.4" fill={tokens.companionTopAccent} />
        ) : null}

        {isCloud ? (
          <Path
            d="M 20.5 52 H 43.5 C 48.8 52 53 47.7 53 42.5 C 53 38.3 50.2 34.8 46.4 33.6 C 47.4 31.6 47.8 29.2 47 26.8 C 45.7 22.6 42.1 19.6 37.8 19 C 35.8 15.4 32 13 27.6 13 C 21.2 13 16 18.1 16 24.5 C 16 25.3 16.1 26.1 16.3 26.8 C 12.6 28.4 10 32.1 10 36.4 C 10 41.6 14 45.9 19 46.5 C 19.4 49.6 19.9 52 20.5 52 Z"
            fill="url(#companionBody)"
            stroke={tokens.companionStroke}
            strokeWidth="1.5"
          />
        ) : (
          <Path
            d="M 12 36 C 12 22.5 21 13 32 13 C 43 13 52 22.5 52 36 C 52 46.5 44.5 52 32 52 C 19.5 52 12 46.5 12 36 Z"
            fill="url(#companionBody)"
            stroke={tokens.companionStroke}
            strokeWidth="1.5"
          />
        )}

        <Ellipse cx="18.5" cy="35.5" rx="3.4" ry="2.1" fill={tokens.companionBlush} />
        <Ellipse cx="45.5" cy="35.5" rx="3.4" ry="2.1" fill={tokens.companionBlush} />

        {mood === 'joy' ? (
          <>
            <Path d="M 21 31.2 Q 24 27.6 27 31.2" fill="none" stroke="#1C1A2E" strokeWidth="2.4" strokeLinecap="round" />
            <Path d="M 37 31.2 Q 40 27.6 43 31.2" fill="none" stroke="#1C1A2E" strokeWidth="2.4" strokeLinecap="round" />
          </>
        ) : mood === 'sleeping' ? (
          <>
            <Path d="M 21 30.2 Q 24 33.4 27 30.2" fill="none" stroke="#1C1A2E" strokeWidth="2.1" strokeLinecap="round" />
            <Path d="M 37 30.2 Q 40 33.4 43 30.2" fill="none" stroke="#1C1A2E" strokeWidth="2.1" strokeLinecap="round" />
          </>
        ) : (
          <>
            <Circle cx="24" cy="30.2" r="2.65" fill="#1C1A2E" />
            <Circle cx="40" cy="30.2" r="2.65" fill="#1C1A2E" />
            <Circle cx="24.9" cy="29.2" r="0.9" fill="#FFFFFF" />
            <Circle cx="40.9" cy="29.2" r="0.9" fill="#FFFFFF" />
          </>
        )}

        {mood === 'sleeping' ? (
          <Ellipse cx="32" cy="36.2" rx="1.5" ry="1.1" fill="rgba(28,26,46,0.72)" />
        ) : mood === 'waiting' ? (
          <Path d="M 29.5 36.2 Q 32 38.4 34.5 36.2" fill="none" stroke="#1C1A2E" strokeWidth="2.1" strokeLinecap="round" />
        ) : (
          <Path d="M 28.5 35.5 Q 32 39.2 35.5 35.5" fill="none" stroke="#1C1A2E" strokeWidth="2.2" strokeLinecap="round" />
        )}

        {isPerched ? (
          <>
            <Ellipse
              cx="19"
              cy="49.5"
              rx="6.2"
              ry="4"
              fill={tokens.companionTop}
              stroke={tokens.companionStroke}
              strokeWidth="1.3"
            />
            <Ellipse
              cx="45"
              cy="49.5"
              rx="6.2"
              ry="4"
              fill={tokens.companionTop}
              stroke={tokens.companionStroke}
              strokeWidth="1.3"
            />
          </>
        ) : null}
      </Svg>
    </View>
  );
}
