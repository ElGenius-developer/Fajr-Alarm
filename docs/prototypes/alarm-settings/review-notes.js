(function () {
  'use strict';

  var FILE = decodeURIComponent((location.pathname.split('/').pop() || 'mockup.html'));
  var NAME = FILE.replace(/\.html?$/i, '');
  var KEY = 'review-notes:' + FILE;
  var doc = document;
  var root = doc.documentElement;

  var T = {
    ar: {
      toggle: 'وضع الملاحظات', export: 'تصدير الملاحظات', clear: 'مسح الكل', count: 'الملاحظات',
      confirmClear: 'مسح جميع الملاحظات؟', yes: 'نعم', no: 'لا',
      save: 'حفظ', del: 'حذف', cancel: 'إلغاء', placeholder: 'اكتب ملاحظتك هنا', textLabel: 'النص (عدّله مباشرة)', noteLabel: 'الملاحظة',
      noteTitle: 'ملاحظة', on: 'مفعّل', off: 'متوقف',
      exported: 'تم نسخ الملاحظات وتنزيل الملف.', sent: 'وصلت الملاحظات إلى Claude مباشرة.', downloaded: 'تعذّر النسخ، لكن تم تنزيل الملف.', none: 'لا توجد ملاحظات لتصديرها',
      pinLabel: 'ملاحظة رقم', hint: 'اضغط على أي عنصر لإضافة ملاحظة، أو اضغط Enter على عنصر محدد بلوحة المفاتيح',
      mdTitle: 'ملاحظات المراجعة', mdFile: 'النموذج', mdDate: 'التاريخ', mdCount: 'عدد الملاحظات',
      mdNoSection: 'بدون قسم', mdFrame: 'الإطار', mdPath: 'العنصر', mdView: 'العرض', mdTask: 'المهمة', mdEdit: 'تعديل النص',
      desktop: 'سطح المكتب'
    },
    en: {
      toggle: 'Notes mode', export: 'Export notes', clear: 'Clear all', count: 'Notes',
      confirmClear: 'Clear all notes?', yes: 'Yes', no: 'No',
      save: 'Save', del: 'Delete', cancel: 'Cancel', placeholder: 'Type your note here', textLabel: 'Text (edit it directly)', noteLabel: 'Note',
      noteTitle: 'Note', on: 'on', off: 'off',
      exported: 'Notes copied and file downloaded', sent: 'Notes sent straight to Claude', downloaded: 'Copy blocked; file downloaded only', none: 'No notes to export',
      pinLabel: 'Note number', hint: 'Click any element to add a note, or press Enter on a focused element',
      mdTitle: 'Review notes', mdFile: 'Mockup', mdDate: 'Date', mdCount: 'Notes',
      mdNoSection: 'No section', mdFrame: 'Frame', mdPath: 'Element', mdView: 'View', mdTask: 'Task', mdEdit: 'Text edit',
      desktop: 'desktop'
    }
  };

  function lang() { return root.lang === 'en' ? 'en' : 'ar'; }
  function tr(k) { return T[lang()][k]; }
  function mdTr(k) { return T.ar[k]; }

  var memoryStore = null;
  function load() {
    try {
      var raw = localStorage.getItem(KEY);
      return raw ? JSON.parse(raw) : [];
    } catch (e) { return memoryStore || []; }
  }
  function persist() {
    memoryStore = notes;
    try { localStorage.setItem(KEY, JSON.stringify(notes)); } catch (e) { /* storage blocked: memory only */ }
  }

  var notes = load();
  var notesMode = false;
  var openBox = null;
  var hoverEl = null;

  var css = [
    ':where(:root){--rn-on-accent:#FFFFFF;--rn-shadow:rgba(16,22,25,.18);--rn-ink:#101619;--rn-ink-2:#3A4448;--rn-ink-3:#59666B;--rn-surface:#FFFFFF;--rn-sunken:#E9EEF0;--rn-line:#D9E0E3;--rn-line-strong:#BAC4C8;--rn-accent:#12607F;--rn-accent-hover:#0D4A62;--rn-accent-weak:#E3F0F5;--rn-err:#B3261E;--rn-err-line:#EFC3BE;--rn-err-bg:#FAE9E7}',
    '.rn-ui,.rn-ui *{box-sizing:border-box;font-family:inherit;letter-spacing:0;text-transform:none}',
    '.rn-bar{position:fixed;inset-inline-end:8px;bottom:8px;z-index:2147483000;display:flex;flex-wrap:wrap;gap:4px;align-items:center;justify-content:flex-end;max-width:calc(100vw - 16px);padding:4px;background:var(--rn-surface);border:1px solid var(--rn-line-strong);border-radius:10px;box-shadow:0 8px 24px var(--rn-shadow);font-size:12px;line-height:1.4;color:var(--rn-ink-2)}',
    '.rn-btn{min-height:28px;padding:2px 8px;border:1px solid var(--rn-line);border-radius:6px;background:var(--rn-surface);color:var(--rn-ink-2);font-size:12px;font-weight:500;cursor:pointer;white-space:nowrap}',
    '.rn-btn:hover{background:var(--rn-sunken)}',
    '.rn-btn[aria-pressed=true],.rn-btn.rn-primary{background:var(--rn-accent);border-color:var(--rn-accent);color:var(--rn-on-accent)}',
    '.rn-btn.rn-primary:hover,.rn-btn[aria-pressed=true]:hover{background:var(--rn-accent-hover)}',
    '.rn-btn.rn-danger{border-color:var(--rn-err-line);color:var(--rn-err);background:var(--rn-surface)}',
    '.rn-btn.rn-danger:hover{background:var(--rn-err-bg)}',
    '.rn-count{padding:0 8px;font-weight:500;color:var(--rn-ink);font-variant-numeric:tabular-nums}',
    '.rn-msg{flex-basis:100%;text-align:end;padding:0 4px;color:var(--rn-ink-2)}',
    '.rn-ui :focus-visible,.rn-pin:focus-visible{outline:2px solid var(--rn-accent);outline-offset:1px}',
    '.rn-layer{position:fixed;inset:0;z-index:2147482000;pointer-events:none;overflow:hidden}',
    '.rn-pin{position:absolute;width:22px;height:22px;min-width:0;min-height:0;padding:0;border-radius:9999px;border:2px solid var(--rn-surface);background:var(--rn-accent);color:var(--rn-on-accent);font-size:11px;font-weight:700;line-height:18px;text-align:center;cursor:pointer;pointer-events:auto;box-shadow:0 1px 2px var(--rn-shadow);font-variant-numeric:tabular-nums}',
    '.rn-pin:hover{background:var(--rn-accent-hover)}',
    '.rn-box{position:fixed;z-index:2147483100;width:min(300px,calc(100vw - 16px));padding:8px;display:flex;flex-direction:column;gap:8px;background:var(--rn-surface);border:1px solid var(--rn-line-strong);border-radius:10px;box-shadow:0 8px 24px var(--rn-shadow);color:var(--rn-ink-2);font-size:13px;line-height:1.5}',
    '.rn-box b{color:var(--rn-ink);font-weight:700;font-size:13px}',
    '.rn-box .rn-ctx{color:var(--rn-ink-3);font-size:12px;overflow:hidden;text-overflow:ellipsis;white-space:nowrap}',
    '.rn-box label{display:grid;gap:2px;font-size:12px;color:var(--rn-ink-3)}',
    '.rn-box textarea.rn-text{min-height:36px}',
    '.rn-box textarea{width:100%;min-height:72px;resize:vertical;padding:4px 8px;border:1px solid var(--rn-line);border-radius:6px;background:var(--rn-surface);color:var(--rn-ink);font-size:13px;line-height:1.5}',
    '.rn-box textarea:hover{border-color:var(--rn-line-strong)}',
    '.rn-row{display:flex;gap:4px;justify-content:flex-end;flex-wrap:wrap}',
    'body.rn-on{padding-bottom:88px}',
    'body.rn-on button[disabled],body.rn-on input[disabled],body.rn-on select[disabled]{pointer-events:none}',
    '.rn-hover{outline:2px dashed var(--rn-accent)!important;outline-offset:1px!important;cursor:crosshair!important}'
  ].join('\n');

  var style = doc.createElement('style');
  style.textContent = css;
  doc.head.appendChild(style);

  function el(tag, attrs, children) {
    var n = doc.createElement(tag);
    Object.keys(attrs || {}).forEach(function (k) {
      if (k === 'text') n.textContent = attrs[k];
      else if (k === 'class') n.className = attrs[k];
      else n.setAttribute(k, attrs[k]);
    });
    (children || []).forEach(function (c) { n.appendChild(c); });
    return n;
  }

  var bar = el('div', { class: 'rn-ui rn-bar', role: 'toolbar' });
  var btnToggle = el('button', { class: 'rn-btn', type: 'button', 'aria-pressed': 'false' });
  var btnExport = el('button', { class: 'rn-btn', type: 'button' });
  var btnClear = el('button', { class: 'rn-btn rn-danger', type: 'button' });
  var btnYes = el('button', { class: 'rn-btn rn-danger', type: 'button', hidden: '' });
  var btnNo = el('button', { class: 'rn-btn', type: 'button', hidden: '' });
  var confirmText = el('span', { class: 'rn-count', hidden: '' });
  var count = el('span', { class: 'rn-count', 'aria-live': 'polite' });
  var msg = el('span', { class: 'rn-msg', role: 'status', hidden: '' });
  [btnToggle, btnExport, btnClear, confirmText, btnYes, btnNo, count, msg].forEach(function (n) { bar.appendChild(n); });
  var layer = el('div', { class: 'rn-ui rn-layer' });
  doc.body.appendChild(layer);
  doc.body.appendChild(bar);

  function renderBar() {
    btnToggle.textContent = tr('toggle');
    btnToggle.setAttribute('aria-pressed', String(notesMode));
    btnToggle.title = tr('hint');
    btnExport.textContent = tr('export');
    btnClear.textContent = tr('clear');
    btnYes.textContent = tr('yes');
    btnNo.textContent = tr('no');
    confirmText.textContent = tr('confirmClear');
    count.textContent = tr('count') + ': ' + notes.length;
    bar.dir = lang() === 'en' ? 'ltr' : 'rtl';
  }

  var msgTimer = null;
  function flash(text) {
    msg.textContent = text;
    msg.hidden = false;
    clearTimeout(msgTimer);
    msgTimer = setTimeout(function () { msg.hidden = true; }, 4000);
  }

  function inUi(node) {
    return !!(node && node.closest && node.closest('.rn-ui'));
  }

  function collapse(s) { return (s || '').replace(/\s+/g, ' ').trim(); }
  function clip(s, n) { s = collapse(s); return s.length > n ? s.slice(0, n - 1) + '…' : s; }

  function visibleText(node) {
    var parts = [];
    var walker = doc.createTreeWalker(node, NodeFilter.SHOW_TEXT);
    while (walker.nextNode()) {
      var tn = walker.currentNode;
      if (tn.parentElement && tn.parentElement.closest('script,style,.rn-ui')) continue;
      parts.push(tn.nodeValue);
    }
    var t = collapse(parts.join(' '));
    if (!t) {
      var tag = node.tagName.toLowerCase();
      if (tag === 'input' || tag === 'textarea' || tag === 'select') {
        var label = node.closest('label');
        var lt = label ? collapse(Array.prototype.map.call(label.childNodes, function (c) {
          return c.nodeType === 1 && c !== node && !c.contains(node) ? c.textContent : '';
        }).join(' ')) : '';
        var v = tag === 'select' ? collapse(node.options[node.selectedIndex] && node.options[node.selectedIndex].text) : (node.value || node.placeholder || '');
        t = collapse((lt ? lt + ' ' : '') + v);
      }
      if (!t) t = collapse(node.getAttribute('aria-label') || node.getAttribute('title') || '');
      if (!t) t = '<' + tag + '>';
    }
    return clip(t, 80);
  }

  // The one text node an element shows, or null when it holds none or several.
  function soleTextNode(node) {
    var found = null;
    var walker = doc.createTreeWalker(node, NodeFilter.SHOW_TEXT);
    while (walker.nextNode()) {
      var tn = walker.currentNode;
      if (!tn.nodeValue.trim() || (tn.parentElement && tn.parentElement.closest('script,style,.rn-ui'))) continue;
      if (found) return null;
      found = tn;
    }
    return found;
  }

  function swapText(note, from, to) {
    var target = resolve(note.locator || []);
    var tn = target && soleTextNode(target);
    if (tn && collapse(tn.nodeValue) === from) tn.nodeValue = to;
  }
  // Pages that re-render from script restore the original text, so edits are applied again after each change.
  function applyEdits() {
    notes.forEach(function (n) { if (n.edit) swapText(n, n.edit.from, n.edit.to); });
  }
  function revertEdit(n) { if (n.edit) swapText(n, n.edit.to, n.edit.from); }

  function shortPath(node) {
    var parts = [];
    var cur = node;
    while (cur && cur !== doc.body && parts.length < 3) {
      var s = cur.tagName.toLowerCase();
      if (cur.id) { s += '#' + cur.id; parts.unshift(s); break; }
      var cls = (cur.className && typeof cur.className === 'string') ? cur.className.split(/\s+/).filter(function (c) { return c && c.indexOf('rn-') !== 0; }).slice(0, 2) : [];
      if (cls.length) s += '.' + cls.join('.');
      var p = cur.parentElement;
      if (p) {
        var same = Array.prototype.filter.call(p.children, function (c) { return c.tagName === cur.tagName; });
        if (same.length > 1) s += ':nth-of-type(' + (same.indexOf(cur) + 1) + ')';
      }
      parts.unshift(s);
      cur = cur.parentElement;
    }
    return parts.join(' > ');
  }

  function locatorOf(node) {
    var idx = [];
    var cur = node;
    while (cur && cur !== doc.body) {
      var p = cur.parentElement;
      if (!p) return null;
      idx.unshift(Array.prototype.indexOf.call(p.children, cur));
      cur = p;
    }
    return idx;
  }

  function resolve(locator) {
    var cur = doc.body;
    for (var i = 0; i < locator.length; i++) {
      cur = cur && cur.children[locator[i]];
      if (!cur) return null;
    }
    return cur;
  }

  function headingText(h) {
    var c = h.cloneNode(true);
    Array.prototype.forEach.call(c.querySelectorAll('.ann'), function (a) { a.remove(); });
    return collapse(c.textContent);
  }

  function sectionInfo(node) {
    var heads = doc.querySelectorAll('h2');
    var found = null;
    var index = -1;
    for (var i = 0; i < heads.length; i++) {
      var pos = heads[i].compareDocumentPosition(node);
      if (heads[i] === node || heads[i].contains(node) || (pos & Node.DOCUMENT_POSITION_FOLLOWING)) { found = heads[i]; index = i; }
    }
    var title = found ? headingText(found) : '';
    var annEl = found && found.querySelector('.ann');
    var task = annEl ? collapse(annEl.textContent) : '';
    var frame = '';
    var holder = node.closest('.scr,.card');
    if (holder) {
      var lbl = holder.querySelector('.lbl');
      if (lbl) frame = headingText(lbl);
      else {
        var h3 = holder.querySelector('h3');
        if (h3) frame = headingText(h3);
      }
    }
    if (!frame) {
      var subs = doc.querySelectorAll('h3');
      for (var j = 0; j < subs.length; j++) {
        if (found && !(found.compareDocumentPosition(subs[j]) & Node.DOCUMENT_POSITION_FOLLOWING)) continue;
        if (subs[j].contains(node) || (subs[j].compareDocumentPosition(node) & Node.DOCUMENT_POSITION_FOLLOWING)) frame = headingText(subs[j]);
      }
    }
    return { title: title, task: task, frame: clip(frame, 120), index: index };
  }

  function currentView() {
    return (lang() === 'en' ? 'EN' : 'AR') + ' / ' + (doc.body.classList.contains('w375') ? '375' : 'desktop');
  }

  function positionPins() {
    var vw = root.clientWidth;
    var vh = root.clientHeight;
    var seen = new Map();
    notes.forEach(function (n) {
      var pin = n._pin;
      if (!pin) return;
      var target = resolve(n.locator || []);
      var r = target && target.getBoundingClientRect();
      var visible = r && (r.width > 0 || r.height > 0) && r.bottom > 0 && r.top < vh && r.right > 0 && r.left < vw;
      if (!visible) { pin.style.display = 'none'; return; }
      var rtl = getComputedStyle(target).direction === 'rtl';
      var k = Math.round(r.top) + ':' + Math.round(rtl ? r.right : r.left);
      var stack = seen.get(k) || 0;
      seen.set(k, stack + 1);
      var x = (rtl ? r.right - 22 : r.left) + (rtl ? -1 : 1) * stack * 20;
      var y = Math.max(r.top, 0);
      x = Math.min(Math.max(x, 2), vw - 24);
      y = Math.min(Math.max(y, 2), vh - 24);
      pin.style.display = '';
      pin.style.left = x + 'px';
      pin.style.top = y + 'px';
    });
  }

  var raf = 0;
  function schedule() {
    if (raf) return;
    raf = requestAnimationFrame(function () { raf = 0; applyEdits(); positionPins(); });
  }

  function renderPins() {
    Array.prototype.forEach.call(layer.children, function (c) { c.remove(); });
    notes.forEach(function (n, i) {
      n.n = i + 1;
      var pin = el('button', { class: 'rn-pin', type: 'button', text: String(n.n), 'aria-label': tr('pinLabel') + ' ' + n.n + ': ' + clip(n.text || (n.edit && n.edit.to), 60) });
      pin.addEventListener('click', function (e) { e.stopPropagation(); openEditor(n, pin); });
      layer.appendChild(pin);
      Object.defineProperty(n, '_pin', { value: pin, writable: true, enumerable: false, configurable: true });
    });
    renderBar();
    applyEdits();
    positionPins();
  }

  function closeBox(restoreFocus) {
    if (!openBox) return;
    var back = openBox.returnTo;
    openBox.node.remove();
    openBox = null;
    if (restoreFocus && back && back.focus && doc.contains(back)) back.focus();
  }

  function placeBox(node, anchorRect) {
    var vw = root.clientWidth;
    var vh = root.clientHeight;
    var w = Math.min(300, vw - 16);
    var left = Math.min(Math.max(anchorRect.left, 8), vw - w - 8);
    var top = anchorRect.bottom + 8;
    var h = node.offsetHeight || 190;
    if (top + h > vh - 8) top = Math.max(8, anchorRect.top - h - 8);
    if (top + h > vh - 8) top = Math.max(8, vh - h - 8);
    node.style.left = left + 'px';
    node.style.top = top + 'px';
  }

  function openEditor(note, anchorNode, target) {
    closeBox(false);
    var isNew = !note.id;
    var textarea = el('textarea', { 'aria-label': tr('noteTitle'), placeholder: tr('placeholder') });
    textarea.value = note.text || '';
    var holder = target || resolve(note.locator || []);
    var textNode = holder && soleTextNode(holder);
    var textInput = null;
    var original = note.edit ? note.edit.from : (textNode ? collapse(textNode.nodeValue) : '');
    if (textNode) {
      textInput = el('textarea', { class: 'rn-text', rows: '1' });
      textInput.value = note.edit ? note.edit.to : original;
    }
    var ctx = el('div', { class: 'rn-ctx', text: note.element });
    var title = el('b', { text: tr('noteTitle') + (isNew ? '' : ' ' + note.n) });
    var save = el('button', { class: 'rn-btn rn-primary', type: 'button', text: tr('save') });
    var cancel = el('button', { class: 'rn-btn', type: 'button', text: tr('cancel') });
    var row = el('div', { class: 'rn-row' }, [save, cancel]);
    if (!isNew) {
      var del = el('button', { class: 'rn-btn rn-danger', type: 'button', text: tr('del') });
      del.addEventListener('click', function () {
        revertEdit(note);
        notes = notes.filter(function (n) { return n !== note; });
        persist();
        closeBox(true);
        renderPins();
      });
      row.insertBefore(del, save);
    }
    var box = el('div', { class: 'rn-ui rn-box', role: 'dialog', 'aria-label': tr('noteTitle'), dir: lang() === 'en' ? 'ltr' : 'rtl' }, [title, ctx].concat(
      textInput ? [el('label', {}, [el('span', { text: tr('textLabel') }), textInput]), el('label', {}, [el('span', { text: tr('noteLabel') }), textarea])] : [textarea],
      [row]));
    doc.body.appendChild(box);
    var returnTo = isNew ? (anchorNode && anchorNode.focus ? anchorNode : btnToggle) : anchorNode;
    openBox = { node: box, returnTo: returnTo };

    function commit() {
      var value = textarea.value.trim();
      var newText = textInput ? collapse(textInput.value) : '';
      var edit = textInput ? (newText && newText !== original ? { from: original, to: newText } : null) : note.edit;
      revertEdit(note);
      note.edit = edit || undefined;
      if (!value && !edit) {
        if (!isNew) notes = notes.filter(function (n) { return n !== note; });
        persist();
        closeBox(true);
        renderPins();
        return;
      }
      note.text = value;
      if (isNew) {
        note.id = Date.now() + '-' + Math.random().toString(36).slice(2, 6);
        notes.push(note);
      }
      persist();
      closeBox(true);
      renderPins();
    }
    save.addEventListener('click', commit);
    cancel.addEventListener('click', function () { closeBox(true); });
    box.addEventListener('keydown', function (e) {
      if (e.key === 'Enter' && (e.ctrlKey || e.metaKey)) { e.preventDefault(); commit(); }
    });
    var rect = (target || anchorNode).getBoundingClientRect();
    placeBox(box, rect);
    textarea.focus();
  }

  function startNote(target) {
    if (!target || inUi(target) || target === doc.body || target === root) return;
    var sec = sectionInfo(target);
    var note = {
      n: notes.length + 1,
      locator: locatorOf(target),
      section: sec.title,
      sectionIndex: sec.index,
      task: sec.task,
      frame: sec.frame,
      path: shortPath(target),
      element: visibleText(target),
      view: currentView(),
      text: ''
    };
    openEditor(note, target, target);
  }

  function setHover(node) {
    if (hoverEl && hoverEl !== node) hoverEl.classList.remove('rn-hover');
    hoverEl = node;
    if (node) node.classList.add('rn-hover');
  }

  function setMode(on) {
    notesMode = on;
    doc.body.classList.toggle('rn-on', on);
    if (!on) { setHover(null); closeBox(false); }
    renderBar();
  }

  doc.addEventListener('click', function (e) {
    if (!notesMode || inUi(e.target)) return;
    e.preventDefault();
    e.stopPropagation();
    startNote(e.target);
  }, true);

  doc.addEventListener('mouseover', function (e) {
    if (!notesMode) return;
    setHover(inUi(e.target) || e.target === doc.body ? null : e.target);
  }, true);

  doc.addEventListener('keydown', function (e) {
    if (e.key === 'Escape' && openBox) { e.preventDefault(); closeBox(true); return; }
    if (!notesMode || inUi(e.target)) return;
    if (e.key === 'Enter' || e.key === ' ') {
      var a = doc.activeElement;
      if (a && a !== doc.body) { e.preventDefault(); e.stopPropagation(); startNote(a); }
    }
  }, true);

  btnToggle.addEventListener('click', function () { setMode(!notesMode); });

  function dateStamp() {
    var d = new Date();
    var p = function (v) { return String(v).padStart(2, '0'); };
    return d.getFullYear() + '-' + p(d.getMonth() + 1) + '-' + p(d.getDate());
  }

  function buildMarkdown() {
    var groups = [];
    notes.slice().sort(function (a, b) { return (a.sectionIndex - b.sectionIndex) || (a.n - b.n); }).forEach(function (n) {
      var key = n.section || mdTr('mdNoSection');
      var g = groups.filter(function (x) { return x.key === key; })[0];
      if (!g) { g = { key: key, task: n.task, items: [] }; groups.push(g); }
      g.items.push(n);
    });
    var lines = [
      '# ' + mdTr('mdTitle') + ' — ' + FILE,
      '',
      mdTr('mdDate') + ': ' + dateStamp(),
      mdTr('mdFile') + ': ' + FILE,
      mdTr('mdCount') + ': ' + notes.length,
      ''
    ];
    groups.forEach(function (g) {
      lines.push('## ' + g.key + (g.task ? ' (' + g.task + ')' : ''));
      g.items.forEach(function (n) {
        var text = n.text.replace(/\r?\n/g, '\n   ');
        lines.push(n.n + '. **' + n.element + '**' + (text ? ' — ' + text : ''));
        if (n.edit) lines.push('   - ' + mdTr('mdEdit') + ': «' + n.edit.from + '» ← «' + n.edit.to + '»');
        var meta = [];
        if (n.frame) meta.push(mdTr('mdFrame') + ': ' + n.frame);
        meta.push(mdTr('mdPath') + ': `' + n.path + '`');
        meta.push(mdTr('mdView') + ': ' + n.view);
        lines.push('   - ' + meta.join(' · '));
      });
      lines.push('');
    });
    return lines.join('\n');
  }

  function copyText(text) {
    function legacy() {
      var ta = el('textarea', { class: 'rn-ui', 'aria-hidden': 'true', tabindex: '-1' });
      ta.style.cssText = 'position:fixed;top:0;left:0;opacity:0;pointer-events:none';
      ta.value = text;
      doc.body.appendChild(ta);
      ta.select();
      var ok = false;
      try { ok = doc.execCommand('copy'); } catch (e) { ok = false; }
      ta.remove();
      return ok;
    }
    if (navigator.clipboard && navigator.clipboard.writeText) {
      return navigator.clipboard.writeText(text).then(function () { return true; }, function () { return legacy(); });
    }
    return Promise.resolve(legacy());
  }

  function download(text, filename) {
    var blob = new Blob(['﻿' + text], { type: 'text/markdown;charset=utf-8' });
    var url = URL.createObjectURL(blob);
    var a = el('a', { href: url, download: filename, class: 'rn-ui' });
    a.style.display = 'none';
    doc.body.appendChild(a);
    a.click();
    a.remove();
    setTimeout(function () { URL.revokeObjectURL(url); }, 1000);
  }

  btnExport.addEventListener('click', function () {
    if (!notes.length) { flash(tr('none')); return; }
    var md = buildMarkdown();
    var filename = NAME + '-notes-' + dateStamp() + '.md';
    function fallback() {
      download(md, filename);
      copyText(md).then(function (ok) { flash(ok ? tr('exported') : tr('downloaded')); });
    }
    // Served by scripts/serve.mjs: hand the notes to the waiting agent instead of a download.
    if (!/^https?:$/.test(location.protocol) || !window.fetch) { fallback(); return; }
    fetch('/__notes', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ file: filename, markdown: md })
    }).then(function (r) { if (r.ok) flash(tr('sent')); else fallback(); }, fallback);
  });

  function setConfirm(show) {
    [confirmText, btnYes, btnNo].forEach(function (n) { n.hidden = !show; });
    [btnToggle, btnExport, btnClear].forEach(function (n) { n.hidden = show; });
    if (show) btnNo.focus(); else btnClear.focus();
  }
  btnClear.addEventListener('click', function () { if (notes.length) setConfirm(true); });
  btnNo.addEventListener('click', function () { setConfirm(false); });
  btnYes.addEventListener('click', function () {
    notes.forEach(revertEdit);
    notes = [];
    persist();
    closeBox(false);
    renderPins();
    setConfirm(false);
  });

  window.addEventListener('scroll', schedule, { passive: true, capture: true });
  window.addEventListener('resize', schedule);
  new MutationObserver(function (list) {
    var relabel = false;
    list.forEach(function (m) { if (m.target === root && m.attributeName === 'lang') relabel = true; });
    if (relabel) renderBar();
    schedule();
  }).observe(doc.body, { attributes: true, childList: true, subtree: true, attributeFilter: ['class', 'hidden', 'style', 'aria-pressed', 'aria-selected'] });
  new MutationObserver(function () { renderBar(); schedule(); }).observe(root, { attributes: true, attributeFilter: ['lang', 'dir'] });

  renderPins();
})();
