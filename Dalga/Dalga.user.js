// ==UserScript==
// @name         Dalğa
// @version      0.1.0
// @match        https://www.youtube.com/*
// @match        https://m.youtube.com/*
// @match        https://music.youtube.com/*
// @match        https://youtube.com/*
// @run-at       document-start
// @grant        none
// ==/UserScript==
(() => {
  'use strict';
  if (window.top !== window || !['youtube.com','m.youtube.com','www.youtube.com','music.youtube.com'].includes(location.hostname)) return;
  const style = document.createElement('style');
  style.textContent = `
    ytd-ad-slot-renderer, ytm-ad-slot-renderer, ytd-display-ad-renderer,
    ytd-promoted-video-renderer, ytm-promoted-sparkles-web-renderer,
    ytd-promoted-sparkles-web-renderer, ytmusic-mealbar-promo-renderer,
    ytmusic-promoted-sparkles-web-renderer, #masthead-ad, #player-ads,
    ytd-rich-item-renderer:has(ytd-ad-slot-renderer) {display:none!important}
  `;
  const mount = () => document.documentElement.appendChild(style);
  if (document.documentElement) mount();
  else document.addEventListener('DOMContentLoaded', mount, {once:true});
  const seen = new WeakMap();
  function tick() {
    for (const player of document.querySelectorAll('.html5-video-player.ad-showing, #movie_player.ad-interrupting')) {
      const skip = player.querySelector('.ytp-skip-ad-button, .ytp-ad-skip-button, .ytp-ad-skip-button-modern, button.ytp-ad-skip-button-slot');
      if (skip && !skip.disabled && skip.getClientRects().length) {
        skip.click();
        continue;
      }
      const video = player.querySelector('video');
      if (!video || video.paused || video.seeking || !Number.isFinite(video.duration) ||
          video.duration <= 0 || video.duration > 120 || video.currentTime >= video.duration - .15) continue;
      const key = video.currentSrc + ':' + video.duration;
      if (seen.get(video) === key) continue;
      try {
        video.currentTime = video.duration - .1;
        seen.set(video,key);
      } catch {}
    }
  }
  setInterval(tick, 350);
})();
