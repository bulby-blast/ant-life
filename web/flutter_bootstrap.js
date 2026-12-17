{{flutter_js}}
{{flutter_build_config}}

_flutter.loader.load();
if ('serviceWorker' in navigator &&
    _flutter.buildConfig.builds.some(build => build.mainJsPath === 'main.dart.js')) {
  navigator.serviceWorker.register('ant-worker.js').catch(() => {
    // Browsers without service workers can still run the game online.
  });
}
