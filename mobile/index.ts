import { registerRootComponent } from 'expo';
import { Platform } from 'react-native';
import { registerWidgetTaskHandler } from 'react-native-android-widget';
import App from './App';
import { widgetTaskHandler } from './src/widget/widgetTaskHandler.tsx';

if (Platform.OS === 'android') {
  registerWidgetTaskHandler(widgetTaskHandler);
}

registerRootComponent(App);
