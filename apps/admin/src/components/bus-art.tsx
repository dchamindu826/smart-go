// Original bus artwork: a top-down 3D marker for the map and a side view for lists.
// Variants: CTB (red body, cream roof) and Private (yellow body, blue roof, red stripe). AC adds a roof unit.

export type BusVariant = 'ctb' | 'ctb-ac' | 'pvt' | 'pvt-ac';

type Palette = { dark: string; light: string; roofDark: string; roofLight: string; accent: string };

const PALETTE: Record<'ctb' | 'pvt', Palette> = {
  ctb: { dark: '#9E1A12', light: '#E5392B', roofDark: '#B8231A', roofLight: '#F0594A', accent: '#F5B800' },
  pvt: { dark: '#D99400', light: '#FFCC3D', roofDark: '#2459C9', roofLight: '#5B8DEF', accent: '#D92D20' },
};

export function variantOf(operator: 'CTB' | 'PRIVATE', serviceClass: string): BusVariant {
  const base = operator === 'CTB' ? 'ctb' : 'pvt';
  return (serviceClass === 'AC' ? `${base}-ac` : base) as BusVariant;
}

/** Top-down bus (front points up). Returned as a string for Leaflet markers. */
export function busTopSvg(variant: BusVariant): string {
  const p = PALETTE[variant.startsWith('ctb') ? 'ctb' : 'pvt'];
  const ac = variant.endsWith('-ac');
  const id = `bt-${variant}`;
  const windowBars = [27, 37, 47, 57, 67, 77]
    .map((y) => `<rect x="4.3" y="${y}" width="2.8" height="1.3" fill="${p.dark}"/><rect x="32.9" y="${y}" width="2.8" height="1.3" fill="${p.dark}"/>`)
    .join('');
  const acUnit = ac
    ? `<rect x="12" y="35" width="16" height="22" rx="3" fill="#EEF0F3" stroke="#A3AAB5" stroke-width=".8"/>` +
      [39, 43, 47, 51].map((y) => `<rect x="14.5" y="${y}" width="11" height="1.2" rx=".6" fill="#A3AAB5"/>`).join('')
    : `<rect x="15" y="40" width="10" height="7" rx="1.5" fill="${p.roofDark}"/>`;

  return `<svg viewBox="0 0 40 100" xmlns="http://www.w3.org/2000/svg" aria-hidden="true">
<defs>
<linearGradient id="${id}-b" x1="0" x2="1"><stop offset="0" stop-color="${p.dark}"/><stop offset=".5" stop-color="${p.light}"/><stop offset="1" stop-color="${p.dark}"/></linearGradient>
<linearGradient id="${id}-r" x1="0" x2="1"><stop offset="0" stop-color="${p.roofDark}"/><stop offset=".45" stop-color="${p.roofLight}"/><stop offset="1" stop-color="${p.roofDark}"/></linearGradient>
<linearGradient id="${id}-g" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#A9DBFF"/><stop offset="1" stop-color="#1E3A8A"/></linearGradient>
</defs>
<rect x="6.5" y="7" width="32" height="92" rx="9" fill="#000" opacity=".22"/>
<rect x="1.3" y="9" width="3.4" height="5.5" rx="1.3" fill="${p.dark}"/>
<rect x="35.3" y="9" width="3.4" height="5.5" rx="1.3" fill="${p.dark}"/>
<rect x="4" y="3" width="32" height="93" rx="8" fill="url(#${id}-b)"/>
<path d="M6.6 7.5 Q20 2.5 33.4 7.5 L31.8 15.5 Q20 13 8.2 15.5 Z" fill="url(#${id}-g)"/>
<path d="M9 8 Q13.5 6 18 5.8 L15.2 11.6 Q11.5 12 9.6 12.6 Z" fill="#fff" opacity=".5"/>
<circle cx="8.2" cy="4.9" r="1.5" fill="#FFF4B8"/><circle cx="31.8" cy="4.9" r="1.5" fill="#FFF4B8"/>
<rect x="4.6" y="18" width="2.2" height="68" rx="1" fill="#1E3A8A" opacity=".85"/>
<rect x="33.2" y="18" width="2.2" height="68" rx="1" fill="#1E3A8A" opacity=".85"/>
${windowBars}
<rect x="8" y="17" width="24" height="72" rx="5" fill="url(#${id}-r)"/>
<rect x="8" y="21" width="24" height="4" fill="${p.accent}"/>
<rect x="8" y="81" width="24" height="3" fill="${p.accent}"/>
${acUnit}
<rect x="15" y="66" width="10" height="7" rx="1.5" fill="${p.roofDark}" opacity=".8"/>
<rect x="10" y="19" width="2.6" height="66" rx="1.3" fill="#fff" opacity=".28"/>
<rect x="9" y="90.5" width="22" height="3" rx="1.2" fill="#1E3A8A"/>
<rect x="5" y="93" width="3.2" height="2" rx=".6" fill="#FF4D4D"/><rect x="31.8" y="93" width="3.2" height="2" rx=".6" fill="#FF4D4D"/>
</svg>`;
}

