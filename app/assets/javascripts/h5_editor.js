/*
 * 活动页 H5 配置台（移植自设计原型 index.html，适配后台）
 * 页面数据从 #h5-editor-data (JSON) 读取：config / packages / activity / saveUrl / uploadUrl
 * 图片走 /files/upload_open_img 上传到公开桶，配置里只存公网直链
 */
(function () {
  var bootEl = document.getElementById('h5-editor-data');
  if (!bootEl) return;

  var BOOTSTRAP = JSON.parse(bootEl.textContent);
  var BACKEND_PACKAGES = BOOTSTRAP.packages || [];
  var SAVE_URL = BOOTSTRAP.saveUrl;
  var UPLOAD_URL = BOOTSTRAP.uploadUrl;
  // 配置协议版本：保存时统一按当前编辑器支持的版本落库，避免沿用旧配置里的版本号
  var SCHEMA_VERSION = '1.6.0';

  // App 首页共用入口 / 弹窗图片：上传校验规则 + 预览节点，新增图片位只需在这里加一项
  var ENTRY_RULES = {
    homeBanner: {
      requireText: 'Banner 必须为 2:1 比例',
      dimSuffix: '（2:1 ✓）',
      emptyHint: '未上传，要求 2:1 比例（建议 800×400px），≤ 2MB',
      okMsg: 'Banner 上传成功',
      img: 'preview-home-banner', empty: 'home-banner-empty', dim: 'home-banner-dim',
      check: function (s) { return s.width === s.height * 2; }
    },
    floatingIcon: {
      requireText: '悬浮按钮必须为 160×160px',
      dimSuffix: ' ✓',
      emptyHint: '未上传，要求 160×160px 透明 PNG，≤ 2MB',
      okMsg: '悬浮按钮上传成功',
      img: 'preview-float-icon', empty: 'float-icon-empty', dim: 'float-icon-dim',
      check: function (s) { return s.width === 160 && s.height === 160; }
    },
    phonePopup: {
      requireText: '手机弹窗图必须为 9:16 比例',
      dimSuffix: '（9:16 ✓）',
      emptyHint: '未上传，要求 9:16 比例（建议 720×1280px），≤ 2MB',
      okMsg: '手机弹窗图上传成功',
      img: 'preview-phone-popup', empty: 'phone-popup-empty', dim: 'phone-popup-dim',
      check: function (s) { return s.width * 16 === s.height * 9; }
    },
    padPopup: {
      requireText: 'Pad 弹窗图必须为 16:9 比例',
      dimSuffix: '（16:9 ✓）',
      emptyHint: '未上传，要求 16:9 比例（建议 1280×720px），≤ 2MB',
      okMsg: 'Pad 弹窗图上传成功',
      img: 'preview-pad-popup', empty: 'pad-popup-empty', dim: 'pad-popup-dim',
      check: function (s) { return s.width * 9 === s.height * 16; }
    }
  };

  function entryValidate(rule, size) {
    return rule.check(size)
      ? ''
      : '上传失败：' + rule.requireText + '（当前 ' + size.width + '×' + size.height + 'px）';
  }

  function entryDimText(rule, info) {
    if (!info || !info.url) return rule.emptyHint;
    return '当前尺寸：' + info.width + '×' + info.height + 'px' + rule.dimSuffix + (info.name ? ' ｜ ' + info.name : '');
  }

  function byId(id) { return document.getElementById(id); }

  function esc(text) {
    return String(text === null || text === undefined ? '' : text)
      .replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;');
  }

  function escAttr(text) {
    return esc(text).replace(/"/g, '&quot;').replace(/'/g, '&#39;');
  }

  function csrfToken() {
    var meta = document.querySelector('meta[name="csrf-token"]');
    return meta ? meta.getAttribute('content') : '';
  }

  function mergeConfig(base, override) {
    if (!override || typeof override !== 'object') return base;
    Object.keys(override).forEach(function (key) {
      var value = override[key];
      if (value === null || value === undefined) return;
      var current = base[key];
      if (Array.isArray(value)) {
        base[key] = value;
      } else if (typeof value === 'object' && current && typeof current === 'object' && !Array.isArray(current)) {
        base[key] = mergeConfig(current, value);
      } else {
        base[key] = value;
      }
    });
    return base;
  }

  function cardFromPackage(pkg) {
    pkg = pkg || {};
    return {
      packageId: pkg.packageId === undefined ? '' : pkg.packageId,
      tabLabel: pkg.tabLabel || '',
      title: pkg.title || '',
      badge: '',
      priceTag: pkg.priceTag || '',
      price: pkg.price === undefined ? 0 : pkg.price,
      originalPrice: pkg.originalPrice === undefined ? 0 : pkg.originalPrice,
      btnText: pkg.title ? '立即开通' : '',
      bonusDays: 0,
      bonusAlias: '',
      maxPurchaseCount: 0,
      promoTip: '',
      highlights: [
        { main: '', sub: '' },
        { main: '', sub: '' },
        { main: '', sub: '' }
      ]
    };
  }

  function createDefaultConfig() {
    var activity = BOOTSTRAP.activity || {};
    return {
      schemaVersion: SCHEMA_VERSION,
      activityEnabled: true,
      activityName: activity.name || '',
      schedule: {
        startTime: activity.startTime || '',
        endTime: activity.endTime || ''
      },
      theme: {
        phoneHeroColorEnabled: true,
        padHeroColorEnabled: true,
        heroTopColor: '#ff3b5c',
        pageBgColor: '#fff5d6'
      },
      appEntries: {
        homeBanner: { url: '', name: '', width: 0, height: 0 },
        floatingIcon: { url: '', name: '', width: 0, height: 0 },
        phonePopup: { url: '', name: '', width: 0, height: 0 },
        padPopup: { url: '', name: '', width: 0, height: 0 },
        bottomText: ''
      },
      // 「我的-banner图片」只存链接字符串，不参与设备预览
      my: { banner: '' },
      danmaku: {
        enabled: true,
        isRandom: true,
        items: []
      },
      padEnabled: true,
      assets: {
        phone: { topBanners: [], detailImages: [] },
        pad: { topBanners: [], detailImages: [] }
      },
      packageModule: {
        stats: [
          { num: '', label: '' },
          { num: '', label: '' },
          { num: '', label: '' }
        ],
        defaultSelected: 'left',
        cards: {
          left: cardFromPackage(BACKEND_PACKAGES[0]),
          right: cardFromPackage(BACKEND_PACKAGES[1] || BACKEND_PACKAGES[0])
        }
      }
    };
  }

  // 1.5.0 及以前的配置只有一个 heroColorEnabled（同时控制两端）：
  // 读取时把它继承给两个新开关，并丢弃旧字段，保证导出的 theme 里只有新字段
  function loadConfig(saved) {
    var config = mergeConfig(createDefaultConfig(), saved);
    var savedTheme = (saved && saved.theme) || {};
    if (typeof savedTheme.heroColorEnabled === 'boolean') {
      if (typeof savedTheme.phoneHeroColorEnabled !== 'boolean') config.theme.phoneHeroColorEnabled = savedTheme.heroColorEnabled;
      if (typeof savedTheme.padHeroColorEnabled !== 'boolean') config.theme.padHeroColorEnabled = savedTheme.heroColorEnabled;
    }
    delete config.theme.heroColorEnabled;
    return config;
  }

  var CONFIG = loadConfig(BOOTSTRAP.config);
  var SAVED_CONFIG = BOOTSTRAP.config ? JSON.parse(JSON.stringify(BOOTSTRAP.config)) : null;
  var currentDevice = 'phone';
  var activeCardSide = CONFIG.packageModule.defaultSelected === 'right' ? 'right' : 'left';
  var ctaObserver = null;

  // ==================== 匀速防闪烁弹幕队列引擎 ====================
  var danmakuEngine = {
    rafId: null,
    lastTime: 0,
    cursor: 0,
    lastPickedText: '',
    speed: 58, // 恒定速度：58px/秒
    gap: 26, // 弹幕最小水平间距
    pills: [] // { el, x, width }
  };

  function startDanmakuEngine() {
    stopDanmakuEngine();
    var track = byId('danmaku-track');
    if (!track || !CONFIG.activityEnabled || !CONFIG.danmaku.items.length) return;

    danmakuEngine.cursor = 0;
    danmakuEngine.lastTime = performance.now();

    var pickNextText = function () {
      var items = CONFIG.danmaku.items;
      if (!items.length) return '';
      if (CONFIG.danmaku.isRandom) {
        if (items.length === 1) return items[0];
        var text = items[Math.floor(Math.random() * items.length)];
        if (text === danmakuEngine.lastPickedText) {
          text = items[(items.indexOf(text) + 1) % items.length];
        }
        danmakuEngine.lastPickedText = text;
        return text;
      }
      var seq = items[danmakuEngine.cursor % items.length];
      danmakuEngine.cursor++;
      return seq;
    };

    var spawnPill = function (startX) {
      var text = pickNextText();
      if (!text) return;
      var el = document.createElement('span');
      el.className = 'danmaku-pill';
      el.textContent = '🔥 ' + text;
      track.appendChild(el);
      var pill = { el: el, x: startX, width: el.offsetWidth || 160 };
      el.style.transform = 'translate3d(' + pill.x + 'px, 0, 0)';
      danmakuEngine.pills.push(pill);
    };

    var tick = function (now) {
      var dt = Math.min((now - danmakuEngine.lastTime) / 1000, 0.08);
      danmakuEngine.lastTime = now;

      var trackWidth = track.clientWidth || 375;
      var lastPill = danmakuEngine.pills[danmakuEngine.pills.length - 1];
      if (!lastPill) {
        spawnPill(trackWidth * 0.25);
      } else if (lastPill.x + lastPill.width + danmakuEngine.gap < trackWidth) {
        spawnPill(trackWidth + 6);
      }

      for (var i = danmakuEngine.pills.length - 1; i >= 0; i--) {
        var p = danmakuEngine.pills[i];
        p.x -= danmakuEngine.speed * dt;
        if (p.x + p.width < -20) {
          p.el.remove();
          danmakuEngine.pills.splice(i, 1);
        } else {
          p.el.style.transform = 'translate3d(' + p.x.toFixed(1) + 'px, 0, 0)';
        }
      }

      danmakuEngine.rafId = requestAnimationFrame(tick);
    };

    danmakuEngine.rafId = requestAnimationFrame(tick);
  }

  function stopDanmakuEngine() {
    if (danmakuEngine.rafId) {
      cancelAnimationFrame(danmakuEngine.rafId);
      danmakuEngine.rafId = null;
    }
    danmakuEngine.pills.forEach(function (p) { p.el.remove(); });
    danmakuEngine.pills = [];
    var track = byId('danmaku-track');
    if (track) track.innerHTML = '';
  }

  // ==================== 初始化与表单同步 ====================
  function initApp() {
    ['left', 'right'].forEach(function (side) {
      byId('cfg-' + side + '-pkg').innerHTML =
        '<option value="">未绑定套餐</option>' +
        BACKEND_PACKAGES.map(function (p) {
          return '<option value="' + escAttr(p.packageId) + '">' + escAttr(p.packageName) + '</option>';
        }).join('');
    });
    syncFormFromConfig();
    renderAll();
  }

  function switchCmsTab(tabId, btnEl) {
    document.querySelectorAll('.cms-tab-btn').forEach(function (b) { b.classList.remove('active'); });
    document.querySelectorAll('.tab-pane').forEach(function (p) { p.classList.remove('active'); });
    btnEl.classList.add('active');
    byId('pane-' + tabId).classList.add('active');
  }

  function setEntryPreview(imgId, emptyId, dimId, info, dimText) {
    var img = byId(imgId);
    var empty = byId(emptyId);
    var dim = byId(dimId);
    var hasUrl = !!(info && info.url);
    img.style.display = hasUrl ? '' : 'none';
    img.src = hasUrl ? info.url : '';
    if (empty) empty.style.display = hasUrl ? 'none' : '';
    if (dim) dim.textContent = dimText;
  }

  function syncFormFromConfig() {
    byId('cfg-activity-enabled').checked = CONFIG.activityEnabled;
    byId('cfg-activity-name').value = CONFIG.activityName;
    byId('cfg-start-time').value = CONFIG.schedule.startTime;
    byId('cfg-end-time').value = CONFIG.schedule.endTime;

    Object.keys(ENTRY_RULES).forEach(function (key) {
      var rule = ENTRY_RULES[key];
      var info = CONFIG.appEntries[key] || {};
      setEntryPreview(rule.img, rule.empty, rule.dim, info, entryDimText(rule, info));
    });
    byId('cfg-bottom-text').value = CONFIG.appEntries.bottomText;
    syncMyBanner();

    byId('cfg-phone-hero-color-enabled').checked = CONFIG.theme.phoneHeroColorEnabled;
    byId('cfg-pad-hero-color-enabled').checked = CONFIG.theme.padHeroColorEnabled;
    byId('cfg-hero-color').value = CONFIG.theme.heroTopColor;
    byId('cfg-bg-color').value = CONFIG.theme.pageBgColor;
    updateHeroColorInputState();
    applyThemeCss();

    byId('cfg-danmaku-random').checked = CONFIG.danmaku.isRandom;
    byId('cfg-pad-enabled').checked = CONFIG.padEnabled;

    toggleActivityEnabled(CONFIG.activityEnabled, true);
    syncPadTabState();
    renderCmsStatsInputs();
    ['left', 'right'].forEach(syncCardFormInputs);
    renderCmsDanmakuList();
    renderCmsSliceLists();
  }

  function renderCmsStatsInputs() {
    byId('cms-stats-inputs').innerHTML = CONFIG.packageModule.stats.map(function (s, idx) {
      return '<div class="stat-input-box">' +
        '<input type="text" value="' + escAttr(s.num) + '" placeholder="数字" style="margin-bottom:5px; font-weight:700;" data-stat="' + idx + '" data-field="num">' +
        '<input type="text" value="' + escAttr(s.label) + '" placeholder="说明" data-stat="' + idx + '" data-field="label">' +
        '</div>';
    }).join('');
  }

  function updateStat(idx, field, val) {
    CONFIG.packageModule.stats[idx][field] = val;
    renderPreview();
  }

  // Phone / Pad 各自独立开关，色值共用；两端都关掉时取色器才置灰
  function toggleHeroColorEnabled(key, enabled) {
    CONFIG.theme[key] = !!enabled;
    updateHeroColorInputState();
    renderPreview();
  }

  function updateHeroColorInputState() {
    var anyEnabled = CONFIG.theme.phoneHeroColorEnabled || CONFIG.theme.padHeroColorEnabled;
    var colorInput = byId('cfg-hero-color');
    colorInput.disabled = !anyEnabled;
    colorInput.style.opacity = anyEnabled ? '1' : '0.4';
  }

  function updateThemeColor(key, val) {
    CONFIG.theme[key] = val;
    applyThemeCss();
    renderPreview();
  }

  function applyThemeCss() {
    document.documentElement.style.setProperty('--promo-hero-top', CONFIG.theme.heroTopColor);
    document.documentElement.style.setProperty('--promo-hero-mid', CONFIG.theme.heroTopColor + 'cc');
    document.documentElement.style.setProperty('--promo-bg', CONFIG.theme.pageBgColor);
  }

  function toggleActivityEnabled(enabled, silent) {
    CONFIG.activityEnabled = enabled;
    byId('active-cms-wrap').style.display = enabled ? 'flex' : 'none';
    byId('disabled-placeholder').style.display = enabled ? 'none' : 'block';
    if (!silent) renderAll();
  }

  function togglePadEnabled(enabled) {
    CONFIG.padEnabled = enabled;
    syncPadTabState();
    if (!enabled && currentDevice === 'pad') switchDeviceMode('phone');
  }

  function syncPadTabState() {
    byId('tab-pad').classList.toggle('disabled', !CONFIG.padEnabled);
    byId('pad-fallback-tip').style.display = CONFIG.padEnabled ? 'none' : 'block';
  }

  function switchDeviceMode(mode) {
    if (mode === 'pad' && !CONFIG.padEnabled) {
      showToast('当前未开启 Pad 独立横版，Pad 端将自动复用 Phone 竖版');
      return;
    }
    currentDevice = mode;
    byId('tab-phone').classList.toggle('active', mode === 'phone');
    byId('tab-pad').classList.toggle('active', mode === 'pad');

    byId('device-frame').className = 'device-frame mode-' + mode;
    byId('preview-mode-label').textContent =
      mode === 'phone' ? '当前预览：📱 Phone 竖版（375px）' : '当前预览：📟 Pad 横版（920×640）';

    byId('label-top-banners').textContent =
      mode === 'phone' ? '顶部主视觉头图（必须宽 750px，≤ 2MB）' : 'Pad 首屏左侧海报（必须 750×780px，≤ 2MB，仅 1 张）';
    byId('label-detail-images').textContent =
      mode === 'phone' ? '底部福利/规则详情图（必须宽 750px，≤ 3MB）' : '底部福利详情横图（必须宽 1600px，≤ 3MB）';

    renderCmsSliceLists();
    renderPreview();
    startDanmakuEngine();
  }

  function findPackage(packageId) {
    return BACKEND_PACKAGES.filter(function (p) {
      return String(p.packageId) === String(packageId);
    })[0];
  }

  function onSelectPackage(side, packageId) {
    var pkg = findPackage(packageId);
    var card = CONFIG.packageModule.cards[side];
    if (!pkg) {
      card.packageId = '';
      card.price = 0;
      card.originalPrice = 0;
    } else {
      card.packageId = pkg.packageId;
      card.price = pkg.price;
      card.originalPrice = pkg.originalPrice;
      card.priceTag = pkg.priceTag || card.priceTag;
      card.tabLabel = pkg.tabLabel || card.tabLabel;
      card.title = pkg.title || card.title;
    }
    syncCardFormInputs(side);
    renderPreview();
  }

  function syncCardFormInputs(side) {
    var card = CONFIG.packageModule.cards[side];
    byId('cfg-' + side + '-pkg').value = card.packageId === '' || card.packageId === null ? '' : String(card.packageId);
    var pkg = findPackage(card.packageId);
    byId('cfg-' + side + '-pkg-info').textContent = pkg
      ? '已绑定套餐 ID: ' + pkg.packageId + ' ｜ 售价 ¥' + card.price + '（原价 ¥' + card.originalPrice + '）' +
        (pkg.effectiveDays ? ' ｜ 有效期 ' + pkg.effectiveDays + ' 天' : '')
      : (card.packageId ? '已绑定的套餐 ID ' + card.packageId + ' 不在当前可选套餐列表中' : '未绑定套餐，价格与文案需手动填写');
    byId('cfg-' + side + '-bonus').value = card.bonusDays || 0;
    byId('cfg-' + side + '-bonus-alias').value = card.bonusAlias || '';
    byId('cfg-' + side + '-purchase-limit').value = card.maxPurchaseCount || 0;
    byId('cfg-' + side + '-tab').value = card.tabLabel;
    byId('cfg-' + side + '-badge').value = card.badge;
    byId('cfg-' + side + '-title').value = card.title;
    byId('cfg-' + side + '-price').value = card.price;
    byId('cfg-' + side + '-origin-price').value = card.originalPrice;
    byId('cfg-' + side + '-pricetag').value = card.priceTag;
    byId('cfg-' + side + '-btn').value = card.btnText;
    byId('cfg-' + side + '-tip').value = card.promoTip;

    byId('cms-' + side + '-highlights').innerHTML = card.highlights.map(function (h, i) {
      return '<div class="cms-row" style="margin-bottom:6px;">' +
        '<input type="text" value="' + escAttr(h.main) + '" placeholder="第' + (i + 1) + '条主文案" data-card-side-input="' + side + '" data-hl="' + i + '" data-field="main">' +
        '<input type="text" value="' + escAttr(h.sub) + '" placeholder="第' + (i + 1) + '条副文案" data-card-side-input="' + side + '" data-hl="' + i + '" data-field="sub">' +
        '</div>';
    }).join('');
  }

  function updateCardField(side, field, value) {
    var card = CONFIG.packageModule.cards[side];
    card[field] = (field === 'price' || field === 'originalPrice') ? (parseFloat(value) || 0) : value;
    renderPreview();
  }

  function updateCardBonusDays(side, value) {
    CONFIG.packageModule.cards[side].bonusDays = Math.max(0, parseInt(value, 10) || 0);
    renderPreview();
  }

  function updateCardPurchaseLimit(side, value) {
    CONFIG.packageModule.cards[side].maxPurchaseCount = Math.max(0, parseInt(value, 10) || 0);
  }

  // 有别名展示别名，没有就展示天数；0 天视为不赠送
  function getBonusDisplayText(card) {
    if (!card.bonusDays || card.bonusDays <= 0) return '';
    var alias = String(card.bonusAlias || '').trim();
    return alias ? alias : card.bonusDays + '天';
  }

  function updateCardHighlight(side, idx, field, value) {
    CONFIG.packageModule.cards[side].highlights[idx][field] = value;
    renderPreview();
  }

  // ==================== 图片上传（公开桶，配置里只存直链） ====================
  function readImageSize(file, callback) {
    var objectUrl = URL.createObjectURL(file);
    var img = new Image();
    img.onload = function () {
      var size = { width: img.naturalWidth, height: img.naturalHeight };
      URL.revokeObjectURL(objectUrl);
      callback(size);
    };
    img.onerror = function () {
      URL.revokeObjectURL(objectUrl);
      showToast('图片读取失败，请更换文件');
    };
    img.src = objectUrl;
  }

  function uploadToOss(file, callback) {
    var formData = new FormData();
    formData.append('file', file);
    showToast('图片上传中…');
    fetch(UPLOAD_URL, {
      method: 'POST',
      headers: { 'X-CSRF-Token': csrfToken(), 'X-Requested-With': 'XMLHttpRequest' },
      credentials: 'same-origin',
      body: formData
    }).then(function (res) {
      return res.json();
    }).then(function (res) {
      if (!res || !res.success || !res.url) {
        showToast((res && res.message) || '图片上传失败');
        return;
      }
      callback(res.url);
    }).catch(function () {
      showToast('图片上传失败，请重试');
    });
  }

  // 各图片位的体积上限（MB）：底部福利/规则详情图放宽到 3MB，其余仍为 2MB
  var DEFAULT_UPLOAD_LIMIT_MB = 2;
  var SLICE_UPLOAD_LIMIT_MB = { topBanners: 2, detailImages: 3 };

  // 先在本地校验尺寸再上传，避免把不合规图片传进 OSS
  function handleImageFile(file, validate, callback, limitMb) {
    var limit = limitMb || DEFAULT_UPLOAD_LIMIT_MB;
    if (!file) return;
    if (file.size > limit * 1024 * 1024) {
      showToast('图片超过 ' + limit + 'MB 限制，请压缩后上传');
      return;
    }
    readImageSize(file, function (size) {
      var error = validate(size);
      if (error) {
        showToast(error);
        return;
      }
      uploadToOss(file, function (url) {
        callback({ url: url, name: file.name, width: size.width, height: size.height });
      });
    });
  }

  function handleEntryImgUpload(key, input) {
    var rule = ENTRY_RULES[key];
    if (!rule) return;

    handleImageFile(input.files[0], function (size) { return entryValidate(rule, size); }, function (info) {
      CONFIG.appEntries[key] = info;
      showToast(rule.okMsg);
      syncFormFromConfig();
      renderPreview();
    });
    input.value = '';
  }

  // 「我的-banner图片」：只把链接存进 my.banner，不校验尺寸，也不进设备预览
  function handleMyBannerUpload(input) {
    handleImageFile(input.files[0], function () { return ''; }, function (info) {
      CONFIG.my.banner = info.url;
      showToast('我的-banner 上传成功');
      syncMyBanner();
    });
    input.value = '';
  }

  function syncMyBanner() {
    var url = CONFIG.my.banner || '';
    byId('preview-my-banner').style.display = url ? '' : 'none';
    byId('preview-my-banner').src = url;
    byId('my-banner-empty').style.display = url ? 'none' : '';
    byId('my-banner-url').textContent = url || '未上传';
  }

  function handleSliceUpload(key, input) {
    var validate;
    if (currentDevice === 'phone') {
      validate = function (s) {
        return s.width === 750 ? '' : '上传失败：Phone 图片宽度必须为 750px（当前 ' + s.width + '×' + s.height + 'px）';
      };
    } else if (key === 'topBanners') {
      validate = function (s) {
        return (s.width === 750 && s.height === 780) ? '' : '上传失败：Pad 首屏海报必须为 750×780px（当前 ' + s.width + '×' + s.height + 'px）';
      };
    } else {
      validate = function (s) {
        return s.width === 1600 ? '' : '上传失败：Pad 福利横图宽度必须为 1600px（当前 ' + s.width + '×' + s.height + 'px）';
      };
    }

    handleImageFile(input.files[0], validate, function (info) {
      var item = { id: 'img_' + Date.now(), url: info.url, name: info.name, width: info.width, height: info.height };
      if (currentDevice === 'pad' && key === 'topBanners') {
        CONFIG.assets.pad.topBanners = [item];
      } else {
        CONFIG.assets[currentDevice][key].push(item);
      }
      renderCmsSliceLists();
      renderPreview();
      showToast('图片上传成功');
    }, SLICE_UPLOAD_LIMIT_MB[key]);
    input.value = '';
  }

  function removeSlice(key, index) {
    CONFIG.assets[currentDevice][key].splice(index, 1);
    renderCmsSliceLists();
    renderPreview();
  }

  function renderCmsSliceLists() {
    ['topBanners', 'detailImages'].forEach(function (key) {
      var listEl = byId(key === 'topBanners' ? 'list-top-banners' : 'list-detail-images');
      var arr = CONFIG.assets[currentDevice][key];
      if (!arr.length) {
        listEl.innerHTML = '<div class="cms-hint">暂无图片，请点击下方按钮上传</div>';
        return;
      }
      listEl.innerHTML = arr.map(function (item, idx) {
        return '<div class="img-item">' +
          '<img class="img-thumb" src="' + escAttr(item.url) + '" alt="">' +
          '<div class="img-meta">' +
          '<div class="img-name">' + escAttr(item.name) + '</div>' +
          '<div class="img-dim">' + item.width + ' × ' + item.height + 'px</div>' +
          '</div>' +
          '<button type="button" class="btn btn-sm btn-danger" data-remove-slice="' + key + '" data-index="' + idx + '">删除</button>' +
          '</div>';
      }).join('');
    });
  }

  // ==================== 弹幕 ====================
  function toggleDanmakuRandom(checked) {
    CONFIG.danmaku.isRandom = checked;
    startDanmakuEngine();
  }

  function handleDanmakuTxtUpload(input) {
    var file = input.files[0];
    if (!file) return;
    var reader = new FileReader();
    reader.onload = function (e) {
      var lines = e.target.result.split(/\r?\n/).map(function (s) { return s.trim(); }).filter(Boolean);
      if (!lines.length) {
        showToast('TXT 文件中没有有效文案');
        return;
      }
      CONFIG.danmaku.items = lines;
      renderCmsDanmakuList();
      startDanmakuEngine();
      showToast('成功导入 ' + lines.length + ' 条弹幕');
    };
    reader.readAsText(file, 'UTF-8');
    input.value = '';
  }

  function removeDanmaku(idx) {
    CONFIG.danmaku.items.splice(idx, 1);
    renderCmsDanmakuList();
    startDanmakuEngine();
  }

  function renderCmsDanmakuList() {
    var el = byId('cms-danmaku-list');
    byId('danmaku-count-hint').textContent =
      '当前共 ' + CONFIG.danmaku.items.length + ' 条弹幕，匀速单轨队列渲染（恒定 58px/s，不闪烁）';
    if (!CONFIG.danmaku.items.length) {
      el.innerHTML = '<div class="cms-hint" style="padding:4px;">暂无弹幕文案</div>';
      return;
    }
    // 列表最多展示前 100 条防止侧边栏卡顿，全部数据仍保留在 JSON 中
    var displayList = CONFIG.danmaku.items.slice(0, 100);
    el.innerHTML = displayList.map(function (txt, i) {
      return '<div class="danmaku-item">' +
        '<span style="overflow:hidden; text-overflow:ellipsis; white-space:nowrap;">' + (i + 1) + '. ' + esc(txt) + '</span>' +
        '<span style="color:#dc2626; cursor:pointer; flex-shrink:0;" data-remove-danmaku="' + i + '">×</span>' +
        '</div>';
    }).join('') + (CONFIG.danmaku.items.length > 100
      ? '<div class="cms-hint" style="text-align:center; padding:6px;">仅展示前 100 条，共 ' + CONFIG.danmaku.items.length + ' 条均已生效</div>'
      : '');
  }

  // ==================== 预览 ====================
  function renderAll() {
    renderPreview();
    startDanmakuEngine();
  }

  function buildPackageCardHtml() {
    var cards = CONFIG.packageModule.cards;
    var active = cards[activeCardSide];
    var statsHtml = CONFIG.packageModule.stats.map(function (s) {
      return '<div><div class="stat-num">' + esc(s.num) + '</div><div class="stat-sub">' + esc(s.label) + '</div></div>';
    }).join('');

    var renderPlanBox = function (side) {
      var c = cards[side];
      var isAct = activeCardSide === side;
      var bonusLabel = getBonusDisplayText(c);
      var bonusTagHtml = bonusLabel ? '<div class="plan-bonus-tag">赠' + esc(bonusLabel) + '</div>' : '';
      return '<div class="plan-box ' + side + (isAct ? ' active' : '') + '" data-card-side="' + side + '">' +
        '<div class="plan-thumb-icon">👍</div>' +
        bonusTagHtml +
        '<div class="plan-side-tag">' + esc(c.tabLabel) + '</div>' +
        c.highlights.map(function (h) {
          return '<div class="hl-item"><div class="hl-main">' + esc(h.main) + '</div><div class="hl-sub">' + esc(h.sub) + '</div></div>';
        }).join('') +
        '</div>';
    };

    var activeBonusLabel = getBonusDisplayText(active);

    return '<div class="promo-card-wrap"><div class="promo-card"><div>' +
      '<div class="promo-card-head">' +
      '<span class="promo-card-title">' + esc(active.title) + '</span>' +
      (active.badge ? '<span class="promo-card-badge">' + esc(active.badge) + '</span>' : '') +
      '</div>' +
      '<div class="promo-stats">' + statsHtml + '</div>' +
      '<div class="vs-grid">' + renderPlanBox('left') + '<div class="vs-badge">VS</div>' + renderPlanBox('right') + '</div>' +
      '</div><div>' +
      '<div class="cta-wrap">' +
      (activeBonusLabel ? '<div class="cta-bonus-bubble">🎁 限时加赠 ' + esc(activeBonusLabel) + '</div>' : '') +
      '<button class="cta-btn" id="main-cta-btn" type="button">' +
      '<div class="cta-left">' +
      '<span class="cta-price-tag">' + esc(active.priceTag) + '</span>' +
      '<span class="cta-price-group"><span class="cta-price">¥' + esc(active.price) + '</span>' +
      '<span class="cta-orig">¥' + esc(active.originalPrice) + '</span></span>' +
      '</div>' +
      '<div class="cta-right">' + esc(active.btnText) + '</div>' +
      '</button>' +
      '</div>' +
      '<div class="promo-tip">' + esc(active.promoTip) + '</div>' +
      '</div></div></div>';
  }

  function slicesHtml(list) {
    return list.filter(function (i) { return i.url; })
      .map(function (i) { return '<img src="' + escAttr(i.url) + '" alt="">'; }).join('');
  }

  function renderPreview() {
    var container = byId('preview-content');
    if (!CONFIG.activityEnabled) {
      container.innerHTML = '<div style="padding:120px 20px; text-align:center; color:#6b7280; font-size:14px;">活动已关闭，当前页面不对外展示</div>';
      byId('sticky-bar').classList.remove('visible');
      stopDanmakuEngine();
      return;
    }

    var assets = CONFIG.assets[currentDevice];
    var topImgsHtml = slicesHtml(assets.topBanners);
    var detailImgsHtml = slicesHtml(assets.detailImages);

    if (currentDevice === 'phone') {
      var phoneHeroCls = CONFIG.theme.phoneHeroColorEnabled ? '' : 'no-hero-color';
      container.innerHTML =
        '<div class="phone-hero-stage ' + phoneHeroCls + '">' +
        '<div class="slice-stack">' + topImgsHtml + '</div>' +
        buildPackageCardHtml() +
        '</div>' +
        '<div class="slice-stack" style="padding-bottom:28px;">' + detailImgsHtml + '</div>';
    } else {
      var padHeroCls = CONFIG.theme.padHeroColorEnabled ? '' : 'no-hero-color';
      container.innerHTML =
        '<div class="pad-hero-stage ' + padHeroCls + '">' +
        '<div class="pad-hero-grid">' +
        '<div class="pad-poster-box">' + topImgsHtml + '</div>' +
        buildPackageCardHtml() +
        '</div></div>' +
        '<div class="pad-detail-stack"><div class="pad-detail-inner">' + detailImgsHtml + '</div></div>';
    }

    updateStickyBar();
    observeMainCta();
  }

  function selectCardSide(side) {
    activeCardSide = side;
    renderPreview();
  }

  function updateStickyBar() {
    var cards = CONFIG.packageModule.cards;
    var active = cards[activeCardSide];
    byId('sticky-tabs').innerHTML = ['left', 'right'].map(function (side) {
      return '<button class="sticky-tab ' + (activeCardSide === side ? 'active' : '') + '" type="button" data-card-side="' + side + '">' +
        esc(cards[side].tabLabel) + ' ¥' + esc(cards[side].price) + '</button>';
    }).join('');
    var bonusLabel = getBonusDisplayText(active);
    byId('sticky-buy-btn').textContent = '¥' + active.price + ' ' + active.btnText + (bonusLabel ? ' · 送' + bonusLabel : '');
  }

  function observeMainCta() {
    if (ctaObserver) ctaObserver.disconnect();
    var mainBtn = byId('main-cta-btn');
    var scrollRoot = byId('preview-scroll');
    var stickyBar = byId('sticky-bar');
    if (!mainBtn) return;

    ctaObserver = new IntersectionObserver(function (entries) {
      stickyBar.classList.toggle('visible', !entries[0].isIntersecting);
    }, { root: scrollRoot, threshold: 0.1 });
    ctaObserver.observe(mainBtn);
  }

  function handleMockBuy() {
    var active = CONFIG.packageModule.cards[activeCardSide];
    var bonusLabel = getBonusDisplayText(active);
    var bonusText = active.bonusDays > 0 ? '（展示：赠' + bonusLabel + ' ｜ 实际发放 ' + active.bonusDays + ' 天）' : '';
    showToast(active.packageId
      ? '预览：拉起支付 套餐 ' + active.packageId + ' ｜ ¥' + active.price + bonusText
      : '预览：当前卡片未绑定套餐');
  }

  // ==================== 校验与保存 ====================
  function validateConfig() {
    if (!CONFIG.activityEnabled) return '';
    if (!String(CONFIG.activityName).trim()) return '请填写活动名称';
    if (!CONFIG.schedule.startTime || !CONFIG.schedule.endTime) return '活动开启时必须选择开始和结束时间';
    if (new Date(CONFIG.schedule.startTime) >= new Date(CONFIG.schedule.endTime)) return '结束时间必须晚于开始时间';
    return '';
  }

  function setSaving(saving) {
    var btn = byId('btn-save');
    btn.disabled = saving;
    btn.textContent = saving ? '保存中…' : '保存配置';
  }

  // 落库/导出用的配置协议（与 H5 渲染端约定）：只输出白名单字段，
  // Pad 未开启时置 null 表示降级复用 Phone，弹幕无文案时自动关闭
  function buildExportPayload() {
    function clone(value) { return JSON.parse(JSON.stringify(value)); }

    return {
      schemaVersion: SCHEMA_VERSION,
      updatedAt: new Date().toISOString(),
      activityEnabled: CONFIG.activityEnabled,
      activityName: CONFIG.activityName,
      schedule: clone(CONFIG.schedule),
      theme: clone(CONFIG.theme),
      appEntries: clone(CONFIG.appEntries),
      my: clone(CONFIG.my),
      danmaku: {
        enabled: CONFIG.danmaku.enabled && CONFIG.danmaku.items.length > 0,
        isRandom: CONFIG.danmaku.isRandom,
        speed: danmakuEngine.speed,
        items: CONFIG.danmaku.items.slice()
      },
      padEnabled: CONFIG.padEnabled,
      padFallbackToPhone: !CONFIG.padEnabled,
      assets: {
        phone: clone(CONFIG.assets.phone),
        pad: CONFIG.padEnabled ? clone(CONFIG.assets.pad) : null
      },
      packageModule: clone(CONFIG.packageModule)
    };
  }

  function handleSave() {
    var error = validateConfig();
    if (error) {
      showToast(error);
      return;
    }
    var payload = buildExportPayload();

    setSaving(true);
    fetch(SAVE_URL, {
      method: 'PATCH',
      headers: {
        'Content-Type': 'application/x-www-form-urlencoded; charset=UTF-8',
        'X-CSRF-Token': csrfToken(),
        'X-Requested-With': 'XMLHttpRequest'
      },
      credentials: 'same-origin',
      body: 'h5_contents=' + encodeURIComponent(JSON.stringify(payload))
    }).then(function (res) {
      return res.json();
    }).then(function (res) {
      setSaving(false);
      if (res && res.success) {
        SAVED_CONFIG = payload;
        byId('saved-at').textContent = '已保存：' + new Date().toLocaleString('zh-CN');
        showToast('保存成功');
      } else {
        showToast((res && res.message) || '保存失败');
      }
    }).catch(function () {
      setSaving(false);
      showToast('保存失败，请重试');
    });
  }

  function restoreSaved() {
    if (!SAVED_CONFIG) {
      showToast('当前活动还没有已保存的配置');
      return;
    }
    CONFIG = loadConfig(SAVED_CONFIG);
    activeCardSide = CONFIG.packageModule.defaultSelected === 'right' ? 'right' : 'left';
    syncFormFromConfig();
    switchDeviceMode(currentDevice);
    renderAll();
    showToast('已还原为最近保存的配置');
  }

  function showJsonModal() {
    byId('json-output').textContent = JSON.stringify(buildExportPayload(), null, 2);
    byId('json-modal').classList.add('open');
  }

  function closeJsonModal() {
    byId('json-modal').classList.remove('open');
  }

  function copyJson() {
    var text = byId('json-output').textContent;
    if (navigator.clipboard && navigator.clipboard.writeText) {
      navigator.clipboard.writeText(text).then(function () { showToast('JSON 已复制到剪贴板'); });
      return;
    }
    var area = document.createElement('textarea');
    area.value = text;
    document.body.appendChild(area);
    area.select();
    document.execCommand('copy');
    area.remove();
    showToast('JSON 已复制到剪贴板');
  }

  function downloadJson() {
    var blob = new Blob([byId('json-output').textContent], { type: 'application/json' });
    var a = document.createElement('a');
    a.href = URL.createObjectURL(blob);
    a.download = 'activity_' + ((BOOTSTRAP.activity || {}).id || '') + '_h5_config.json';
    a.click();
    URL.revokeObjectURL(a.href);
  }

  // ==================== 提示与事件绑定 ====================
  var toastTimer = null;

  function showToast(msg) {
    var el = byId('toast');
    el.textContent = msg;
    el.className = 'toast';

    if (/失败|超过|必须|请先|请填写|没有有效|不在当前/.test(msg)) {
      el.classList.add('toast-error');
    } else if (/成功|已复制|已还原|已保存/.test(msg)) {
      el.classList.add('toast-success');
    }

    el.style.display = 'block';
    clearTimeout(toastTimer);
    toastTimer = setTimeout(function () { el.style.display = 'none'; }, 3000);
  }

  function bindEvents() {
    document.addEventListener('click', function (e) {
      var tabBtn = e.target.closest('.cms-tab-btn');
      if (tabBtn) { switchCmsTab(tabBtn.getAttribute('data-tab'), tabBtn); return; }

      var deviceTab = e.target.closest('.device-tab');
      if (deviceTab) { switchDeviceMode(deviceTab.getAttribute('data-device')); return; }

      var removeSliceBtn = e.target.closest('[data-remove-slice]');
      if (removeSliceBtn) {
        removeSlice(removeSliceBtn.getAttribute('data-remove-slice'), Number(removeSliceBtn.getAttribute('data-index')));
        return;
      }

      var removeDanmakuBtn = e.target.closest('[data-remove-danmaku]');
      if (removeDanmakuBtn) { removeDanmaku(Number(removeDanmakuBtn.getAttribute('data-remove-danmaku'))); return; }

      if (e.target.closest('#btn-save')) { handleSave(); return; }
      if (e.target.closest('#btn-restore')) { restoreSaved(); return; }
      if (e.target.closest('#btn-show-json')) { showJsonModal(); return; }
      if (e.target.closest('#btn-close-json')) { closeJsonModal(); return; }
      if (e.target.closest('#btn-copy-json')) { copyJson(); return; }
      if (e.target.closest('#btn-download-json')) { downloadJson(); return; }

      var cardSide = e.target.closest('[data-card-side]');
      if (cardSide) { selectCardSide(cardSide.getAttribute('data-card-side')); return; }

      if (e.target.closest('#sticky-buy-btn') || e.target.closest('#main-cta-btn')) { handleMockBuy(); }
    });

    document.addEventListener('change', function (e) {
      var el = e.target;
      if (el.id === 'cfg-activity-enabled') { toggleActivityEnabled(el.checked); return; }
      if (el.id === 'cfg-pad-enabled') { togglePadEnabled(el.checked); return; }
      if (el.id === 'cfg-phone-hero-color-enabled') { toggleHeroColorEnabled('phoneHeroColorEnabled', el.checked); return; }
      if (el.id === 'cfg-pad-hero-color-enabled') { toggleHeroColorEnabled('padHeroColorEnabled', el.checked); return; }
      if (el.id === 'cfg-danmaku-random') { toggleDanmakuRandom(el.checked); return; }
      if (el.id === 'cfg-start-time') { CONFIG.schedule.startTime = el.value; return; }
      if (el.id === 'cfg-end-time') { CONFIG.schedule.endTime = el.value; return; }
      if (el.id === 'cfg-left-pkg') { onSelectPackage('left', el.value); return; }
      if (el.id === 'cfg-right-pkg') { onSelectPackage('right', el.value); return; }
      if (el.getAttribute('data-entry-upload')) { handleEntryImgUpload(el.getAttribute('data-entry-upload'), el); return; }
      if (el.id === 'my-banner-file') { handleMyBannerUpload(el); return; }
      if (el.getAttribute('data-slice-upload')) { handleSliceUpload(el.getAttribute('data-slice-upload'), el); return; }
      if (el.id === 'danmaku-txt') { handleDanmakuTxtUpload(el); }
    });

    document.addEventListener('input', function (e) {
      var el = e.target;
      if (el.id === 'cfg-activity-name') { CONFIG.activityName = el.value; return; }
      if (el.id === 'cfg-bottom-text') { CONFIG.appEntries.bottomText = el.value; renderPreview(); return; }
      if (el.id === 'cfg-hero-color') { updateThemeColor('heroTopColor', el.value); return; }
      if (el.id === 'cfg-bg-color') { updateThemeColor('pageBgColor', el.value); return; }
      if (el.hasAttribute('data-stat')) {
        updateStat(Number(el.getAttribute('data-stat')), el.getAttribute('data-field'), el.value);
        return;
      }
      if (el.hasAttribute('data-hl')) {
        updateCardHighlight(el.getAttribute('data-card-side-input'), Number(el.getAttribute('data-hl')), el.getAttribute('data-field'), el.value);
        return;
      }
      if (el.hasAttribute('data-card-bonus')) {
        updateCardBonusDays(el.getAttribute('data-card-side-input'), el.value);
        return;
      }
      if (el.hasAttribute('data-card-purchase-limit')) {
        updateCardPurchaseLimit(el.getAttribute('data-card-side-input'), el.value);
        return;
      }
      var cardField = el.getAttribute('data-card-field');
      if (cardField) {
        updateCardField(el.getAttribute('data-card-side-input'), cardField, el.value);
      }
    });
  }

  bindEvents();
  initApp();
})();
