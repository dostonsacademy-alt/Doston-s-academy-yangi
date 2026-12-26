/* Kuz: tipratikancha. Umumiy qismi — jonzot.js */
(function () {
  // Tikanli gardish: markaz atrofida notekis uchlar
  const tikan = (cx, cy, rx, ry, n, d, a0, a1) => { let s = ""; for (let i = 0; i <= n * 2; i++) { const a = a0 + (a1 - a0) * i / (n * 2), k = i % 2 ? 1 + d * (.8 + (i * 7 % 5) / 10) : 1; s += (i ? "L" : "M") + (cx + Math.cos(a) * rx * k).toFixed(1) + " " + (cy + Math.sin(a) * ry * k).toFixed(1); } return s + "Z"; };
  const T = `<path d="${tikan(0, -28, 27, 25, 19, .24, -4.4, 1.26)}" fill="#5d4330"/><path d="${tikan(0, -29, 24, 22, 17, .22, -4.4, 1.26)}" fill="#7d5c41"/>`;
  Jonzot.qosh("tipratikan", {
    nom: "Tipratikancha", ish: "supurgi", kurtka: ["#7fcf9a", "#3f9f68", "#256b45"],
    rang: { tana: ["#d9b48a", "#c4986b", "#98704a"], qorin: ["#fffaf0", "#f8ead2", "#dfc6a0"] },
    orqa: () => T,
    oyoq: (u, s) => `<g transform="scale(${s} 1)"><path d="M4 .8C3-2 4-7 10-7C17-7 18-3.500 17 .8Z" fill="${u("t")}"/><path d="M9.500 .3v-2.500M13.500 .3v-2.500" stroke="#7d5c41" stroke-linecap="round"/></g>`,
    qol: (u, s) => `<path d="M0-3C${s * 6}-2 ${s * 8.500} 8 ${s * 7} 18C${s * 7} 24.500 ${-s * 1.500} 24.500 ${-s * 1.500} 18C${-s * 3} 12 ${-s * 3} 2 0-3Z" fill="${u("t")}"/><path d="M${s * 1.500} 20.500l${s * .3} 2.200M${s * 4.200} 20.500l${s * .3} 2.200" stroke="#7d5c41" stroke-width="1.100" stroke-linecap="round"/>`,
    tana: u => `<path d="M0-50C15-50 22-38 22-23C22-8 14-2.500 0-2.500S-22-8-22-23C-22-38-15-50 0-50Z" fill="${u("t")}"/><path d="M0-42C11-42 17-32 17-21C17-9 10-4.200 0-4.200S-17-9-17-21C-17-32-11-42 0-42Z" fill="${u("o")}"/>`,
    bosh: u => `<path d="${tikan(0, -58, 25, 21.500, 22, .22, -Math.PI * 1.18, Math.PI * .18)}" fill="#5d4330"/><path d="${tikan(0, -58, 22.500, 19, 19, .2, -Math.PI * 1.18, Math.PI * .18)}" fill="#7d5c41"/><path transform="translate(-24-66) rotate(-50) scale(1.250)" d="M0-5C4-4 5 1 0 6C-5 1-4-4 0-5Z" fill="#e8892b"/><path transform="translate(24-70) rotate(35) scale(1.150)" d="M0-5C4-4 5 1 0 6C-5 1-4-4 0-5Z" fill="#d9532c"/><circle cx="-19" cy="-64" r="5" fill="${u("t")}"/><circle cx="19.500" cy="-64" r="5" fill="${u("t")}"/><circle cx="-19" cy="-63.500" r="2.700" fill="#f2b9a0"/><circle cx="19.500" cy="-63.500" r="2.700" fill="#f2b9a0"/><path d="M0-65C5-69.500 21-67 21-54C21-43 11-37 0-37S-21-43-21-54C-21-67-5-69.500 0-65Z" fill="${u("o")}"/><ellipse cx="-14" cy="-48" rx="3.700" ry="2.500" fill="#ff8f8f" opacity=".55"/><ellipse cx="15" cy="-48" rx="3.700" ry="2.500" fill="#ff8f8f" opacity=".55"/>`,
    yuz: () => `<ellipse cx=".8" cy="-49.500" rx="4.300" ry="3.500" fill="#2a1f1a"/><ellipse cx="-.6" cy="-50.800" rx="1.400" ry=".9" fill="#fff" opacity=".8"/><path d="M-4.500-44Q1-39.800 6.500-44" stroke="#5d4330" stroke-width="1.300" fill="none" stroke-linecap="round"/>`
  });
})();
