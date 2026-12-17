import sharp from "sharp";
import type { PosterRenderData } from "./ai_poster.service";
import { AIError } from "./ai_error";
import { iconSvg, illustrationSvg, chooseIllustration, type PosterIcon } from "./poster_visuals";

export interface RenderedPoster {
  buffer: Buffer;
  width: number;
  height: number;
  mimeType: "image/png";
  fileName: string;
}

const sizes = {
  "1:1": [1080, 1080], "4:5": [1080, 1350],
  "9:16": [1080, 1920], "16:9": [1920, 1080],
} as const;

const palettes = {
  tech: ["#1259A7", "#F6D34E"],
  corporate: ["#164A80", "#F3C760"],
  hospitality: ["#176A70", "#F7CD85"],
  retail: ["#286248", "#F9D46B"],
  creative: ["#593995", "#F6AE76"],
} as const;

const defaults = {
  tech: "geometric", corporate: "split", hospitality: "full_background",
  retail: "curved", creative: "editorial",
} as const;

type Box = { x: number; y: number; w: number; h: number };
type Layout = "full_background" | "split" | "curved" | "editorial" | "geometric" | "minimal";

const FONT = "Arial, Noto Sans, DejaVu Sans, sans-serif";
const esc = (s: string) => s.normalize("NFC").replace(/[\x00-\x1f]/g, " ")
  .replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;")
  .replace(/"/g, "&quot;").replace(/'/g, "&apos;");
const color = (s: string | undefined, fallback: string) =>
  s && /^#[0-9a-f]{6}$/i.test(s) ? s : fallback;

function mix(a: string, b: string, t: number): string {
  return "#" + [1, 3, 5].map(i => Math.round(parseInt(a.slice(i, i + 2), 16) * (1 - t)
    + parseInt(b.slice(i, i + 2), 16) * t).toString(16).padStart(2, "0")).join("");
}

function ink(h: string): string {
  const a = [1, 3, 5].map(i => {
    const v = parseInt(h.slice(i, i + 2), 16) / 255;
    return v <= .04045 ? v / 12.92 : ((v + .055) / 1.055) ** 2.4;
  });
  return .2126 * a[0]! + .7152 * a[1]! + .0722 * a[2]! > .179 ? "#142334" : "#FFFFFF";
}

// Conservative glyph-width estimates with Vietnamese combining marks removed.
function measure(s: string, fs: number, bold = false): number {
  return Array.from(s.normalize("NFD").replace(/\p{M}/gu, "")).reduce((n, ch) =>
    n + (/\s/.test(ch) ? .33 : /[ilI.,:;!'|]/.test(ch) ? .31
      : /[MW@%]/.test(ch) ? .97 : /[A-ZĐ]/.test(ch) ? .77
      : /[0-9]/.test(ch) ? .62 : .63), 0) * fs * (bold ? 1.045 : 1);
}

function wrap(s: string, w: number, fs: number, bold = false): string[] {
  const result: string[] = [];
  let line = "";
  for (const word of s.replace(/\s+/g, " ").trim().split(" ")) {
    if (!word) continue;
    const next = line ? line + " " + word : word;
    if (measure(next, fs, bold) <= w) { line = next; continue; }
    if (line) result.push(line);
    line = "";
    for (const ch of Array.from(word)) {
      if (line && measure(line + ch, fs, bold) > w) { result.push(line); line = ""; }
      line += ch;
    }
  }
  if (line) result.push(line);
  return result;
}

function fit(s: string, w: number, max: number, min: number, maxLines: number, bold = false) {
  if (!s.trim() || w <= 0) return null;
  for (let fs = max; fs >= min; fs--) {
    const lines = wrap(s, w, fs, bold);
    if (lines.length <= maxLines) return { fs, lines, h: Math.ceil(fs * 1.22) * lines.length };
  }
  return null;
}

const rect = (x: number, y: number, w: number, h: number, fill: string, r = 0, extra = "") =>
  `<rect x="${x}" y="${y}" width="${w}" height="${h}" rx="${r}" fill="${fill}" ${extra}/>`;
const circle = (x: number, y: number, r: number, fill: string, extra = "") =>
  `<circle cx="${x}" cy="${y}" r="${r}" fill="${fill}" ${extra}/>`;
const line = (x: number, y: number, x2: number, y2: number, stroke: string, sw = 2) =>
  `<path d="M ${x} ${y} L ${x2} ${y2}" stroke="${stroke}" stroke-width="${sw}" stroke-linecap="round"/>`;
const text = (s: string, x: number, y: number, fs: number, fill: string, weight = 400, extra = "") =>
  `<text x="${x}" y="${y + fs}" font-family="${FONT}" font-size="${fs}" font-weight="${weight}" fill="${fill}" ${extra}>${esc(s)}</text>`;
function linesText(lines: string[], x: number, y: number, fs: number, fill: string, weight = 400) {
  return lines.map((s, i) => text(s, x, y + i * Math.ceil(fs * 1.22), fs, fill, weight)).join("");
}
function svg(body: string, w: number, h: number): Buffer {
  return Buffer.from(`<svg xmlns="http://www.w3.org/2000/svg" width="${w}" height="${h}" viewBox="0 0 ${w} ${h}">${body}</svg>`);
}

function dots(x: number, y: number, fill: string, cols = 5, rows = 4) {
  let s = "";
  for (let i = 0; i < cols; i++) for (let j = 0; j < rows; j++)
    s += circle(x + i * 19, y + j * 19, 3.5, fill, 'opacity=".6"');
  return s;
}

// Display typography is laid out independently from the plain supporting copy.
// A recognized role/level prefix is kept intact but smaller, while the job name
// becomes the focal point. All words are retained (no AI paraphrase or truncation).
function titleArtwork(
  title: string, layout: Layout, lang: string, x: number, y: number, w: number,
  maxFs: number, minFs: number, primary: string, accent: string, deep: string,
  headingFill: string, maxHeight: number, allowCompact: boolean,
): { markup: string; h: number } | null {
  const raw = title.normalize("NFC").replace(/\s+/g, " ").trim();
  if (!raw) return null;
  const editorial = layout === "editorial";
  const minimal = layout === "minimal";
  const normal = editorial || minimal;
  const angle = layout === "geometric" ? -4.5 : layout === "curved" ? -3.2
    : layout === "full_background" ? -3.5 : layout === "split" ? -2.8 : minimal ? -1.7 : 0;
  const displayFace = editorial
    ? "Georgia, Noto Serif, DejaVu Serif, serif"
    : "Arial Black, Arial, Noto Sans, DejaVu Sans, sans-serif";
  const upper = (s: string) => normal ? s : s.toLocaleUpperCase(lang);
  const prefixMatch = raw.match(/^(nhân viên|chuyên viên|thực tập sinh|trưởng nhóm|trưởng phòng|phó phòng|cộng tác viên|giám đốc|kỹ sư|senior|junior|fresher|middle|lead|intern|graduate|principal|staff|entry[- ]level)\s+(.+)$/iu);
  const pref = prefixMatch?.[1] ?? "";
  const job = prefixMatch?.[2] ?? raw;
  const inner = w - 42;
  if (inner < 50 || maxHeight < 24) return null;

  type Row = { value: string; fs: number; prefix: boolean; tw: number; rh: number };
  const width = (s: string, fs: number, small: boolean) =>
    measure(s, fs, true) * (small ? 1.02 : 1.07) + 5;
  // Keep a complete word together even for hyphenated and accented titles.
  function cleanWrap(s: string, fs: number, maxWidth: number, small: boolean): string[] | null {
    const words = s.split(" ");
    const rows: string[] = [];
    let value = "";
    for (const word of words) {
      if (width(word, fs, small) > maxWidth) return null;
      const next = value ? value + " " + word : word;
      if (value && width(next, fs, small) > maxWidth) {
        rows.push(value);
        value = word;
      } else value = next;
    }
    if (value) rows.push(value);
    return rows;
  }
  const gap = normal ? 1 : 4;
  const geometry = (rs: Row[]) => {
    const blockH=rs.reduce((a,r)=>a+r.rh,0)+gap*(rs.length-1);
    const blockW=Math.min(w-32,Math.max(...rs.map(r=>r.tw+26))+7);
    const reserve=Math.ceil(Math.abs(Math.sin(angle*Math.PI/180))*blockW/2)+5;
    return {blockH,blockW,reserve,h:blockH+reserve*2};
  };
  let rows: Row[] | null = null;
  for (let fs = maxFs; fs >= minFs; fs--) {
    const pfs = Math.max(17, Math.round(fs * .56));
    const pl = pref ? cleanWrap(pref.toLocaleUpperCase(lang), pfs, inner-22, true) : [];
    const ml = cleanWrap(upper(job), fs, inner-22, false);
    if (!pl || !ml || pl.length > 1 || ml.length > (pref ? 2 : 3)) continue;
    const candidate: Row[] = [
      ...pl.map(value => ({value,fs:pfs,prefix:true,tw:width(value,pfs,true),rh:Math.ceil(pfs*1.18)+8})),
      ...ml.map(value => ({value,fs,prefix:false,tw:width(value,fs,false),rh:Math.ceil(fs*1.18)+(normal?6:14)})),
    ];
    if (geometry(candidate).h<=maxHeight) { rows=candidate; break; }
  }
  // Extremely long level labels fall back to unmodified wording. No lost text.
  if (!rows && (allowCompact || !pref)) {
    // Compact fallback for the square format: use the complete title in a
    // single display block without artificially separating the level prefix.
    for (let fs=maxFs;fs>=minFs;fs--) {
      const ls=cleanWrap(upper(raw),fs,inner-22,false);
      if (!ls || ls.length>3) continue;
      const candidate=ls.map(value=>({value,fs,prefix:false,tw:width(value,fs,false),rh:Math.ceil(fs*1.18)+(normal?6:14)}));
      if(geometry(candidate).h<=maxHeight){rows=candidate;break;}
    }
  }
  if (!rows) return null;
  const {blockH,blockW,reserve}=geometry(rows);
  const bx=x+16, by=y+reserve;
  let cy=by, markup="";
  const tiltedRibbon = (rx:number,ry:number,rw:number,rh:number,bg:string,slant=13) =>
    `<path d="M ${rx+slant} ${ry} H ${rx+rw} L ${rx+rw-slant} ${ry+rh} H ${rx} Z" fill="${bg}"/>`;
  function glyph(s:string,tx:number,ty:number,fs:number,fill:string,small:boolean,italic=false,extra="") {
    return `<text x="${tx}" y="${ty+fs}" font-family="${small?FONT:displayFace}" font-size="${fs}" font-weight="${small?800:900}" font-style="${italic?"italic":"normal"}" fill="${fill}" ${extra}>${esc(s)}</text>`;
  }
  for (const [i,r] of rows.entries()) {
    const last = i===rows.length-1;
    const inset = i===0?0:Math.min(11,Math.round(r.fs*.09));
    const rx = bx+inset, rw=Math.min(blockW-inset,Math.ceil(r.tw)+22);
    const ty=cy+(r.rh-Math.ceil(r.fs*1.12))/2;
    if (layout === "geometric") {
      const bg=r.prefix?mix(deep,primary,.38):last?accent:primary;
      markup+=tiltedRibbon(rx+3,cy+5,rw,r.rh,deep,13);
      markup+=tiltedRibbon(rx,cy,rw,r.rh,bg,13);
      markup+=glyph(r.value,rx+13,ty-1,r.fs,ink(bg),r.prefix,!r.prefix);
    } else if (layout === "split") {
      const bg=r.prefix?mix(deep,primary,.28):last?accent:mix(primary,deep,.19);
      markup+=tiltedRibbon(rx,cy,rw,r.rh,bg,8);
      markup+=rect(rx+3,cy+5,4,r.rh-10,r.prefix?accent:ink(bg),1);
      markup+=glyph(r.value,rx+12,ty-1,r.fs,ink(bg),r.prefix,!r.prefix);
    } else if (layout === "full_background") {
      if (r.prefix) {
        markup+=glyph(r.value,rx+2,ty,r.fs,"#FFFFFF",true,false);
        markup+=line(rx+2,cy+r.rh-3,rx+Math.min(r.tw,115),cy+r.rh-3,accent,4);
      } else {
        const bg=last?accent:mix(deep,"#FFFFFF",.08);
        markup+=tiltedRibbon(rx+3,cy+5,rw,r.rh,deep,7);
        markup+=tiltedRibbon(rx,cy,rw,r.rh,bg,7);
        markup+=glyph(r.value,rx+12,ty,r.fs,ink(bg),false,true);
      }
    } else if (layout === "curved") {
      const bg=r.prefix?primary:last?accent:mix(primary,"#FFFFFF",.86);
      markup+=rect(rx+3,cy+4,rw,r.rh,mix(deep,"#FFFFFF",.70),Math.min(18,r.rh/3));
      markup+=rect(rx,cy,rw,r.rh,bg,Math.min(18,r.rh/3));
      markup+=glyph(r.value,rx+11,ty,r.fs,ink(bg),r.prefix,false);
    } else if (editorial) {
      if (r.prefix) {
        markup+=rect(rx,cy+7,5,r.rh-11,primary,1);
        markup+=glyph(r.value,rx+13,ty,r.fs,deep,true,false);
      } else {
        if(last) markup+=rect(rx+2,cy+r.rh*.77,Math.min(r.tw+4,rw),Math.max(7,r.rh*.15),accent,2,'opacity=".68"');
        markup+=glyph(r.value,rx+3,ty,r.fs,deep,false,true);
      }
    } else {
      if (r.prefix) {
        markup+=glyph(r.value,rx+2,ty,r.fs,deep,true,false);
      } else {
        if(last) {
          markup+=rect(rx,cy+r.rh*.52,rw,r.rh*.45,mix(accent,"#FFFFFF",.68),3);
          markup+=line(rx+1,cy+r.rh-1,rx+rw-3,cy+r.rh-1,primary,4);
        }
        markup+=glyph(r.value,rx+4,ty,r.fs,headingFill,false,false);
      }
    }
    cy+=r.rh+gap;
  }
  const rotated = angle
    ? `<g transform="rotate(${angle} ${bx+blockW/2} ${by+blockH/2})">${markup}</g>`
    : markup;
  return {markup:rotated,h:blockH+reserve*2};
}

function heroDecoration(b: Box, layout: Layout, primary: string, accent: string, deep: string, photo: boolean) {
  const { x, y, w, h } = b;
  let s = "";
  if (layout === "geometric") {
    s += `<path d="M ${x+w*.55} ${y} H ${x+w} V ${y+h} L ${x+w*.25} ${y+h} Z" fill="${primary}"/>`;
    s += `<path d="M ${x+w*.83} ${y} H ${x+w} V ${y+h*.45} Z" fill="${accent}"/>`;
    if (!photo) s += `<path d="M ${x+w*.76} ${y+h*.1} L ${x+w*.96} ${y+h*.3} L ${x+w*.71} ${y+h*.65}" stroke="${accent}" stroke-width="12" fill="none"/>`;
  } else if (layout === "curved") {
    s += circle(x+w*.86,y+h*.46,h*.46,mix(primary,"#FFFFFF",.75));
    s += circle(x+w*.96,y+h*.82,h*.34,accent,'opacity=".75"');
    s += `<path d="M ${x} ${y+h*.86} Q ${x+w*.4} ${y+h*.7} ${x+w} ${y+h*.96} V ${y+h} H ${x} Z" fill="${primary}" opacity=".13"/>`;
  } else if (layout === "editorial") {
    s += rect(x+w*.73,y,w*.27,h,accent,0,'opacity=".22"');
    s += line(x+18,y+h-18,x+w-18,y+h-18,primary,3);
  } else if (layout === "minimal") {
    s += rect(x+w*.92,y,8,h,primary);
    s += circle(x+w*.96,y+h*.2,h*.12,"none",`stroke="${accent}" stroke-width="5"`);
  } else {
    s += `<path d="M ${x+w*.60} ${y} Q ${x+w*.93} ${y+h*.35} ${x+w*.67} ${y+h} H ${x+w} V ${y} Z" fill="${mix(primary,"#FFFFFF",.28)}" opacity=".55"/>`;
    s += `<path d="M ${x+w*.8} ${y+h} Q ${x+w*.96} ${y+h*.55} ${x+w} ${y+h*.57} V ${y+h} Z" fill="${accent}"/>`;
  }
  if (!photo && layout !== "minimal" && layout !== "editorial") {
    s += circle(x+w*.86,y+h*.27,h*.16,"none",`stroke="${layout==="curved"?deep:accent}" stroke-width="3" opacity=".55"`);
    s += dots(x+w*.78,y+h*.66,layout==="curved"?deep:accent,4,3);
  }
  return s;
}

export async function renderRecruitmentPoster(data: PosterRenderData): Promise<RenderedPoster> {
  const [W, H] = sizes[data.design.ratio];
  const { content: c, design: d, facts: f, company } = data;
  const source = d.imagePlacement === "none" ? null : data.sourceImage;
  const photo = !!source;
  let layout: Layout = d.layout === "auto" ? defaults[d.style] : d.layout;
  if (photo && d.imagePlacement === "background") layout = "full_background";
  if (photo && d.imagePlacement === "illustration" && layout === "full_background") layout = "split";

  const [base, highlight] = palettes[d.style];
  const primary = color(d.primaryColor, source && d.useImageColors
    ? mix(color(source.dominantColor, base), base, .78) : base);
  const accent = color(d.accentColor, highlight);
  const deep = mix(primary, "#07162D", .68);
  const light = layout === "curved" || layout === "editorial" || layout === "minimal";
  const professional = layout === "editorial" || layout === "minimal";
  const page = layout === "curved" ? mix(primary, "#FFFCF4", .94) : mix(primary,"#FFFFFF",.95);
  const bodyInk = "#152B40";
  const muted = mix(bodyInk, "#FFFFFF", .28);
  const wide = W > H, tall = H >= 1700;
  const margin = 44;
  const footerH = wide ? 148 : tall ? 172 : H===1080 ? 142 : 158;
  const footerY = H - footerH - margin;
  let sourceAspect = 1;
  if(source && layout === "split" && !wide && H > 1080) {
    try {
      const md=await sharp(source.buffer).metadata();
      const rotated=md.orientation!==undefined && md.orientation>=5 && md.orientation<=8;
      sourceAspect=rotated?(md.height??1)/(md.width??1):(md.width??1)/(md.height??1);
    } catch { throw new AIError(422,"Không thể đọc ảnh minh họa."); }
  }
  const sidePhoto = photo && layout === "split" && !wide && H > 1080 && sourceAspect <= (tall ? .65 : .90);
  const header: Box = sidePhoto
    ? { x: margin, y: margin, w: 600, h: Math.round(H * (tall ? .35 : .34)) }
    : wide
    ? { x: margin, y: margin, w: 765, h: footerY - margin - 20 }
    : { x: margin, y: margin, w: W - margin * 2, h: Math.round(H * (tall ? .43 : H === 1080 ? .43 : .42)) };
  const details: Box = sidePhoto
    ? { x: margin, y: header.y + header.h + 20, w: header.w, h: footerY - header.y - header.h - 40 }
    : wide
    ? { x: header.x + header.w + 30, y: margin, w: W - header.x - header.w - 30 - margin, h: footerY - margin - 20 }
    : { x: margin, y: header.y + header.h + 20, w: W - margin * 2, h: footerY - header.y - header.h - 40 };

  // The photo is a foreground design element instead of a dark background behind all copy.
  const full = photo && layout === "full_background";
  let imageBox: Box | null = null;
  if (photo && !full) {
    if (sidePhoto) {
      imageBox = { x: header.x + header.w + 18, y: margin, w: W - 2*margin - header.w - 18, h: footerY - margin - 20 };
    } else if (layout === "editorial" && !wide) {
      imageBox = { x: header.x + 15, y: header.y + 15, w: header.w - 30, h: Math.round(header.h * .34) };
    } else if (wide) {
      imageBox = { x: header.x + 20, y: header.y + 20, w: header.w - 40, h: Math.round(header.h * .40) };
    } else {
      const frac = layout === "editorial" ? .40 : layout === "minimal" ? .35 : .43;
      imageBox = { x: header.x + Math.round(header.w * (1-frac)) - 10, y: header.y + 14,
        w: Math.round(header.w * frac), h: header.h - 28 };
    }
  }
  const pad = wide ? 38 : 34;
  let hx = header.x + pad, hy = header.y + pad;
  let hw = header.w - 2*pad, hh = header.h - 2*pad;
  if (imageBox && !sidePhoto) {
    if (wide || layout === "editorial") { hy = imageBox.y + imageBox.h + 20; hh = header.y + header.h - pad - hy; }
    else hw = imageBox.x - hx - 20;
  } else if (full && !wide) {
    hw = Math.round(header.w * .65) - pad;
  }
  const artKind = chooseIllustration(c.jobTitle, company.industry, d.style);
  // Reserve a graphic focal point for posters without a photograph.
  const heroArtSize = !photo ? Math.min(wide ? 200 : tall ? 270 : 220, Math.round(header.h*.57)) : 0;
  if(heroArtSize) hw -= heroArtSize+10;
  const vi = c.language === "vi";
  const heroSub = light ? muted : "#E4EEFA";
  const headingFill = light ? deep : "#FFFFFF";
  // A compact, distinct accent label and featured title. Always fit to available space.
  let heroText = "";
  let fittedHero = false;
  const companyName = company.name.trim();
  const meta: Array<{value: string; icon: PosterIcon}> = [
    {value:c.location,icon:"pin"},
    {value:c.employmentLabel,icon:"clock"},
    {value:f.hiringCountLabel,icon:"users"},
  ];
  for (let scale=1; scale>=.53; scale-=.04) {
    let y=hy;
    const F = (n:number) => Math.round(n*scale);
    const companyFit = fit(companyName, hw, F(24), Math.max(14,F(17)), 2, true);
    const headlineFit = fit(c.headline.toLocaleUpperCase(c.language), hw-32, F(36), Math.max(15,F(19)), 2, true);

    const salaryFit = fit(f.salaryLabel, hw-64, F(36), Math.max(16,F(20)), 2, true);
    if (!companyFit || !headlineFit || !salaryFit) continue;
    let out = linesText(companyFit.lines,hx,y,companyFit.fs,heroSub,700);
    y += companyFit.h + F(18);
    const labelW = Math.min(hw, Math.max(...headlineFit.lines.map(l=>measure(l,headlineFit.fs,true)))+32);
    const labelH = headlineFit.h+12;
    const labelFill = professional ? deep : light?accent:(layout==="geometric"?accent:mix(deep,"#FFFFFF",.18));
    out += rect(hx,y,labelW,labelH,labelFill,layout==="curved"?15:5);
    out += linesText(headlineFit.lines,hx+16,y+3,headlineFit.fs,ink(labelFill),800);
    y += labelH+F(12);
    // Lay out the salary and metadata first at a relative origin.
    // Their measured height becomes the exact remaining budget for the title.
    const salaryBg = light ? primary : (layout==="geometric"?"#FFFFFF":accent);
    const salaryW = Math.min(hw,Math.max(...salaryFit.lines.map(l=>measure(l,salaryFit.fs,true)))+64);
    const salaryIcon=Math.min(32,Math.round(salaryFit.fs*.94));
    let tail=rect(hx,0,salaryW,salaryFit.h+16,salaryBg,8)
      +iconSvg("wallet",hx+13,(salaryFit.h+16-salaryIcon)/2,salaryIcon,ink(salaryBg))
      +linesText(salaryFit.lines,hx+48,5,salaryFit.fs,ink(salaryBg),800);
    let mx=hx, my=salaryFit.h+16+F(14), rowHeight=0, validChips=true;
    const chipFont=F(21);
    for(const item of meta) {
      if(!item.value) continue;
      const chip=fit(item.value,hw-48,chipFont,Math.max(13,F(15)),2,true);
      if (!chip) {validChips=false;break;}
      const ico=Math.max(15,Math.round(chip.fs*.91));
      const cw=Math.min(hw,Math.max(...chip.lines.map(s=>measure(s,chip.fs,true)))+ico+28);
      const ch=chip.h+12;
      if(mx+cw>hx+hw+.5){mx=hx;my+=rowHeight+7;rowHeight=0;}
      tail+=rect(mx,my,cw,ch,light?mix(primary,"#FFFFFF",.89):mix(deep,"#FFFFFF",.20),ch/2);
      tail+=iconSvg(item.icon,mx+10,my+(ch-ico)/2,ico,light?deep:"#FFFFFF");
      tail+=linesText(chip.lines,mx+ico+17,my+3,chip.fs,light?deep:"#FFFFFF",600);
      mx+=cw+7;rowHeight=Math.max(rowHeight,ch);
    }
    if(!validChips) continue;
    const tailH=my+rowHeight;
    const titleFit=titleArtwork(c.jobTitle,layout,c.language,hx,y,hw,
      F(wide?88:tall?108:photo?94:106),Math.max(23,F(48)),primary,accent,deep,headingFill,
      hy+hh-y-tailH-F(14),scale<=.74);
    if(!titleFit) continue;
    out+=titleFit.markup;
    y+=titleFit.h+F(14);
    out+=`<g transform="translate(0,${y})">${tail}</g>`;
    my=y+tailH;rowHeight=0;
    if(my+rowHeight<=hy+hh) {
      const offset=Math.round((hy+hh-my-rowHeight)*(wide || tall ? .42 : .25));
      heroText=`<g transform="translate(0,${offset})">${out}</g>`;fittedHero=true;break;
    }
  }
  if(!fittedHero) throw new AIError(422, "Tiêu đề hoặc thông tin tuyển dụng quá dài cho bố cục. Hãy rút gọn hoặc đổi tỷ lệ.");

  const sections = [
    { title: vi ? "Yêu cầu" : "Requirements", items: c.requirements, tone: primary, icon: "target" as const },
    { title: vi ? "Quyền lợi" : "Benefits", items: c.benefits, tone: mix(primary,"#0C8066",.60), icon: "gift" as const },
  ].filter(s => s.items.length > 0);
  // Fit content independently of the heading. For stories, use two full-width panels.
  const stacked = sidePhoto || tall || (wide && sections.length === 2);
  const gap = 18;
  let detailsMarkup = "";
  if (sections.length) {
    for (let fs = tall ? (sidePhoto?34:39) : wide ? 38 : H===1080 ? 28 : 32; fs >= 19; fs--) {
      const titleSize=Math.round(fs*1.22);
      const panelW = stacked || sections.length===1 ? details.w : (details.w-gap)/2;
      const panelPad=professional?24:26;
      const lineH=Math.ceil(fs*1.25);
      const computed=sections.map(sec=>{
        const rows=sec.items.map(item=>wrap(item,panelW-2*panelPad-28,fs));
        const titleLines=wrap(sec.title,panelW-2*panelPad-54,titleSize,true);
        const used=panelPad+(professional?15:0)+titleLines.length*Math.ceil(titleSize*1.25)+17+
          rows.reduce((a,row)=>a+row.length*lineH+Math.round(fs*.43),0)+panelPad;
        return { ...sec, rows, titleLines, used };
      });
      const total=stacked?computed.reduce((sum,s)=>sum+s.used,0)+gap*(computed.length-1):Math.max(...computed.map(s=>s.used));
      if(total>details.h) continue;
      // Fill remaining height with breathing room, up to a sensible cap (no giant empty boxes).
      const surplus=details.h-total;
      const extra=stacked?Math.max(0,surplus/computed.length):Math.max(0,surplus);
      let x=details.x,y=details.y,markup="";
      for(const sec of computed) {
        const panelH=stacked?sec.used+extra:total+extra;
        const panelBg=professional?"#FFFFFF":mix(sec.tone,"#FFFFFF",.96);
        const corner=layout==="curved"?26:professional?5:18;
        if (layout === "minimal") {
          markup+=line(x+panelPad,y+3,x+panelW-panelPad,y+3,sec.tone,4);
        } else if (layout === "editorial") {
          markup+=rect(x,y,panelW,panelH,"#FFFFFF",4);
          markup+=rect(x,y,5,panelH,sec.tone,2);
        } else {
          markup+=rect(x,y+5,panelW,panelH,mix(deep,"#FFFFFF",.89),corner);
          markup+=rect(x,y,panelW,panelH,panelBg,corner,`stroke="${mix(sec.tone,"#FFFFFF",.84)}" stroke-width="2"`);
        }
        const free=Math.max(0,panelH-sec.used);
        const rowGap=Math.round(fs*.43)+Math.min(18,free/Math.max(1,sec.rows.length)*.45);
        let cy=y+panelPad+Math.min(28,free*.18);
        if (professional) {
          markup+=rect(x+panelPad,cy,32,6,sec.tone,3);
          cy+=15;
          markup+=iconSvg(sec.icon,x+panelPad,cy+5,titleSize,sec.tone);
          markup+=linesText(sec.titleLines,x+panelPad+titleSize+11,cy,titleSize,deep,800);
        } else {
          const barH=sec.titleLines.length*Math.ceil(titleSize*1.25)+10;
          markup+=rect(x+panelPad-5,cy-4,panelW-2*panelPad+10,barH,sec.tone,10);
          markup+=iconSvg(sec.icon,x+panelPad+4,cy+4,titleSize,ink(sec.tone));
          markup+=linesText(sec.titleLines,x+panelPad+titleSize+15,cy,titleSize,ink(sec.tone),800);
        }
        cy+=sec.titleLines.length*Math.ceil(titleSize*1.25)+17;
        for(const row of sec.rows) {
          const bubble=Math.min(10,fs*.36);
          markup+=circle(x+panelPad+9,cy+fs*.67,bubble,sec.tone);
          markup+=iconSvg("check",x+panelPad+9-bubble*.73,cy+fs*.67-bubble*.73,bubble*1.46,ink(sec.tone));
          markup+=linesText(row,x+panelPad+28,cy,fs,bodyInk);
          cy+=row.length*lineH+rowGap;
        }
        // An industry illustration only uses unused space; it never covers copy.
        const spare=y+panelH-panelPad-cy;
        if(spare>=72) {
          const artSize=Math.min(156,spare-4,panelW*.34);
          markup+=illustrationSvg(sec.icon==="target"?"clipboard":"reward",x+panelW-panelPad-artSize,y+panelH-panelPad-artSize,artSize,sec.tone,accent);
        }
        if(stacked)y+=panelH+gap;else x+=panelW+gap;
      }
      detailsMarkup=markup;
      break;
    }
    if(!detailsMarkup) throw new AIError(422,"Nội dung yêu cầu và quyền lợi quá dài. Hãy rút gọn từng dòng hoặc chọn tỷ lệ dọc 9:16.");
  }

  // Different poster styles keep their own silhouettes and image crops.
  const hdrBg = light ? (layout==="curved"?mix(primary,"#FFFDF6",.90):"#FFFFFF") : deep;
  let background=rect(0,0,W,H,page);
  background+=circle(W-45,55,225,mix(primary,"#FFFFFF",.86));
  if(layout==="geometric") {
    background+=`<path d="M 0 ${H*.77} L ${W*.28} ${H} H 0 Z" fill="${primary}" opacity=".17"/>`;
    background+=dots(W-180,H-245,primary,6,4);
  } else if(layout==="curved") {
    background+=circle(25,H-80,175,mix(accent,"#FFFFFF",.46));
  } else if(professional) {
    background+=rect(0,0,12,H,primary);
  }

  const heroBase = rect(header.x,header.y,header.w,header.h,hdrBg,layout==="curved"?32:18)
    + heroDecoration(header,layout,primary,accent,deep,photo);
  const heroClip = `<defs><clipPath id="heroClip">${rect(header.x,header.y,header.w,header.h,"white",layout==="curved"?32:18)}</clipPath></defs>`;
  const pre = background + heroClip + `<g clip-path="url(#heroClip)">${heroBase}</g>`;
  let finalLayer="";
  const layers:sharp.OverlayOptions[]=[];
  try {
    layers.push({input:svg(pre,W,H),left:0,top:0});
    if(source) {
      if(full) {
        // Full-size photo, only the header's text side is shaded. The image remains
        // visible above and around the readable content cards.
        const img=await sharp(source.buffer).rotate().resize(W,H,{fit:"cover",position:"attention"}).ensureAlpha().png().toBuffer();
        layers.push({input:img,left:0,top:0});
        finalLayer+=`<defs><linearGradient id="screen" x1="0%" x2="100%" y1="0%" y2="0%"><stop stop-color="${deep}" stop-opacity=".96"/><stop offset="56%" stop-color="${deep}" stop-opacity=".82"/><stop offset="100%" stop-color="${deep}" stop-opacity=".04"/></linearGradient></defs>`;
        // Wide format needs the complete left text column to remain readable.
        finalLayer+=rect(header.x,header.y,header.w,header.h,wide?deep:"url(#screen)",18,wide?'opacity=".88"':"");
        finalLayer+=rect(details.x-8,details.y-8,details.w+16,details.h+16,page,22,'opacity=".95"');
        finalLayer+=rect(header.x,header.y,9,header.h,accent,4);
      } else if(imageBox) {
        const p=imageBox;
        const pw=Math.round(p.w),ph=Math.round(p.h);
        let mask:string;
        if(layout==="curved") mask=`<path d="M 0 ${ph*.32} A ${pw/2} ${ph*.32} 0 0 1 ${pw} ${ph*.32} V ${ph*.92} Q ${pw} ${ph} ${pw*.88} ${ph} H ${pw*.12} Q 0 ${ph} 0 ${ph*.92} Z" fill="white"/>`;
        else if(layout==="geometric") mask=`<path d="M ${pw*.13} 0 H ${pw} V ${ph*.85} L ${pw*.82} ${ph} H 0 Z" fill="white"/>`;
        else if(layout==="split") mask=`<path d="M ${pw*.08} 0 H ${pw} V ${ph} H ${pw*.08} Q 0 ${ph} 0 ${ph*.89} V ${ph*.11} Q 0 0 ${pw*.08} 0 Z" fill="white"/>`;
        else mask=rect(0,0,pw,ph,"white",layout==="editorial"?3:14);
        let img=await sharp(source.buffer).rotate().resize(pw,ph,{fit:"cover",position:"attention"}).ensureAlpha().png().toBuffer();
        if(sidePhoto && sourceAspect > (pw/ph)*2.4) {
          const md=await sharp(source.buffer).metadata();
          const ow=md.width??pw,oh=md.height??ph;
          if(ow/oh > (pw/ph)*2.4) {
            const bg=await sharp(img).blur(28).modulate({brightness:.62,saturation:.75}).png().toBuffer();
            const actual=await sharp(source.buffer).rotate().resize(pw-28,Math.round(ph*.65),{fit:"inside"}).png().toBuffer({resolveWithObject:true});
            const left=Math.round((pw-actual.info.width)/2),top=Math.round((ph-actual.info.height)*.40);
            const frame=svg(rect(left-7,top-7,actual.info.width+14,actual.info.height+14,"#FFFFFF",8),pw,ph);
            img=await sharp(bg).composite([{input:frame,left:0,top:0},{input:actual.data,left,top}]).png().toBuffer();
          }
        }
        img=await sharp(img).composite([{input:svg(mask,pw,ph),blend:"dest-in"}]).png().toBuffer();
        layers.push({input:img,left:Math.round(p.x),top:Math.round(p.y)});
        if(layout==="geometric") finalLayer+=`<path d="M ${p.x+p.w*.73} ${p.y+p.h} H ${p.x+p.w} V ${p.y+p.h*.73} Z" fill="${accent}"/>`;
        if(layout==="editorial") finalLayer+=rect(p.x,p.y+p.h-9,p.w,9,primary);
        if(sidePhoto) {
          finalLayer+=`<path d="M ${p.x} ${p.y+p.h*.86} L ${p.x+p.w} ${p.y+p.h*.70} V ${p.y+p.h} H ${p.x} Z" fill="${primary}" opacity=".85"/>`;
          finalLayer+=`<path d="M ${p.x+p.w*.48} ${p.y+p.h} L ${p.x+p.w} ${p.y+p.h*.83} V ${p.y+p.h} Z" fill="${accent}"/>`;
          finalLayer+=dots(p.x+24,p.y+p.h-80,"#FFFFFF",4,3);
        }
      }
    }

    if(heroArtSize>0) {
      finalLayer+=illustrationSvg(artKind,header.x+header.w-pad-heroArtSize,
        header.y+(header.h-heroArtSize)/2,heroArtSize,primary,accent);
    } else if(imageBox) {
      const size=Math.min(175,Math.round(imageBox.w*.37),Math.round(imageBox.h*.37));
      if(size>=70) finalLayer+=illustrationSvg(artKind,imageBox.x+imageBox.w-size-13,
        imageBox.y+imageBox.h-size-13,size,primary,accent);
    } else if(full && !wide) {
      const size=Math.min(190,Math.round(header.w*.21));
      finalLayer+=illustrationSvg(artKind,header.x+header.w-size-32,header.y+header.h-size-26,size,primary,accent);
    }

    // The application email is a validated, explicitly provided user value.
    // It is never generated by the language model.
    const email=data.contactEmail?.trim()??"";
    const subtitle=email
      ? (vi? "Gửi CV về: " : "Send your CV to: ")+email
      : (vi?"Ứng tuyển qua Salio":"Apply via Salio");
    const fw=W-2*margin;
    const topH=Math.round(footerH*.52), footerGap=6, bottomH=footerH-topH-footerGap;
    function fitBand(value:string,width:number,height:number,maxFs:number,minFs:number,bold:boolean) {
      for(let fs=maxFs;fs>=minFs;fs--){
        const result=fit(value,width,fs,fs,2,bold);
        if(result && result.h<=height-10) return result;
      }
      return null;
    }
    const ctaFit=fitBand(c.callToAction,fw-120,topH,wide?49:47,20,true);
    const subFit=fitBand(subtitle,fw-138,bottomH,wide?34:32,15,true);
    if(!ctaFit||!subFit) throw new AIError(422,"Lời kêu gọi ứng tuyển hoặc email quá dài cho bố cục.");
    finalLayer+=heroText+detailsMarkup;
    const footerFg=ink(accent), bottomY=footerY+topH+footerGap;
    finalLayer+=rect(margin,footerY,fw,topH,accent,layout==="curved"?topH/2:13);
    finalLayer+=rect(margin,bottomY,fw,bottomH,deep,layout==="curved"?bottomH/2:13);
    const ctaY=footerY+(topH-ctaFit.h)/2;
    finalLayer+=ctaFit.lines.map((value,i)=>text(value,W/2,ctaY+i*Math.ceil(ctaFit.fs*1.22),ctaFit.fs,footerFg,900,'text-anchor="middle"')).join("");
    const mailSize=Math.min(30,bottomH-16);
    const subCenter=W/2+(mailSize+12)/2;
    const subWidth=Math.max(...subFit.lines.map(v=>measure(v,subFit.fs,true)));
    finalLayer+=iconSvg(email?"mail":"arrow",Math.max(margin+14,Math.round(subCenter-subWidth/2-mailSize-10)),
      bottomY+(bottomH-mailSize)/2,mailSize,accent);
    const subY=bottomY+(bottomH-subFit.h)/2;
    finalLayer+=subFit.lines.map((value,i)=>text(value,subCenter,subY+i*Math.ceil(subFit.fs*1.22),subFit.fs,"#FFFFFF",700,'text-anchor="middle"')).join("");
    finalLayer+=iconSvg("arrow",W-margin-48,footerY+(topH-26)/2,26,footerFg);
    layers.push({input:svg(finalLayer,W,H),left:0,top:0});
    const buffer=await sharp({create:{width:W,height:H,channels:3,background:page}})
      .composite(layers).png({compressionLevel:9,adaptiveFiltering:true}).toBuffer();
    if(buffer.length>10*1024*1024) throw new AIError(422,"Ảnh poster vượt quá 10 MB.");
    const slug=c.jobTitle.normalize("NFD").replace(/\p{M}/gu,"").replace(/đ/gi,"d")
      .replace(/[^a-z0-9]+/gi,"-").replace(/^-|-$/g,"").slice(0,70).toLowerCase()||"recruitment";
    return {buffer,width:W,height:H,mimeType:"image/png",fileName:`${slug}-${d.ratio.replace(":","x")}.png`};
  } catch(error) {
    if(error instanceof AIError) throw error;
    throw new AIError(500,"Không thể dựng ảnh tuyển dụng.");
  }
}
