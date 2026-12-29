// Two players (online.py puts this after play.html's own script): no bots, both ready or a clock instead of "End turn".
'use strict';
{
kinds.push(['them', 'them']);
for (const id of ['speed', 'wi', 'bp', 'bg', 'again']) $(id).style.display = 'none';
for (const id of ['wi', 'bp', 'bg']) $(id).onclick = null;
$('me').closest('.row').style.display = 'none';
$('draw').closest('.row').style.display = 'none';
const details = document.querySelectorAll('details');
details[0].open = false;
details[1].style.display = 'none';                       // replays

const top = document.createElement('div');
top.innerHTML = '<div id="invite" class="row"><input id="link" readonly aria-label="Invite link" style="flex:1;min-width:0"><button id="copy">Copy invite link</button></div><div id="status" role="status" style="margin:4px 0 8px;font-weight:600"></div>';
$('side').prepend(top);
$('copy').onclick = async () => { $('link').select(); try { await navigator.clipboard.writeText($('link').value); $('copy').textContent = 'Copied'; } catch (e) { document.execCommand('copy'); } };
const clockrow = document.createElement('div');
clockrow.className = 'row';
clockrow.innerHTML = '<label>Turn clock <select id="clock"><option value="0">none: both press Space</option><option value="2">2 s</option><option value="3" selected>3 s</option><option value="5">5 s</option><option value="10">10 s</option><option value="20">20 s</option></select></label>';
$('new').parentElement.before(clockrow);

let until = null, lost = false;
const room = () => S && S.room;

function status() {
  const r = room(); if (!r) return;
  let t;
  if (lost) t = 'No answer from the host';
  else if (S.frame.done) t = S.frame.winner == 2 ? 'Draw' : S.frame.winner == 0 ? 'You win' : 'You lose';
  else if (!r.joined) t = r.host ? 'Send them the invite link' : 'Waiting for the host';
  else if (!r.there) t = 'They are not there: the game waits';
  else if (r.paused) t = 'Paused';
  else if (!r.started) t = r.ready ? 'Waiting for them to be ready' : r.them_ready ? 'They are ready. Press Space' : 'Press Space when ready';
  else if (until) t = `Next turn in ${Math.max(0, Math.ceil((until - Date.now()) / 1000))} s` + (r.ready ? ' (you are ready)' : '');
  else t = r.ready ? 'Waiting for them' : r.them_ready ? 'They are waiting for you' : 'Your orders';
  if ($('status').textContent !== t) $('status').textContent = t;
}

const base = show;
show = function () {
  base();
  const r = room(); if (!r) return;
  $('end').innerHTML = (r.ready ? 'Ready' : r.clock ? 'End turn now' : 'End turn') + ' <kbd>Space</kbd>';
  $('end').disabled = r.ready || r.paused || S.frame.done;
  $('auto').innerHTML = (r.paused ? 'Resume' : 'Pause') + ' <kbd>P</kbd>';
  $('msg').hidden = true;
  $('invite').style.display = r.host && !S.frame.turn ? '' : 'none';
  if (r.invite) $('link').value = r.invite;
  details[0].style.display = r.host ? '' : 'none';
  status();
};

function take(j) {
  lost = false;
  if (j.same) return;
  const was = S;
  S = j;
  if (j.room) until = j.room.left == null ? null : Date.now() + j.room.left * 1000;
  if (was && was.frame.turn !== j.frame.turn && pic) { pic = null; pict(); }
  if (was && j.frame.turn < was.frame.turn) { sel = mode = null; chain = false; }   // a new game
  show();
}

// One request at a time and none dropped, so an answer never arrives behind a newer one.
let line = Promise.resolve(), waiting = 0;
act = function (q) {
  waiting++;
  line = line.then(async () => {
    try { take(await api(q)); }
    catch (e) { if (e instanceof TypeError) lost = true; else note = e.message; if (S) show(); }
    finally { waiting--; }
  });
  return line;
};

turn = () => act({ do: 'ready' });
$('end').onclick = turn;
$('auto').onclick = () => act({ do: 'pause' });
$('new').onclick = () => {
  wipe(); sel = null;
  act({ do: 'new', size: $('size').value, start: $('start').value, foe_start: $('foe_start').value, units: $('units').value, clock: $('clock').value });
};

setInterval(() => {
  status();
  if (!waiting) act({ do: 'poll', rev: room() ? room().rev : -1 });
}, 300);
}
