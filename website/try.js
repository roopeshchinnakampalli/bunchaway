// The small calendar on the home page: tap the days you're free and the best match for 3 nights moves.
// Without this file the calendar simply shows the four friends' days.
const cells = [...document.querySelectorAll('#days .day')], result = document.getElementById('result');
const friends = ['Maya', 'Dev', 'Sofia', 'Mia'];
const mine = new Set();
const isFree = (cell, who) => who === 'You' ? mine.has(cell) : cell.dataset.free.split(' ').includes(who);

function update() {
  let best = 0, most = -1;
  for (let start = 0; start + 3 < cells.length; start++) {
    const stay = cells.slice(start, start + 4);
    const count = ['You', ...friends].filter((who) => stay.every((cell) => isFree(cell, who))).length;
    if (count > most) { most = count; best = start; }
  }
  cells.forEach((cell, i) => {
    const count = friends.filter((who) => isFree(cell, who)).length + (mine.has(cell) ? 1 : 0);
    cell.classList.toggle('best', i >= best && i < best + 4);
    cell.classList.toggle('mine', mine.has(cell));
    cell.setAttribute('aria-pressed', String(mine.has(cell)));
    cell.lastElementChild.textContent = count === 5 ? 'All' : `${count} free`;
  });
  const from = cells[best].dataset.day, to = cells[best + 3].dataset.day;
  result.firstElementChild.textContent = `Apr ${from} to ${to}`;
  result.lastElementChild.textContent = most === 5 ? 'All 5 of you are free the whole time' : `${most} of 5 are free the whole time`;
}
for (const cell of cells) cell.addEventListener('click', () => { mine.has(cell) ? mine.delete(cell) : mine.add(cell); update(); });
document.getElementById('try').classList.add('live');
