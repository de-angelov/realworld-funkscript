// Progressive enhancement for the SSR authoring form.
(function () {
  const form = document.querySelector('form[data-editor-form]');
  if (!form) return;
  const input = form.querySelector('#tag-input');
  const hidden = form.querySelector('input[name="tagList"]');
  const pills = form.querySelector('#tag-pills');

  const readTags = () =>
    (hidden.value || '')
      .split(/[,\s]+/)
      .map((tag) => tag.trim())
      .filter(Boolean);

  const writeTags = (tags) => {
    hidden.value = tags.join(',');
    pills.innerHTML = '';
    for (const tag of tags) {
      const pill = document.createElement('span');
      pill.className = 'tag-pill tag-default';
      pill.textContent = tag + ' ';
      const close = document.createElement('i');
      close.className = 'ion-close-round';
      close.textContent = '\u00d7';
      close.setAttribute('data-tag', tag);
      pill.appendChild(close);
      pills.appendChild(pill);
    }
  };

  pills.addEventListener('click', (event) => {
    const tag = event.target && event.target.getAttribute && event.target.getAttribute('data-tag');
    if (!tag) return;
    writeTags(readTags().filter((item) => item !== tag));
  });

  input.addEventListener('keydown', (event) => {
    if (event.key !== 'Enter') return;
    event.preventDefault();
    const value = input.value.trim();
    if (!value) return;
    const tags = readTags();
    for (const tag of value.split(/[,\s]+/)) {
      if (tag && !tags.includes(tag)) tags.push(tag);
    }
    writeTags(tags);
    input.value = '';
  });

  form.addEventListener('submit', () => {
    const tags = readTags();
    for (const tag of (input.value || '').split(/[,\s]+/)) {
      if (tag && !tags.includes(tag)) tags.push(tag);
    }
    hidden.value = tags.join(',');
  });

  writeTags(readTags());
})();
