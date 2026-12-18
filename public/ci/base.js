window.CIExtras ||= {}
if (location.pathname.startsWith('/app') && 'serviceWorker' in navigator) {
  navigator.serviceWorker.register('/app/sw.js', { scope: '/app/' }).catch(() => {})
}
