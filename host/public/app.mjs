import {FORUM, forumURL, topicTarget, imageURL, requestEpoch, stamp} from "./reader-core.mjs";

const $ = id => document.getElementById(id);
const view = $("view"), list = $("topics"), status = $("status");
const api = (name, body = {}) => window.glaze.api[name](body);
const elem = (tag, cls, text) => {
  const el = document.createElement(tag);
  if (cls) el.className = cls;
  if (text !== undefined) el.textContent = String(text);
  return el;
};
function button(label, fn, cls = "btn") {
  const el = elem("button", cls, label); el.type = "button";
  el.addEventListener("click", fn); return el;
}
function note(message) { status.textContent = message; }
const listEpoch = requestEpoch(), threadEpoch = requestEpoch();
let scope = {kind:"latest"}, current = null, categories = new Map(), rows = [], latestPage = 0;
let reading = Object.create(null);
let stateReady = false;
let pendingPositions = new Map(), saveTimer = null, saving = false;
function scheduleSave() {
  if (!stateReady || saveTimer !== null) return;
  saveTimer = setTimeout(() => { saveTimer = null; void flushPositions(); }, 250);
}
async function flushPositions() {
  if (!stateReady || saving) return;
  saving = true;
  try {
    for (const [id, position] of [...pendingPositions]) {
      try {
        await api("readerPosition",{id,...position});
        if (pendingPositions.get(id) === position) pendingPositions.delete(id);
      } catch {
        note("Reading position could not be saved. It will be retried after the next reading interaction.");
        return;
      }
    }
  } finally { saving = false; }
  if (pendingPositions.size) scheduleSave();
}
function remember() {
  if (!current?.ready) return;
  const posts = [...view.querySelectorAll(".post")];
  const bottom = view.getBoundingClientRect().bottom;
  const visible = posts.filter(p => p.getBoundingClientRect().top <= bottom);
  const reached = Number(visible.at(-1)?.dataset.number || 0);
  const old = reading[current.id] || {};
  const position = {scroll:Math.min(1000000000,Math.max(0,Math.round(view.scrollTop))), reached:Math.max(old.reached || 0,reached)};
  if (old.scroll !== position.scroll || old.reached !== position.reached) {
    reading[current.id] = position;
    pendingPositions.set(current.id,position);
  }
  if (pendingPositions.size) scheduleSave();
}
function renderTopics() {
  list.replaceChildren();
  if (!rows.length) list.append(elem("p","notice","Nothing here yet."));
  for (const topic of rows) {
    const row = button("", () => openThread(topic.id, topic.title), "row");
    row.setAttribute("aria-current",String(current?.id === topic.id));
    row.append(elem("div","title",topic.title));
    const meta = elem("div","meta");
    const cat = categories.get(topic.categoryId);
    if (cat) meta.append(elem("span","chip",cat.name));
    const count = topic.replyCount === undefined ? topic.postsCount : topic.replyCount;
    meta.append(elem("span","counts",String(count ?? 0) + (topic.replyCount === undefined ? " posts" : " replies")));
    const old = reading[topic.id];
    if (old && topic.postsCount > old.reached) meta.append(elem("span","pill",(topic.postsCount-old.reached)+" new"));
    const time = elem("span","rel",stamp(topic.lastPostedAt || topic.createdAt));
    time.title = topic.lastPostedAt || topic.createdAt || "";
    meta.append(time); row.append(meta); list.append(row);
  }
  if (scope.kind === "latest" && rows.length && latestPage < 100) {
    list.append(button("More topics",() => loadList(scope,false,true)));
  }
}
async function loadList(next, fresh = false, append = false) {
  const gen = listEpoch.next();
  scope = next;
  for (const item of $("categories").querySelectorAll("button")) {
    const active = next.kind === "latest" ? item.id === "latest" : next.kind === "category" && item.dataset.id === next.id;
    item.classList.toggle("active",active);
    if (active) item.setAttribute("aria-current","true"); else item.removeAttribute("aria-current");
  }
  $("scope").textContent = next.kind === "latest" ? "LATEST" : next.kind === "category" ? next.name : "SEARCH";
  if (!append) { latestPage = 0; rows = []; list.replaceChildren(elem("p","notice","Loading…")); }
  else list.lastElementChild.disabled = true;
  try {
    const page = append ? latestPage+1 : 0;
    const result = next.kind === "latest" ? await api("readerLatest",{page,fresh})
      : next.kind === "category" ? await api("readerCategory",{slug:next.slug,id:next.id})
      : await api("readerSearch",{q:next.q});
    if (!listEpoch.current(gen)) return;
    latestPage = page;
    const ids = new Set(rows.map(t => t.id));
    rows = append ? rows.concat(result.filter(t => !ids.has(t.id))) : result;
    renderTopics();
    if (append && !result.length) list.lastElementChild?.matches("button.btn") && list.lastElementChild.remove();
    if (next.kind === "latest" && rows.length && !current) document.title = "Threadly — Latest";
    note("Forum topics loaded.");
  } catch {
    if (!listEpoch.current(gen)) return;
    if (append) renderTopics();
    else list.replaceChildren(elem("p","notice","Could not load topics."));
    list.append(button("Retry",() => loadList(next,fresh,append)));
    note("Could not load topics. Check your connection.");
  }
}
function empty(message, detail) {
  const p = elem("div","placeholder"); p.append(elem("h1","",message),elem("p","",detail));
  view.replaceChildren(p); $("jump").hidden = true; return p;
}
function showLink(url) {
  const p = elem("p","notice","External link — copy into your browser:");
  const input = elem("input"); input.type = "text"; input.readOnly = true; input.value = url.href;
  p.append(input);
  const dismiss = button("Dismiss",() => p.remove());
  p.append(dismiss); view.prepend(p); input.focus(); input.select();
  note("External browser opening is not yet migrated.");
}
function follow(value) {
  const target = topicTarget(value);
  if (target) {
    if (current?.id === target.id && target.post) {
      const post = view.querySelector('[data-number="'+target.post+'"]');
      if (post) { post.scrollIntoView(); return; }
    }
    openThread(target.id,"Topic "+target.id,target.post);
    return;
  }
  const url = forumURL(value);
  if (url) showLink(url);
}
// Parse into an inert template, then rebuild from an allowlist. Never attach
// the parsed nodes or raw attributes. No script, SVG, styles, forms, iframes,
// remote navigation, event attributes, srcset, or arbitrary image hosts.
const tags = new Set("P DIV SPAN STRONG B EM I U S DEL INS SMALL SUB SUP BR HR UL OL LI DL DT DD BLOCKQUOTE ASIDE PRE CODE H1 H2 H3 H4 H5 H6 TABLE THEAD TBODY TFOOT TR TH TD DETAILS SUMMARY FIGURE FIGCAPTION A IMG".split(" "));
const drop = new Set("SCRIPT STYLE IFRAME FRAME OBJECT EMBED SVG MATH FORM INPUT BUTTON SELECT TEXTAREA LINK META BASE TEMPLATE NOSCRIPT AUDIO VIDEO SOURCE".split(" "));
const classes = new Set(["quote","onebox","title","source","lightbox","mention","emoji","spoiler","spoiled"]);
function rebuild(node) {
  if (node.nodeType === Node.TEXT_NODE) return document.createTextNode(node.data);
  if (node.nodeType !== Node.ELEMENT_NODE || drop.has(node.tagName)) return null;
  const out = tags.has(node.tagName) ? elem(node.tagName.toLowerCase()) : document.createDocumentFragment();
  if (out.nodeType === Node.ELEMENT_NODE) {
    for (const cls of node.classList) if (classes.has(cls)) out.classList.add(cls);
    if (node.tagName === "IMG") {
      const src = imageURL(node.getAttribute("src") || "");
      if (!node.hasAttribute("src") || !src) return document.createTextNode(node.getAttribute("alt") || "[image]");
      out.src = src; out.alt = node.getAttribute("alt") || ""; out.loading = "lazy"; out.referrerPolicy = "no-referrer";
    }
    if (node.tagName === "A") {
      const url = forumURL(node.getAttribute("href") || "");
      if (node.hasAttribute("href") && url) {
        // Only a local fragment is ever placed in href. The remote URL
        // is captured by the handler, not allowed to navigate the WebView.
        out.href = "#"; out.addEventListener("click", e => { e.preventDefault(); follow(url.href); });
        out.addEventListener("auxclick", e => e.preventDefault());
      }
    }
    if (node.tagName === "TD" || node.tagName === "TH") {
      for (const attr of ["colspan","rowspan"]) {
        const n = Number(node.getAttribute(attr)); if (Number.isInteger(n) && n >= 1 && n <= 100) out.setAttribute(attr,String(n));
      }
    }
  }
  for (const child of node.childNodes) { const built = rebuild(child); if (built) out.append(built); }
  if (node.tagName === "TABLE") { const wrap = elem("div","table-scroll"); wrap.append(out); return wrap; }
  return out;
}
function cooked(html) {
  const inert = document.createElement("template"); inert.innerHTML = html || "";
  const result = document.createDocumentFragment();
  for (const node of inert.content.childNodes) { const safe = rebuild(node); if (safe) result.append(safe); }
  return result;
}
function renderPost(post) {
  const p = elem("article","post"); p.dataset.number = String(post.postNumber);
  const meta = elem("div","pmeta"), avatar = imageURL(post.avatarUrl);
  if (avatar) { const img = elem("img","avatar"); img.src = avatar; img.alt = ""; img.referrerPolicy = "no-referrer"; meta.append(img); }
  const date = elem("span","",stamp(post.createdAt)); date.title = post.createdAt || "";
  meta.append(elem("span","author",post.author),elem("span","","#"+post.postNumber),date,elem("span","likes",String(post.likeCount ?? 0)+" likes"));
  p.append(meta,cooked(post.cookedHtml)); return p;
}
function renderMore(ctx) {
  ctx.more.replaceChildren(elem("span","", "Showing "+ctx.posts.length+" of "+ctx.total+" posts"));
  if (ctx.posts.length < ctx.total && !ctx.exhausted)
    ctx.more.append(button("Load more", () => loadMore(ctx)));
}
async function loadMore(ctx) {
  if (ctx.loading || current !== ctx) return;
  ctx.loading = true;
  ctx.more.lastElementChild.disabled = true;
  try {
    const page = await api("readerPage",{id:ctx.id,loadedCount:ctx.posts.length});
    if (current !== ctx || !threadEpoch.current(ctx.gen)) return;
    ctx.total = page.totalPosts;
    const seen = new Set(ctx.posts.map(p => p.id));
    const next = page.posts.filter(p => !seen.has(p.id));
    for (const post of next) { ctx.posts.push(post); ctx.more.before(renderPost(post)); }
    ctx.exhausted = !next.length;
    renderMore(ctx); note("Posts loaded."); updateJump();
  } catch {
    if (current === ctx) { renderMore(ctx); note("Could not load more posts. Retry without losing your position."); }
  } finally { ctx.loading = false; }
}
async function openThread(id, title, targetPost = null) {
  remember();
  const gen = threadEpoch.next();
  const ctx = {id,gen,ready:false}; current = ctx; renderTopics();
  empty(title,"Loading thread…"); view.scrollTop = 0;
  try {
    const opened = await api("readerOpen",{id});
    if (!threadEpoch.current(gen)) return;
    ctx.posts = opened.posts.slice(); ctx.total = opened.totalPosts;
    const head = elem("header","thread-head");
    head.append(elem("h1","",opened.topic.title));
    const meta = elem("div","meta");
    meta.append(button("Open on the forum",() => followExternal(opened.sourceUrl),"link"));
    head.append(meta);
    const reader = elem("div","reader");
    for (const post of ctx.posts) reader.append(renderPost(post));
    ctx.more = elem("div","morebar"); reader.append(ctx.more); renderMore(ctx);
    view.replaceChildren(head,reader); ctx.ready = true;
    document.title = "Threadly — " + opened.topic.title;
    view.scrollTop = reading[id]?.scroll || 0;
    if (targetPost) {
      const post = view.querySelector('[data-number="'+targetPost+'"]');
      if (post) post.scrollIntoView();
      else note("Target post is not loaded. Use Load more.");
    } else if ((reading[id]?.reached || 0) > Number(ctx.posts.at(-1)?.postNumber || 0)) {
      note("Saved reading position is beyond loaded posts. Use Load more to return to it.");
    } else note("Thread loaded.");
    updateJump();
  } catch {
    if (!threadEpoch.current(gen)) return;
    const p = empty("Couldn't open this thread","Your selection is unchanged.");
    p.append(button("Retry",() => openThread(id,title,targetPost)),
      button("Back to list",() => { threadEpoch.next(); current=null; renderTopics(); empty("Select a topic","Browse the forum or search the archive."); }));
    note("Could not open thread.");
  }
}
function followExternal(value) { const url = forumURL(value); if (url) showLink(url); }
function updateJump() { $("jump").hidden = !current?.ready || view.scrollHeight-view.scrollTop-view.clientHeight < 40; }
view.addEventListener("scroll",() => { remember(); updateJump(); },{passive:true});
$("jump").addEventListener("click",() => { view.scrollTop = view.scrollHeight; });
$("latest").addEventListener("click",() => loadList({kind:"latest"}));
$("refresh").addEventListener("click",() => loadList(scope,true));
$("search-form").addEventListener("submit",e => {
  e.preventDefault(); const q = $("query").value.trim();
  loadList(q ? {kind:"search",q} : {kind:"latest"});
});
const media = matchMedia("(prefers-color-scheme: dark)");
document.body.classList.toggle("dark",media.matches);
$("theme").addEventListener("click",() => document.body.classList.toggle("dark"));
async function start() {
  if (!window.glaze?.api) { note("Glaze bridge unavailable."); return; }
  try {
    reading = Object.assign(Object.create(null),await api("readerState"));
    stateReady = true;
  } catch { note("Reading history unavailable; browsing still works."); }
  loadList(scope);
  try {
    const cats = await api("readerCategories");
    for (const cat of cats) {
      categories.set(cat.id,cat);
      const item = button(cat.name,() => loadList({kind:"category",...cat}),"item");
      item.dataset.id = cat.id;
      $("categories").append(item);
    }
    if (rows.length) renderTopics();
  } catch { note("Categories could not be loaded; Latest and search remain available."); }
  try {
    const account = await api("accountStatus");
    $("account").textContent = account.status === "in" ? account.username : "Signed out";
  } catch {}
}
start();
