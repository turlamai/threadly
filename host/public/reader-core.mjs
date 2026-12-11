// Pure helpers shared by the real renderer and offline tests.
export const FORUM = "https://racket.discourse.group";
export function forumURL(value) {
  if (typeof value !== "string" || !value.trim()) return null;
  try {
    const url = new URL(value, FORUM + "/");
    if (!["https:", "http:"].includes(url.protocol) || url.username || url.password) return null;
    return url;
  } catch { return null; }
}
export function topicTarget(value) {
  const url = forumURL(value);
  if (!url || url.origin !== FORUM) return null;
  const match = url.pathname.match(/^\/t\/(\d+)(?:\/(\d+))?\/?$/) || url.pathname.match(/^\/t\/[^/]+\/(\d+)(?:\/(\d+))?\/?$/);
  return match ? {id:match[1], post:match[2] ? Number(match[2]) : null} : null;
}
export function imageURL(value) {
  const url = forumURL(value);
  return url && url.origin === FORUM ? url.href : null;
}
export function requestEpoch() {
  let generation = 0;
  return {next: () => ++generation, current: n => n === generation};
}
export function stamp(value, now = Date.now()) {
  const date = new Date(value);
  if (!value || !Number.isFinite(date.valueOf())) return "";
  const hours = Math.max(0, Math.floor((now - date.valueOf()) / 3600000));
  return hours < 24 ? hours + "h" : hours < 168 ? Math.floor(hours/24) + "d" : date.toLocaleDateString();
}
