// Self-contained vector graphics. No external URL, asset/font download or AI request.
export type PosterIcon =
  | "pin" | "clock" | "users" | "wallet" | "target" | "gift"
  | "check" | "mail" | "arrow" | "briefcase";
export type PosterIllustration =
  | "tech" | "accounting" | "retail" | "hotel" | "creative"
  | "health" | "education" | "business" | "clipboard" | "reward";

const iconPaths: Record<PosterIcon, string> = {
  pin: '<path d="M20 10c0 5-8 11-8 11S4 15 4 10a8 8 0 1 1 16 0Z"/><circle cx="12" cy="10" r="2.7"/>',
  clock: '<circle cx="12" cy="12" r="9"/><path d="M12 6v6l4 2.5"/>',
  users: '<circle cx="9" cy="8" r="3"/><path d="M3 21v-2a6 6 0 0 1 12 0v2M16 5a3 3 0 0 1 0 6M21 21v-2a5 5 0 0 0-4-5"/>',
  wallet: '<rect x="3" y="5" width="18" height="14" rx="3"/><path d="M3 9h18M15 13h6v4h-6a2 2 0 0 1 0-4Z"/>',
  target: '<circle cx="12" cy="12" r="9"/><circle cx="12" cy="12" r="5"/><path d="m12 12 8-8m-4 0h4v4"/>',
  gift: '<rect x="3" y="9" width="18" height="4" rx="1"/><path d="M5 13v8h14v-8M12 9v12M12 9C5 9 5 2 9 4c2 1 3 5 3 5Zm0 0c7 0 7-7 3-5-2 1-3 5-3 5Z"/>',
  check: '<path d="m5 12 4 4L19 6"/>',
  mail: '<rect x="2" y="5" width="20" height="14" rx="2"/><path d="m3 7 9 7 9-7"/>',
  arrow: '<path d="M4 12h15m-6-6 6 6-6 6"/>',
  briefcase: '<rect x="3" y="7" width="18" height="13" rx="2"/><path d="M8 7V4h8v3M3 12h18M10 12v3h4v-3"/>',
};

export function iconSvg(kind: PosterIcon, x: number, y: number, size: number, stroke: string) {
  return `<g transform="translate(${x} ${y}) scale(${size/24})" fill="none" stroke="${stroke}" stroke-width="2.1" stroke-linecap="round" stroke-linejoin="round">${iconPaths[kind]}</g>`;
}

const plain = (v: string) => v.normalize("NFD").replace(/\p{M}/gu,"").replace(/đ/gi,"d").toLowerCase();

export function chooseIllustration(jobTitle: string, industry: string | undefined, style: string): PosterIllustration {
  const s=plain(jobTitle+" "+(industry??""));
  if (/ke toan|kiem toan|tai chinh|ngan hang|account|audit|finance|banking/.test(s)) return "accounting";
  if (/y te|bac si|dieu duong|duoc si|medical|nurse|doctor|healthcare|pharmac/.test(s)) return "health";
  if (/giao vien|giang vien|giao duc|teacher|education|lecturer|tutor/.test(s)) return "education";
  if (/developer|lap trinh|phan mem|cong nghe thong tin|software|full.?stack|backend|frontend|ai engineer|data engineer|\bit\b/.test(s)) return "tech";
  if (/thiet ke|designer|marketing|truyen thong|content|creative|graphic|quang cao/.test(s)) return "creative";
  if (/khach san|nha hang|du lich|hotel|hospitality|restaurant|tourism|bep/.test(s)) return "hotel";
  if (/ban hang|thu ngan|retail|sales|shop|cua hang|nhan vien kinh doanh/.test(s)) return "retail";
  return style==="tech"?"tech":style==="creative"?"creative":style==="hospitality"?"hotel":style==="retail"?"retail":"business";
}

function tint(hex:string, other:string, amount:number) {
  return "#"+[1,3,5].map(i=>Math.round(parseInt(hex.slice(i,i+2),16)*(1-amount)+parseInt(other.slice(i,i+2),16)*amount).toString(16).padStart(2,"0")).join("");
}

