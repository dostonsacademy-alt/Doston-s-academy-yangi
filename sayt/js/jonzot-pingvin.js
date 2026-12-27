/* Qish: pingvincha. Umumiy qismi — jonzot.js */
Jonzot.qosh("pingvin", {
  nom: "Pingvincha", ish: "gulxan", qor: "chana", kurtka: ["#ffb648", "#f0922a", "#cf6d12"],
  rang: { tana: ["#4b74ac", "#2c4a7c", "#1b2f55"], qorin: ["#fff", "#f2f6fc", "#c9d8ec"] },
  oyoq: (u, s) => `<path transform="scale(${s} 1)" d="M5 .8C3 0 3-4.500 7-6C11-7.500 18-5 17 0L15 .8Z" fill="${u("s")}"/><path transform="scale(${s} 1)" d="M9.500 .3v-3M13.500 0v-2.500" stroke="#c65f07" stroke-linecap="round"/>`,
  qol: (u, s) => `<path d="M0-3C${s * 7}-1 ${s * 10} 9 ${s * 7.5} 21C${s * 6.5} 25 ${s * 2.5} 24.500 ${s * .5} 20C${-s * 2} 13 ${-s * 3} 3 0-3Z" fill="${u("t")}"/><path d="M${s * 2} 1C${s * 6} 5 ${s * 7} 12 ${s * 6} 19" stroke="#7ea6d8" fill="none" opacity=".55" stroke-linecap="round"/>`,
  tana: u => `<path d="M0-58C18-58 25.500-42 26-25C26.500-8 16-2.500 0-2.500C-16-2.500-26.500-8-26-25C-25.500-42-18-58 0-58Z" fill="${u("t")}"/><path d="M0-41C12-41 19.500-31 19.500-21C19.500-9 11-4.200 0-4.200C-11-4.200-19.500-9-19.500-21C-19.500-31-12-41 0-41Z" fill="${u("o")}"/>`,
  bosh: u => `<path d="M0-78C14-78 23-68.500 23-56C23-43.500 13-37.500 0-37.500C-13-37.500-23-43.500-23-56C-23-68.500-14-78 0-78Z" fill="${u("t")}"/><path d="M0-62.500C3-67 17.500-67.500 18-54.500C18.300-44 9-39.800 0-39.800C-9-39.800-18.300-44-18-54.500C-17.500-67.500-3-67 0-62.500Z" fill="${u("o")}"/><ellipse cx="-12.500" cy="-48.500" rx="3.700" ry="2.500" fill="#ff8f8f" opacity=".55"/><ellipse cx="13.500" cy="-48.500" rx="3.700" ry="2.500" fill="#ff8f8f" opacity=".55"/>`,
  yuz: u => `<path d="M-4.500-50C-2-52.500 4-52.500 6.500-50C5-46.500 2.500-45 1-45C-.5-45-3-46.500-4.500-50Z" fill="${u("s")}"/><path d="M-4-49.700C-1-48.600 3-48.600 6-49.700" stroke="#b9530a" stroke-width=".8" fill="none"/>`
});