/** Side-view bus for lists, cards and empty states. */
export function BusSide({ variant, size = 56, className }: { variant: BusVariant; size?: number; className?: string }) {
  const p = PALETTE[variant.startsWith('ctb') ? 'ctb' : 'pvt'];
  const ac = variant.endsWith('-ac');
  const id = `bs-${variant}`;
  return (
    <svg viewBox="0 0 128 80" width={size} height={(size * 80) / 128} className={className} aria-hidden="true">
      <defs>
        <linearGradient id={`${id}-b`} x1="0" y1="0" x2="0" y2="1">
          <stop offset="0" stopColor={p.light} /><stop offset="1" stopColor={p.dark} />
        </linearGradient>
        <linearGradient id={`${id}-r`} x1="0" y1="0" x2="0" y2="1">
          <stop offset="0" stopColor={p.roofLight} /><stop offset="1" stopColor={p.roofDark} />
        </linearGradient>
        <linearGradient id={`${id}-g`} x1="0" y1="0" x2="0" y2="1">
          <stop offset="0" stopColor="#B7E2FF" /><stop offset="1" stopColor="#2B4C9B" />
        </linearGradient>
      </defs>
      <ellipse cx="64" cy="75" rx="56" ry="4" fill="#000" opacity=".16" />
      {ac && <rect x="42" y="2" width="36" height="8" rx="3" fill="#EEF0F3" stroke="#A3AAB5" strokeWidth="1" />}
      <rect x="9" y="7" width="108" height="14" rx="7" fill={`url(#${id}-r)`} />
      <rect x="6" y="13" width="116" height="52" rx="10" fill={`url(#${id}-b)`} />
      <rect x="6" y="13" width="116" height="9" rx="6" fill={`url(#${id}-r)`} />
      {[14, 32, 50, 68].map((x) => (
        <g key={x}>
          <rect x={x} y="25" width="15" height="17" rx="3" fill={`url(#${id}-g)`} />
          <path d={`M${x + 3} 27 h4 l-5 9 v-6 z`} fill="#fff" opacity=".45" />
        </g>
      ))}
      <rect x="86" y="25" width="10" height="31" rx="2.5" fill={`url(#${id}-g)`} opacity=".9" />
      <path d="M100 25 h11 a6 6 0 0 1 6 6 v13 h-17 z" fill={`url(#${id}-g)`} />
      <path d="M103 27 h4 l-4 8 z" fill="#fff" opacity=".5" />
      <rect x="101" y="15.5" width="15" height="5" rx="1.5" fill="#111827" />
      <rect x="103" y="17" width="9" height="2" rx="1" fill="#F5B800" />
      <rect x="6" y="46" width="116" height="5" fill={p.accent} />
      <rect x="6" y="55" width="116" height="10" rx="5" fill={p.dark} />
      <rect x="114" y="49" width="6" height="4" rx="1.5" fill="#FFF4B8" />
      <rect x="7" y="49" width="4" height="4" rx="1.2" fill="#FF4D4D" />
      {[30, 97].map((cx) => (
        <g key={cx}>
          <circle cx={cx} cy="64" r="11.5" fill={p.dark} />
          <circle cx={cx} cy="65" r="9" fill="#1F2937" />
          <circle cx={cx} cy="65" r="4.2" fill="#B8BEC8" />
          <circle cx={cx} cy="65" r="1.6" fill="#4B5563" />
        </g>
      ))}
      <rect x="12" y="15" width="100" height="2" rx="1" fill="#fff" opacity=".35" />
    </svg>
  );
}

// ---------- Trains ----------
// Original artwork: navy locomotive with a yellow nose stripe, maroon coaches with yellow trim.

