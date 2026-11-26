// Runs only inside the authenticated MSRTC WebView. No records leave the device.
const readPassengersScript = r'''
(() => {
  const norm = s => (s || '').replace(/\s+/g,' ').trim();
  const tables = [...document.querySelectorAll('table')];
  const headersFor = table => {
    let cells = [...table.querySelectorAll('thead th')];
    if (!cells.length) cells = [...(table.querySelector('tr')?.children || [])];
    return cells.map(n => norm(n.textContent));
  };
  const table = tables.find(t => {
    const h = headersFor(t).join(' ');
    return /\bname\b/i.test(h) && /birth|\bage\b|gender|\bsex\b/i.test(h);
  });
  if (!table) return JSON.stringify(null);
  const headers = headersFor(table);
  const isEdit = b => /edit/i.test([b.textContent,b.title,b.getAttribute('aria-label'),b.className].join(' ')) || !!b.querySelector('.ui-icon-pencil,.pi-pencil,.fa-pencil');
  const passengers = [...table.querySelectorAll('tbody > tr')].filter(row => row.children.length > 1 && !row.querySelector('th')).map((row,index) => {
    const details = [...row.children].filter(n => n.tagName === 'TD').map((cell,i) => {
      const clone = cell.cloneNode(true);
      clone.querySelectorAll('a,button,input,.ui-column-title').forEach(n => n.remove());
      return {label:headers[i] || 'Details',value:norm(clone.textContent)};
    }).filter(d => d.value && !/action|edit|delete/i.test(d.label));
    if (!details.some(d => /\bname\b/i.test(d.label) && d.value)) return null;
    const key = 'busbook-passenger-' + index;
    row.setAttribute('data-busbook-passenger',key);
    const edits = [...row.querySelectorAll('a,button,input[type=button],input[type=submit],[role=button]')].filter(isEdit);
    if (edits.length === 1) edits[0].setAttribute('data-busbook-edit',key);
    return {key,signature:JSON.stringify(details),details,editable:edits.length === 1};
  }).filter(Boolean);
  window.busBookPassengers = passengers;
  return JSON.stringify(passengers);
})()
''';
