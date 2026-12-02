// ─────────────────────────────────────────────────────────────
// richText.jsx — Auszeichnung für Freitexte aus dem Admin (Description).
//
// Erlaubt ist bewusst wenig:
//   • Zeilenumbruch  → Umbruch (das erledigt `white-space: pre-wrap` im CSS)
//   • Leerzeile      → Absatzabstand (dito)
//   • **fett**       → fett
//   • *kursiv*       → kursiv
//
// Fett und kursiv gelten nur innerhalb einer Zeile. Ein einzelnes `*` ohne
// Gegenstück bleibt als Zeichen stehen. Es wird nie HTML eingesetzt — der
// Text wird in React-Elemente zerlegt, eingeschleuste Tags erscheinen also
// als Text.
//
// Benutzt von App.jsx (Description-Fenster) und Admin.jsx (Live-Vorschau),
// damit beide garantiert gleich aussehen.
// ─────────────────────────────────────────────────────────────
import React from 'react';

// Wie in Markdown: direkt hinter dem öffnenden und vor dem schliessenden
// Stern steht kein Leerzeichen — so bleibt „2 * 3 * 4“ normaler Text.
const TOKEN = /(\*\*(?!\s)[^*\n]+?(?<!\s)\*\*|\*(?!\s)[^*\n]+?(?<!\s)\*)/g;

export function parseRich(text) {
  const out = [];
  const src = String(text || '');
  let last = 0;
  let m;
  TOKEN.lastIndex = 0;
  while ((m = TOKEN.exec(src))) {
    if (m.index > last) out.push({ t: 'text', v: src.slice(last, m.index) });
    const tok = m[0];
    if (tok.startsWith('**')) out.push({ t: 'b', v: tok.slice(2, -2) });
    else out.push({ t: 'i', v: tok.slice(1, -1) });
    last = m.index + tok.length;
  }
  if (last < src.length) out.push({ t: 'text', v: src.slice(last) });
  return out;
}

export function RichText({ text }) {
  return (
    <>
      {parseRich(text).map((p, i) =>
        p.t === 'b' ? <strong key={i}>{p.v}</strong>
        : p.t === 'i' ? <em key={i}>{p.v}</em>
        : <React.Fragment key={i}>{p.v}</React.Fragment>
      )}
    </>
  );
}