// Slightly dimensional, color-coordinated, original industry art.
// The drawing uses a 112 × 112 logical canvas and remains crisp at export DPI.
export function illustrationSvg(kind:PosterIllustration,x:number,y:number,size:number,primary:string,accent:string) {
  const dark=tint(primary,"#07162D",.65);
  const pale=tint(primary,"#FFFFFF",.85), glow=tint(accent,"#FFFFFF",.55);
  const shadow=tint(primary,"#FFFFFF",.55);
  const r=(x:number,y:number,w:number,h:number,fill:string,rx=4)=>`<rect x="${x}" y="${y}" width="${w}" height="${h}" rx="${rx}" fill="${fill}"/>`;
  const p=(d:string,fill:string,stroke="none",sw=1)=>`<path d="${d}" fill="${fill}" stroke="${stroke}" stroke-width="${sw}" stroke-linecap="round" stroke-linejoin="round"/>`;
  const c=(x:number,y:number,rr:number,fill:string)=>`<circle cx="${x}" cy="${y}" r="${rr}" fill="${fill}"/>`;
  let art="";
  if(kind==="tech"){
    art+=p("M14 74 24 64h63l17 10-9 13H23Z",shadow);
    art+=r(18,22,75,54,dark,7)+r(23,27,65,43,primary,3);
    art+=p("m44 39-10 9 10 9m21-18 10 9-10 9M57 37l-5 23","none","#FFFFFF",4);
    art+=p("M17 75h76l8 8H9Z",primary)+p("M9 83h92v4a5 5 0 0 1-5 5H14a5 5 0 0 1-5-5Z",dark);
    art+=r(46,78,21,4,"#FFFFFF",2)+r(78,12,25,25,accent,7);
    art+=iconSvg("check",82,16,17,dark);
  }else if(kind==="accounting"){
    art+=r(14,22,52,74,dark,8)+r(19,27,42,64,primary,5)+r(24,32,32,13,"#FFFFFF",3);
    for(let row=0;row<3;row++)for(let col=0;col<3;col++)art+=r(24+col*11,51+row*11,8,8,row===2&&col===2?accent:pale,2);
    art+=r(56,38,42,52,"#FFFFFF",5)+r(61,45,32,4,pale,2);
    art+=r(63,70,7,12,shadow,1)+r(74,61,7,21,primary,1)+r(85,53,7,29,accent,1);
    art+=c(85,26,14,accent)+p("M77 26h16m-8-8v16","none",dark,2.8);
  }else if(kind==="retail"){
    art+=p("M11 43h54l8 53H5Z",dark)+p("M15 42h50l3 47H10Z",primary);
    art+=p("M27 44V30a13 13 0 0 1 26 0v14","none",dark,5);
    art+=p("M58 52h44l6 43H53Z",accent)+p("M66 52V42a12 12 0 0 1 24 0v10","none",dark,4);
    art+=c(80,72,10,"#FFFFFF")+iconSvg("check",72,64,16,dark);
    art+=r(19,57,37,6,pale,3);
  }else if(kind==="hotel"){
    art+=r(20,23,72,70,dark,6)+r(24,28,64,60,primary,4);
    for(let row=0;row<2;row++)for(let col=0;col<3;col++)art+=r(31+col*18,41+row*16,10,11,"#FFFFFF",2);
    art+=r(48,73,17,15,accent,2)+r(14,88,84,7,dark,2);
    art+=p("M49 10l3 6 7 1-5 5 1 7-6-3-6 3 1-7-5-5 7-1Z",accent);
    art+=p("M15 18l2 4 5 1-4 3 1 5-4-2-4 2 1-5-4-3 5-1Z",accent);
  }else if(kind==="creative"){
    art+=p("M24 26c16-15 47-14 60 4 12 17 8 39-6 48-8 5-19 2-23 6-4 4-8 12-18 12C13 94 3 57 15 36Z",primary);
    art+=c(32,42,8,accent)+c(50,32,7,"#FFFFFF")+c(69,40,7,glow)+c(75,56,7,pale)+c(31,62,6,dark);
    art+=p("m59 80 29-52 9 6-30 52-10 5Z",accent,dark,2)+p("m88 28 4-7a4 4 0 0 1 7 4l-2 9Z",dark)+p("m57 91 10-5-8-6Z","#FFFFFF",dark,1);
  }else if(kind==="health"){
    art+=r(14,33,84,60,dark,10)+r(18,37,76,50,primary,8)+p("M42 35V25a5 5 0 0 1 5-5h18a5 5 0 0 1 5 5v10","none",dark,5);
    art+=c(56,62,21,"#FFFFFF")+r(51,48,10,28,accent,2)+r(42,57,28,10,accent,2);
  }else if(kind==="clipboard"){
    art+=r(20,16,72,83,dark,8)+r(25,21,62,73,"#FFFFFF",5);
    art+=r(39,12,34,17,primary,5)+r(47,8,18,9,accent,4);
    for(let row=0;row<3;row++){
      art+=c(36,42+row*18,7,primary);
      art+=iconSvg("check",31,37+row*18,10,"#FFFFFF");
      art+=r(47,40+row*18,31,4,pale,2);
    }
  }else if(kind==="reward"){
    art+=r(17,47,78,46,dark,7)+r(20,43,72,44,primary,5);
    art+=r(13,36,86,15,accent,4)+r(50,36,12,51,accent,2);
    art+=p("M56 36C22 39 26 11 41 22c10 7 15 14 15 14ZM56 36C90 39 86 11 71 22c-10 7-15 14-15 14Z",glow,dark,2.5);
    art+=c(87,22,11,accent)+p("M87 16v12m-4-8h8","none",dark,2.2);
  }else if(kind==="education"){
    art+=p("M10 26q24-10 46 6 22-16 46-6v60q-25-10-46 5Q35 76 10 86Z",dark);
    art+=p("M13 23q24-10 43 6v56q-20-13-43-6Z","#FFFFFF")+p("M56 29q22-16 43-6v56q-23-7-43 6Z",pale);
    art+=p("M22 38q15-4 25 4m-25 9q15-4 25 4m-25 9q15-4 25 4M64 43q16-8 25-4m-25 17q16-8 25-4","none",primary,3);
    art+=p("M76 20h10v28l-5-5-5 5Z",accent);
  }else{
    art+=r(11,34,72,57,dark,9)+r(14,31,72,53,primary,7)+p("M33 32v-9a4 4 0 0 1 4-4h21a4 4 0 0 1 4 4v9","none",dark,5);
    art+=p("M14 54h72","none",pale,3)+r(43,50,15,10,accent,2);
    art+=r(65,49,38,42,"#FFFFFF",5)+r(71,72,6,11,shadow,1)+r(80,64,6,19,primary,1)+r(89,56,6,27,accent,1);
  }
  const motif=c(56,56,48,pale)+c(92,18,6,glow)+c(12,90,4,accent)
    +p("M7 16v10m-5-5h10M102 9v10m-5-5h10","none",accent,2.2)
    +`<ellipse cx="56" cy="99" rx="37" ry="6" fill="${shadow}" opacity=".5"/>`;
  return `<g transform="translate(${x} ${y}) scale(${size/112})">${motif}${art}</g>`;
}
