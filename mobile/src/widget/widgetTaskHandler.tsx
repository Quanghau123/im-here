import React from 'react';
import { Platform } from 'react-native';
import { requestWidgetUpdate, type WidgetTaskHandlerProps } from 'react-native-android-widget';
import { LocketWidget } from './LocketWidget.tsx';
import { loadLatestWidgetMoment, saveLatestWidgetMoment, type WidgetMomentPayload } from './widgetStorage.ts';

export async function widgetTaskHandler(props: WidgetTaskHandlerProps) {
  const { widgetAction, widgetInfo, renderWidget } = props;
  if (
    widgetAction === 'WIDGET_ADDED' ||
    widgetAction === 'WIDGET_UPDATE' ||
    widgetAction === 'WIDGET_RESIZED'
  ) {
    const moment = await loadLatestWidgetMoment();
    renderWidget(<LocketWidget moment={moment} width={widgetInfo.width} height={widgetInfo.height} />);
  }
}

export async function syncLatestMomentToWidget(payload: WidgetMomentPayload | null): Promise<void> {
  await saveLatestWidgetMoment(payload);
  if (Platform.OS !== 'android') return;
  try {
    await requestWidgetUpdate({
      widgetName: 'LocketMoment',
      renderWidget: (info) => <LocketWidget moment={payload} width={info.width} height={info.height} />,
    });
  } catch {
    // Ignore when widget is not pinned yet or running outside Android native build.
  }
}
