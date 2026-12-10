import AsyncStorage from '@react-native-async-storage/async-storage';

export interface WidgetMomentPayload {
  id: string;
  senderName: string;
  caption: string;
  imageUrl: string;
  createdAt: string;
}

const WIDGET_STORAGE_KEY = 'locket_widget_latest';

export async function saveLatestWidgetMoment(payload: WidgetMomentPayload | null): Promise<void> {
  if (!payload) {
    await AsyncStorage.removeItem(WIDGET_STORAGE_KEY);
    return;
  }
  await AsyncStorage.setItem(WIDGET_STORAGE_KEY, JSON.stringify(payload));
}

export async function loadLatestWidgetMoment(): Promise<WidgetMomentPayload | null> {
  try {
    const raw = await AsyncStorage.getItem(WIDGET_STORAGE_KEY);
    if (!raw) return null;
    const parsed = JSON.parse(raw) as Partial<WidgetMomentPayload>;
    if (!parsed.imageUrl || !parsed.senderName) return null;
    return {
      id: parsed.id ?? 'latest',
      senderName: parsed.senderName,
      caption: parsed.caption ?? '',
      imageUrl: parsed.imageUrl,
      createdAt: parsed.createdAt ?? '',
    };
  } catch {
    return null;
  }
}
