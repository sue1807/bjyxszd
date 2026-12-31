// ============================================================
// 五谷丰登 · 全站公共常量与工具函数（唯一数据源）
// ============================================================
(function () {
  const TYPE_OPTIONS = ['BL小说', '文学小说', '非虚构书籍', '广播剧'];

  function typeIconSvg(type, size = 13, inheritColor = false) {
    const s = Number(size) || 13;
    const base = `width="${s}" height="${s}" viewBox="0 0 24 24" fill="none" stroke-width="1.9" stroke-linecap="round" stroke-linejoin="round" style="display:inline-block;vertical-align:-0.16em;flex-shrink:0;" aria-hidden="true"`;
    if (type === 'BL小说') {
      const c = inheritColor ? 'currentColor' : '#585852';
      return `<svg ${base} stroke="${c}"><path d="M4 19.5A2.5 2.5 0 0 1 6.5 17H20"/><path d="M6.5 2H20v20H6.5A2.5 2.5 0 0 1 4 19.5v-15A2.5 2.5 0 0 1 6.5 2z"/><path d="M10 7h6"/></svg>`;
    }
    if (type === '文学小说') {
      const c = inheritColor ? 'currentColor' : '#686862';
      return `<svg ${base} stroke="${c}"><path d="M2 4h6a4 4 0 0 1 4 4v13a3 3 0 0 0-3-3H2z"/><path d="M22 4h-6a4 4 0 0 0-4 4v13a3 3 0 0 1 3-3h7z"/></svg>`;
    }
    if (type === '非虚构书籍') {
      const c = inheritColor ? 'currentColor' : '#73736c';
      return `<svg ${base} stroke="${c}"><rect x="4" y="3" width="16" height="18" rx="2"/><line x1="8" y1="8" x2="16" y2="8"/><line x1="8" y1="12" x2="16" y2="12"/><line x1="8" y1="16" x2="13" y2="16"/></svg>`;
    }
    if (type === '广播剧') {
      const c = inheritColor ? 'currentColor' : '#60605a';
      return `<svg ${base} stroke="${c}"><path d="M3 18v-6a9 9 0 0 1 18 0v6"/><path d="M21 19a2 2 0 0 1-2 2h-1a2 2 0 0 1-2-2v-3a2 2 0 0 1 2-2h3z"/><path d="M3 19a2 2 0 0 0 2 2h1a2 2 0 0 0 2-2v-3a2 2 0 0 0-2-2H3z"/></svg>`;
    }
    const c = inheritColor ? 'currentColor' : '#7a7a74';
    return `<svg ${base} stroke="${c}"><path d="M4 19.5A2.5 2.5 0 0 1 6.5 17H20"/><path d="M6.5 2H20v20H6.5A2.5 2.5 0 0 1 4 19.5v-15A2.5 2.5 0 0 1 6.5 2z"/></svg>`;
  }

  const TAG_LIBRARY = {
    'BL小说': ['种田','ABO','系统','穿书','重生','快穿','无限流','小甜饼','虐文','末世','星际','古代架空','校园','都市','娱乐圈','军旅','悬疑推理','刑侦','灵异神怪'],
    '文学小说': ['悬疑','推理','严肃文学','女性文学','成长','家庭','历史','社会派'],
    '非虚构书籍': ['投资','传记','历史','社会学','心理学','商业','纪实','访谈'],
    '广播剧': ['猫耳','漫播','现代','古风','校园','悬疑','刑侦','ABO']
  };

  function esc(v) {
    return String(v ?? '')
      .replace(/&/g, '&amp;')
      .replace(/</g, '&lt;')
      .replace(/>/g, '&gt;')
      .replace(/"/g, '&quot;')
      .replace(/'/g, '&#39;');
  }

  function localDateStr(date = new Date()) {
    return `${date.getFullYear()}-${String(date.getMonth() + 1).padStart(2, '0')}-${String(date.getDate()).padStart(2, '0')}`;
  }

  function getRatingLabel(r) {
    const v = Number(r);
    if (v === 10) return '神作';
    if (v >= 7.6) return '推荐';
    if (v >= 6) return '还不错';
    if (v >= 4.1) return '文荒可看';
    return '难看';
  }

  function getRankInfo(totalMins) {
    const hours = (Number(totalMins) || 0) / 60;
    const tiers = [
      { min: 0,   badge: '🎤 开放麦新人',     next: 50,   nextName: '专职拍灯手',     tag: '刚上台试水' },
      { min: 50,  badge: '💡 专职拍灯手',     next: 100,  nextName: '熬夜炸场王',     tag: '好文必拍灯' },
      { min: 100, badge: '🔥 熬夜炸场王',     next: 200,  nextName: '个人专场选手',   tag: '再看一章就睡' },
      { min: 200, badge: '🎪 个人专场选手',   next: 300,  nextName: '书海大王',       tag: '全是内部梗' },
      { min: 300, badge: '🏆 书海大王',       next: 500,  nextName: '精神状态已飞升', tag: '大王排面拉满' },
      { min: 500, badge: '👑 精神状态已飞升', next: null, nextName: '',               tag: '阅尽千帆，梗接不完' }
    ];
    let cur = tiers[0];
    for (const t of tiers) {
      if (hours >= t.min) cur = t;
    }
    const nextText = cur.next
      ? `${cur.tag} · 再读 ${Math.max(1, Math.ceil(cur.next - hours))} 小时升级「${cur.nextName}」`
      : `${cur.tag} · 已达成满级排面`;
    return { badge: cur.badge, nextText, tag: cur.tag };
  }

  function formatHm(mins) {
    const m = Math.max(0, Math.round(Number(mins) || 0));
    if (m <= 0) return '';
    const h = Math.floor(m / 60);
    const rem = m % 60;
    if (h > 0 && rem > 0) return `${h}h${rem}m`;
    if (h > 0) return `${h}h`;
    return `${rem}m`;
  }

  function formatDurationCN(mins) {
    const m = Math.max(0, Math.round(Number(mins) || 0));
    if (m === 0) return '0 分钟';
    if (m < 60) return `${m} 分钟`;
    const h = Math.floor(m / 60);
    const rem = m % 60;
    return rem ? `${h} 小时 ${rem} 分` : `${h} 小时`;
  }

  function countPlainChars(text) {
    const m = String(text || '').match(/[\u4e00-\u9fff\u3400-\u4dbfA-Za-z0-9]/g);
    return m ? m.length : 0;
  }

  function countRecordWords(rec) {
    if (!rec) return 0;
    return countPlainChars(rec.story_summary) + countPlainChars(rec.notes);
  }

  function compressImage(file, maxW = 1600, quality = 0.82) {
    return new Promise((res, rej) => {
      const reader = new FileReader();
      reader.onload = () => {
        const img = new Image();
        img.onload = () => {
          let { width: w, height: h } = img;
          if (w > maxW) { h = Math.round(h * maxW / w); w = maxW; }
          const canvas = document.createElement('canvas');
          canvas.width = w;
          canvas.height = h;
          canvas.getContext('2d').drawImage(img, 0, 0, w, h);
          canvas.toBlob(blob => {
            if (!blob) return rej(new Error('压缩失败'));
            res(new File([blob], (file.name || 'cover').replace(/\.[^.]+$/, '') + '.jpg', { type: 'image/jpeg' }));
          }, 'image/jpeg', quality);
        };
        img.onerror = () => rej(new Error('图片读取失败'));
        img.src = reader.result;
      };
      reader.onerror = () => rej(new Error('文件读取失败'));
      reader.readAsDataURL(file);
    });
  }

  window.APP_COMMON = {
    TYPE_OPTIONS,
    typeIconSvg,
    TAG_LIBRARY,
    esc,
    localDateStr,
    getRatingLabel,
    getRankInfo,
    formatHm,
    formatDurationCN,
    countPlainChars,
    countRecordWords,
    compressImage
  };
})();
