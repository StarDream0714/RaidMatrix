'use strict'
const playtest = (() => {
 const KEY = 'raid-matrix-h5-playtest'
 const KEYS = ['run', 'finish', 'lesson', 'move', 'support', 'loss', 'retry']
 const T = {
  zh: {
   title: '自愿本地试玩统计',
   note: '仅本机保存，不自动上传，关闭即删除。',
   unavailable: '此设备无法使用本地存储，统计不可用。',
   copy: '复制英文摘要',
   copied: '已复制',
   aria: '英文统计摘要',
   labels: ['开始远征', '完成一局', '完成教学', '手动换位', '改为支援', '战败', '重试']
  },
  en: {
   title: 'Optional local playtest stats',
   note: 'Stored only on this device. No account, no automatic upload. Turning off deletes them.',
   unavailable: 'Local storage is unavailable on this device; stats cannot be recorded.',
   copy: 'Copy English summary',
   copied: 'Copied',
   aria: 'English stats summary',
   labels: ['Runs started', 'Runs finished', 'Lesson done', 'Manual moves', 'Set to support', 'Defeats', 'Retries']
  },
  ja: {
   title: '任意のローカル試遊統計',
   note: 'この端末にのみ保存。アカウントなし、自動アップロードなし。オフにすると削除されます。',
   unavailable: 'この端末ではローカル保存を利用できないため、統計を記録できません。',
   copy: '英語サマリーをコピー',
   copied: 'コピーしました',
   aria: '英語の統計サマリー',
   labels: ['遠征開始', '遠征終了', 'チュートリアル完了', '手動入替', '支援に変更', '敗北', '再挑戦']
  }
 }
 const zero = Object.fromEntries(KEYS.map(k => [k, 0]))
 let counts = { ...zero }, on = false, canSave = true
 try {
  const raw = JSON.parse(localStorage.getItem(KEY) || 'null')
  if (raw) {
   on = true
   for (const k of KEYS) {
    const n = Number(raw[k])
    if (Number.isSafeInteger(n) && n > 0) counts[k] = n
   }
  }
 } catch {
  try { localStorage.removeItem(KEY) } catch { canSave = false }
 }
 const words = () => T[lang]
 const summary = () => 'Scoot Over, Heroes! 0.12.3 ' + KEYS.map(k => k + '=' + counts[k]).join(' ')
 const save = () => {
  try { localStorage.setItem(KEY, JSON.stringify(counts)); return true } catch { return false }
 }
 const reset = () => { counts = { ...zero }; on = false }
 function hit(key) {
  if (!on || !KEYS.includes(key)) return
  counts[key]++
  if (!save()) { reset(); canSave = false }
 }
 function body() {
  const t = words()
  if (!canSave) return '<p class="subline" style="font-size:12px;margin:6px 0">' + t.unavailable + '</p>'
  if (!on) return ''
  return '<p class="subline" style="font-size:12px;margin:6px 0">' + KEYS.map((k, i) => t.labels[i] + ' ' + counts[k]).join(' · ') + '</p>' +
   '<textarea readonly rows="2" class="pt-out" aria-label="' + t.aria + '" style="width:100%;resize:none;user-select:text;-webkit-user-select:text;font:12px/1.4 ui-monospace,monospace;color:var(--ink);background:#fff;border:1px solid var(--edge);border-radius:7px;padding:6px 8px">' + summary() + '</textarea>' +
   '<div class="line" style="margin-top:6px"><button type="button" data-pt-copy>' + t.copy + '</button></div>'
 }
 function panel() {
  const t = words()
  return '<section data-pt>' +
   '<label class="row"><input type="checkbox" data-pt-on style="width:18px;height:18px;accent-color:var(--mint)"' + (on ? ' checked' : '') + (canSave ? '' : ' disabled') + '><b>' + t.title + '</b></label>' +
   '<p class="subline" style="font-size:12px;margin:6px 0">' + t.note + '</p>' +
   '<div data-pt-body>' + body() + '</div>' +
  '</section>'
 }
 function sync(box) {
  const root = box.closest('[data-pt]')
  box.checked = on
  box.disabled = !canSave
  if (root) root.querySelector('[data-pt-body]').innerHTML = body()
 }
 document.addEventListener('change', e => {
  const box = e.target.closest?.('[data-pt-on]')
  if (!box) return
  if (box.checked) {
   on = true
   if (!save()) { reset(); canSave = false }
  } else {
   reset()
   try { localStorage.removeItem(KEY) } catch { canSave = false }
  }
  sync(box)
 })
 document.addEventListener('click', e => {
  const btn = e.target.closest?.('[data-pt-copy]')
  if (!btn) return
  const t = words()
  const out = btn.closest('[data-pt]')?.querySelector('.pt-out')
  const select = () => {
   if (!out) return
   out.focus()
   out.select()
  }
  const copied = () => {
   const label = btn.textContent
   btn.textContent = t.copied
   setTimeout(() => { if (btn.isConnected) btn.textContent = label }, 1400)
  }
  try {
   if (navigator.clipboard?.writeText) {
    navigator.clipboard.writeText(summary()).then(copied, select)
    return
   }
  } catch {}
  select()
 })
 return { hit, panel }
})()
