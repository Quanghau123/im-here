import React from 'react';
import { FlexWidget, ImageWidget, OverlapWidget, TextWidget } from 'react-native-android-widget';
import type { WidgetMomentPayload } from './widgetStorage.ts';

interface LocketWidgetProps {
  moment: WidgetMomentPayload | null;
  width?: number;
  height?: number;
}

export function LocketWidget({ moment, width = 200, height = 200 }: LocketWidgetProps) {
  if (!moment) {
    return (
      <FlexWidget
        style={{
          height: 'match_parent',
          width: 'match_parent',
          backgroundColor: '#1C1A2E',
          borderRadius: 24,
          padding: 16,
          justifyContent: 'center',
          alignItems: 'center',
        }}
        clickAction="OPEN_APP"
      >
        <TextWidget
          text="imin · Bạn bè"
          style={{ fontSize: 16, fontWeight: '700', color: '#F7F2FF' }}
        />
        <TextWidget
          text="Mở app để kết bạn và nhận ảnh mới"
          style={{ fontSize: 12, color: '#C8C2DF', marginTop: 6, textAlign: 'center' }}
        />
      </FlexWidget>
    );
  }

  const timeLabel = (() => {
    try {
      const d = new Date(moment.createdAt);
      const h = d.getHours();
      const m = String(d.getMinutes()).padStart(2, '0');
      return `${h}:${m}`;
    } catch {
      return '';
    }
  })();

  return (
    <OverlapWidget
      style={{
        height: 'match_parent',
        width: 'match_parent',
        borderRadius: 24,
        backgroundColor: '#1C1A2E',
      }}
      clickAction="OPEN_APP"
    >
      <ImageWidget
        image={moment.imageUrl as `https://${string}`}
        imageWidth={Math.max(120, Math.round(width))}
        imageHeight={Math.max(120, Math.round(height))}
        radius={24}
        style={{ width: 'match_parent', height: 'match_parent' }}
      />
      <FlexWidget
        style={{
          width: 'match_parent',
          height: 'match_parent',
          justifyContent: 'space-between',
          padding: 12,
        }}
      >
        <FlexWidget style={{ width: 'match_parent', alignItems: 'flex-start' }}>
          <FlexWidget
            style={{
              backgroundColor: '#00000088',
              borderRadius: 12,
              paddingHorizontal: 8,
              paddingVertical: 4,
            }}
          >
            <TextWidget
              text={timeLabel ? `${moment.senderName} · ${timeLabel}` : moment.senderName}
              style={{ fontSize: 12, fontWeight: '700', color: '#FFFFFF' }}
              maxLines={1}
            />
          </FlexWidget>
        </FlexWidget>

        {moment.caption ? (
          <FlexWidget style={{ width: 'match_parent', alignItems: 'center' }}>
            <FlexWidget
              style={{
                backgroundColor: '#00000099',
                borderRadius: 12,
                paddingHorizontal: 10,
                paddingVertical: 6,
              }}
            >
              <TextWidget
                text={moment.caption}
                style={{ fontSize: 12, fontWeight: '600', color: '#FFFFFF' }}
                maxLines={2}
              />
            </FlexWidget>
          </FlexWidget>
        ) : (
          <FlexWidget style={{ height: 1 }} />
        )}
      </FlexWidget>
    </OverlapWidget>
  );
}
