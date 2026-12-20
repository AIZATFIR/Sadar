(() => {
  let pip = null;
  let card = null;
  let compact = false;
  let latest = {};

  const supported = () =>
    window.isSecureContext && 'documentPictureInPicture' in window;

  function node(doc, tag, className, text) {
    const element = doc.createElement(tag);
    if (className) element.className = className;
    if (text != null) element.textContent = text;
    return element;
  }

  function setText(element, value) {
    element.textContent = value || '';
  }

  function formatClock(seconds) {
    const safe = Math.max(0, Math.floor(seconds || 0));
    return `${String(Math.floor(safe / 60)).padStart(2, '0')}:${String(safe % 60).padStart(2, '0')}`;
  }

  function resize(width, height) {
    try {
      pip?.resizeTo(width, height);
    } catch (_) {
      // Some browsers do not support resizing document PiP windows.
    }
  }

  function setCompact(value) {
    compact = value;
    card.classList.toggle('compact', compact);
    resize(compact ? 76 : 352, compact ? 88 : 412);
  }

  function render() {
    if (!pip || !card) return;
    const state = latest;
    const now = Date.now();
    const left = state.timerActive && !state.paused
      ? Math.max(0, Math.floor((Number(state.deadlineMs || 0) - now) / 1000))
      : Number(state.remainingSeconds || 0);

    setText(card.querySelector('[data-role="status"]'), state.paused ? 'Dijeda' : 'Sekarang');
    setText(card.querySelector('[data-role="title"]'), state.title || 'Belum ada kegiatan');
    setText(card.querySelector('[data-role="timer"]'), state.title ? formatClock(left) : '');
    setText(card.querySelector('[data-role="next"]'), state.next ? `Berikutnya · ${state.next}` : '');

    const tasks = card.querySelector('[data-role="tasks"]');
    tasks.replaceChildren();
    const taskDetails = Array.isArray(state.visibleTaskDetails)
      ? state.visibleTaskDetails
      : (state.tasks || []).map((title) => ({ title }));
    for (const task of taskDetails.slice(0, 4)) {
      const item = node(pip.document, 'li', 'task');
      const start = Number.isInteger(task.start)
        ? `${String(Math.floor(task.start / 60)).padStart(2, '0')}:${String(task.start % 60).padStart(2, '0')} · `
        : '';
      const content = node(pip.document, 'div', 'task-content');
      const rawColor = Number(task.colorValue);
      if (Number.isFinite(rawColor) && rawColor !== 0) {
        const color = (rawColor >>> 0).toString(16).slice(-6).padStart(6, '0');
        const marker = node(pip.document, 'span', 'task-color');
        marker.style.backgroundColor = `#${color}`;
        item.append(marker);
      }
      content.append(node(pip.document, 'div', '', `${start}${task.category ? `${task.category} · ` : ''}${task.title || ''}`));
      if (task.note) content.append(node(pip.document, 'div', 'task-note', task.note));
      if (Array.isArray(task.steps) && task.steps.length) {
        content.append(node(pip.document, 'div', 'task-note', task.steps.slice(0, 2).join(' · ')));
      }
      item.append(content);
      tasks.append(item);
    }
    tasks.hidden = tasks.childElementCount === 0;

    const habits = card.querySelector('[data-role="habits"]');
    habits.replaceChildren();
    for (const title of (state.habits || []).slice(0, 4)) {
      habits.append(node(pip.document, 'li', '', title));
    }
    habits.previousElementSibling.hidden = habits.childElementCount === 0;
    habits.hidden = habits.childElementCount === 0;

    const detail = [state.note, state.reflectionNote]
      .filter((value, index, all) => value && all.indexOf(value) === index)
      .join('\n');
    const note = card.querySelector('[data-role="note"]');
    setText(note, detail);
    note.hidden = !detail;
  }

  async function open(snapshot) {
    if (!supported()) return false;
    latest = JSON.parse(snapshot || '{}');
    try {
      pip = await window.documentPictureInPicture.requestWindow({
        width: 352,
        height: 412,
      });
    } catch (_) {
      pip = null;
      return false;
    }

    const doc = pip.document;
    doc.head.replaceChildren();
    const style = node(doc, 'style');
    style.textContent = `
      :root { color-scheme: light; font: 15px system-ui, sans-serif; }
      * { box-sizing: border-box; }
      body { margin: 0; padding: 8px; background: #f3eee2; color: #28251f; }
      .card { height: 100%; padding: 12px 14px; overflow: hidden; border: 1px solid #d6cdbb;
        border-radius: 15px; background: #fbf8f0; display: flex; flex-direction: column; gap: 8px; }
      header { display: flex; align-items: center; gap: 8px; min-height: 36px; }
      .brand { flex: 1; font-weight: 650; letter-spacing: .02em; }
      button { border: 0; border-radius: 9px; background: #e9e1d1; color: #28251f; font: inherit;
        min-width: 36px; min-height: 36px; cursor: pointer; }
      .status { color: #716858; font-size: 13px; }
      .title { font-size: 21px; line-height: 1.2; font-weight: 650; overflow-wrap: anywhere; }
      .timer { font-size: 32px; font-variant-numeric: tabular-nums; letter-spacing: .02em; }
      .next { color: #716858; }
      .details { display: flex; flex: 1; min-height: 0; flex-direction: column; gap: 8px; overflow: auto; }
      .section-label { color: #716858; font-size: 13px; }
      ul { margin: 0; padding-left: 0; overflow: auto; }
      li { padding: 2px 0; }
      .task { display: flex; align-items: flex-start; gap: 8px; list-style: none; }
      .task-color { flex: 0 0 8px; width: 8px; height: 8px; margin-top: 7px; border-radius: 50%; }
      .task-content { min-width: 0; flex: 1; }
      .task-note { color: #716858; font-size: 12px; white-space: nowrap; overflow: hidden; text-overflow: ellipsis; }
      .note { white-space: pre-wrap; color: #655e52; font-size: 13px; overflow: auto; }
      .compact { padding: 0; border: 0; border-radius: 50%; background: transparent; align-items: center; justify-content: center; }
      .compact .details, .compact .brand, .compact .minimize { display: none; }
      .compact .mark { display: block; width: 54px; height: 54px; border: 1px solid #d6cdbb;
        border-radius: 50%; background: #fbf8f0; color: #514a3e; font-size: 24px; }
      .mark { display: none; }
    `;
    doc.head.append(style);
    doc.title = 'Sadar';
    card = node(doc, 'main', 'card');
    const header = node(doc, 'header');
    header.append(node(doc, 'div', 'brand', 'Sadar'));
    const minimize = node(doc, 'button', 'minimize', '−');
    minimize.type = 'button';
    minimize.title = 'Ciutkan panel';
    minimize.addEventListener('click', () => setCompact(true));
    header.append(minimize);
    const mark = node(doc, 'button', 'mark', '◷');
    mark.type = 'button';
    mark.title = 'Buka panel';
    mark.addEventListener('click', () => setCompact(false));
    header.append(mark);
    const details = node(doc, 'section', 'details');
    details.append(node(doc, 'div', 'status', ''));
    details.lastElementChild.dataset.role = 'status';
    details.append(node(doc, 'div', 'title', ''));
    details.lastElementChild.dataset.role = 'title';
    details.append(node(doc, 'div', 'timer', ''));
    details.lastElementChild.dataset.role = 'timer';
    details.append(node(doc, 'div', 'next', ''));
    details.lastElementChild.dataset.role = 'next';
    details.append(node(doc, 'ul', '', ''));
    details.lastElementChild.dataset.role = 'tasks';
    details.append(node(doc, 'div', 'section-label', 'Belum dicatat hari ini'));
    details.append(node(doc, 'ul', '', ''));
    details.lastElementChild.dataset.role = 'habits';
    details.append(node(doc, 'div', 'note', ''));
    details.lastElementChild.dataset.role = 'note';
    card.append(header, details);
    doc.body.replaceChildren(card);
    pip.addEventListener('pagehide', () => {
      pip = null;
      card = null;
      window.dispatchEvent(new Event('sadar-floating-pip-closed'));
    }, { once: true });
    render();
    return true;
  }

  window.sadarFloatingPiP = {
    get supported() { return supported(); },
    get isOpen() { return pip != null && !pip.closed; },
    open,
    update(snapshot) {
      try { latest = JSON.parse(snapshot || '{}'); render(); } catch (_) {}
    },
    close() {
      if (pip && !pip.closed) pip.close();
    },
  };
})();