/** Top-down locomotive (front points up). */
export function trainEngineTopSvg(): string {
  const vents = [34, 44, 54, 64, 74].map((y) => `<rect x="11" y="${y}" width="10" height="6" rx="1.2" fill="#14284A"/><rect x="12" y="${y + 1.5}" width="8" height="1" fill="#5D7DB3"/><rect x="12" y="${y + 3.5}" width="8" height="1" fill="#5D7DB3"/>`).join('');
  return `<svg viewBox="0 0 32 110" xmlns="http://www.w3.org/2000/svg" aria-hidden="true">
<defs>
<linearGradient id="te-b" x1="0" x2="1"><stop offset="0" stop-color="#14284A"/><stop offset=".5" stop-color="#2F5597"/><stop offset="1" stop-color="#14284A"/></linearGradient>
<linearGradient id="te-g" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#A9DBFF"/><stop offset="1" stop-color="#1E3A8A"/></linearGradient>
</defs>
<rect x="5" y="5" width="26" height="104" rx="6" fill="#000" opacity=".22"/>
<path d="M3 16 Q3 2 16 2 Q29 2 29 16 V104 Q29 107 26 107 H6 Q3 107 3 104 Z" fill="url(#te-b)"/>
<path d="M4.5 13 Q5 4 16 4 Q27 4 27.5 13 Z" fill="#F5B800"/>
<path d="M6 15 Q16 11 26 15 L25 21 Q16 18.5 7 21 Z" fill="url(#te-g)"/>
<path d="M8 15.5 Q11 14 14 13.8 L12.5 18.5 Q10 19 8.5 19.6 Z" fill="#fff" opacity=".5"/>
<rect x="6" y="24" width="20" height="2" fill="#D92D20"/>
${vents}
<circle cx="16" cy="88" r="5" fill="#14284A"/><circle cx="16" cy="88" r="3.4" fill="#5D7DB3"/>
<rect x="6" y="100" width="20" height="2" fill="#D92D20"/>
<rect x="13" y="106" width="6" height="4" rx="1" fill="#1F2937"/>
<rect x="7.5" y="26" width="2" height="76" rx="1" fill="#fff" opacity=".2"/>
<circle cx="7" cy="6.5" r="1.3" fill="#FFF4B8"/><circle cx="25" cy="6.5" r="1.3" fill="#FFF4B8"/>
</svg>`;
}

/** Top-down passenger coach. */
export function trainCoachTopSvg(): string {
  const vents = [22, 40, 58, 76, 92].map((y) => `<rect x="12.5" y="${y}" width="7" height="5" rx="1.5" fill="#6B1313"/>`).join('');
  return `<svg viewBox="0 0 32 110" xmlns="http://www.w3.org/2000/svg" aria-hidden="true">
<defs>
<linearGradient id="tc-r" x1="0" x2="1"><stop offset="0" stop-color="#6B1313"/><stop offset=".5" stop-color="#B83232"/><stop offset="1" stop-color="#6B1313"/></linearGradient>
</defs>
<rect x="5" y="5" width="26" height="104" rx="5" fill="#000" opacity=".22"/>
<rect x="13" y="0" width="6" height="5" rx="1" fill="#1F2937"/>
<rect x="13" y="105" width="6" height="5" rx="1" fill="#1F2937"/>
<rect x="3" y="3" width="26" height="104" rx="4.5" fill="url(#tc-r)"/>
<rect x="3.6" y="8" width="1.6" height="94" fill="#F5B800"/>
<rect x="26.8" y="8" width="1.6" height="94" fill="#F5B800"/>
${vents}
<rect x="8" y="10" width="2.2" height="90" rx="1.1" fill="#fff" opacity=".22"/>
</svg>`;
}

/** Side view: locomotive pulling two coaches, for lists. */
export function TrainSide({ size = 120, className }: { size?: number; className?: string }) {
  const coach = (x: number) => (
    <g key={x}>
      <rect x={x} y="14" width="58" height="30" rx="4" fill="#9E2424" />
      <rect x={x} y="11" width="58" height="6" rx="3" fill="#6B1313" />
      {[4, 16, 28, 40].map((dx) => <rect key={dx} x={x + dx} y="20" width="9" height="9" rx="1.5" fill="#BFE3FF" />)}
      <rect x={x} y="33" width="58" height="2.5" fill="#F5B800" />
      <rect x={x + 3} y="44" width="52" height="3" fill="#1F2937" />
      {[8, 18, 40, 50].map((dx) => <circle key={dx} cx={x + dx} cy="49" r="4" fill="#1F2937" />)}
    </g>
  );
  return (
    <svg viewBox="0 0 200 60" width={size} height={(size * 60) / 200} className={className} aria-hidden="true">
      <ellipse cx="100" cy="56" rx="96" ry="2.5" fill="#000" opacity=".15" />
      <rect x="0" y="53" width="200" height="2" fill="#6B7280" />
      {coach(80)}
      {coach(140)}
      <path d="M4 22 Q4 12 16 12 H74 V44 H4 Z" fill="#2F5597" />
      <rect x="4" y="9" width="70" height="5" rx="2.5" fill="#14284A" />
      <path d="M6 20 Q7 15 14 15 H22 V27 H6 Z" fill="#BFE3FF" />
      <rect x="30" y="18" width="10" height="10" rx="1.5" fill="#BFE3FF" />
      <rect x="4" y="30" width="70" height="3" fill="#F5B800" />
      <rect x="4" y="36" width="70" height="2" fill="#D92D20" />
      <rect x="2" y="40" width="5" height="3" rx="1" fill="#FFF4B8" />
      <rect x="6" y="44" width="66" height="3" fill="#1F2937" />
      {[14, 26, 52, 64].map((cx) => <circle key={cx} cx={cx} cy="49" r="4.5" fill="#1F2937" />)}
    </svg>
  );
}
