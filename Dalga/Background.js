(() => {
  if (location.hostname !== 'music.youtube.com' || window.top !== window) return;
  let active = null, attempted = false;
  function identify() {
    active = Array.from(document.querySelectorAll('video,audio')).find(m => !m.paused && !m.ended) || null;
    if (active && navigator.audioSession) {
      try { navigator.audioSession.type = 'playback'; } catch {}
    }
  }
  document.addEventListener('play', () => { if (!document.hidden) identify(); }, true);
  document.addEventListener('visibilitychange', () => {
    attempted = false;
    identify();
  });
  document.addEventListener('pause', e => {
    const m = e.target;
    if (!document.hidden || attempted || active !== m || m.ended || m.error || m.seeking) return;
    attempted = true;
    // Only retry near the transition to hidden, never on later lock-screen pauses.
    if (performance.now() - hiddenAt < 900) m.play().catch(() => {});
  }, true);
  let hiddenAt = -Infinity;
  document.addEventListener('visibilitychange', () => {
    hiddenAt = document.hidden ? performance.now() : -Infinity;
  }, true);
})();
