// Capture the browser's one-use prompt before Flutter starts.
let installPrompt;
let installed = false;
window.addEventListener('beforeinstallprompt', event => {
  event.preventDefault();
  installPrompt = event;
});
window.addEventListener('appinstalled', () => {
  installed = true;
  installPrompt = null;
});
window.antLifeInstalled = () => installed || navigator.standalone === true ||
  window.matchMedia('(display-mode: standalone)').matches;
window.antLifeInstall = async () => {
  if (!installPrompt) return false;
  const request = installPrompt;
  installPrompt = null;
  try {
    await request.prompt();
    const choice = await request.userChoice;
    installed = choice.outcome === 'accepted';
    return true;
  } catch {
    return false;
  }
};

window.addEventListener('flutter-first-frame', () => {
  document.getElementById('loading')?.remove();
}, { once: true });
setTimeout(() => {
  const status = document.getElementById('status');
  if (status) {
    status.textContent = 'Still loading? Check your connection or ';
    const retry = document.createElement('a');
    retry.href = location.href;
    retry.textContent = 'try again';
    status.append(retry);
  }
}, 25000);
