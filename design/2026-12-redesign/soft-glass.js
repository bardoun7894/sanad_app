/* Sanad Soft Glass — Interactive Motion & State Controller (Zero-Emoji) */
(function () {
  const SCREENS = ['therapists', 'community', 'badges', 'more'];
  let activeScreen = 'therapists';
  let timerSeconds = 3 * 3600 + 42 * 60 + 18;
  let challengeState = 'counting'; // 'counting' | 'ready' | 'done'
  let reactionCount = 24;
  let activeReaction = null;

  const REACTIONS = {
    like:  { label: 'أعجبني',  color: '#1594AC' },
    love:  { label: 'أحببته',  color: '#C84B62' },
    care:  { label: 'أدعمك',   color: '#C97B2B' },
    joy:   { label: 'أضحكني',  color: '#B68A1E' },
    sad:   { label: 'أحزنني',  color: '#4E74A6' },
    angry: { label: 'أغضبني',  color: '#B85543' }
  };

  const TIER_LABELS = {
    gold:   { name: 'بطل الشهر — الذهبية', pill: 'إكمال 100% · إطار ذهبي مفعّل' },
    silver: { name: 'الملتزم النفسي — الفضية', pill: 'إكمال 66%+ · إطار فضي مفعّل' },
    bronze: { name: 'خطوة السند — البرونزية', pill: 'إكمال 50%+ · إطار برونزي مفعّل' }
  };

  function setScreen(name, animate = true) {
    const idx = SCREENS.indexOf(name);
    if (idx === -1) return;
    activeScreen = name;

    document.querySelectorAll('.sg-view').forEach((el) => {
      const match = el.dataset.view === name;
      el.classList.toggle('is-active', match);
      el.classList.remove('is-entering');
      if (match && animate) {
        void el.offsetWidth;
        el.classList.add('is-entering');
      }
    });
    document.querySelectorAll('.sg-sw-btn').forEach((btn) => {
      btn.classList.toggle('is-active', btn.dataset.target === name);
    });
    document.querySelectorAll('.sg-dock-btn').forEach((btn) => {
      btn.classList.toggle('is-active', btn.dataset.target === name);
    });

    const thumb = document.getElementById('sgSwThumb');
    if (thumb) {
      thumb.style.transform = `translateX(${-idx * 100}%)`;
    }

    const vp = document.getElementById('sgViewport');
    if (vp) vp.scrollTop = 0;
  }

  function replayEntrance() {
    const view = document.querySelector(`.sg-view[data-view="${activeScreen}"]`);
    if (!view) return;
    view.classList.remove('is-entering');
    void view.offsetWidth;
    view.classList.add('is-entering');
  }

  function initSegmented(segId, onToggle) {
    const seg = document.getElementById(segId);
    if (!seg) return;
    const btns = seg.querySelectorAll('.sg-seg-btn');
    btns.forEach((btn, i) => {
      btn.addEventListener('click', () => {
        seg.dataset.pos = String(i);
        btns.forEach((b, j) => b.classList.toggle('is-active', j === i));
        onToggle(i);
      });
    });
  }

  function formatHMS(sec) {
    const h = String(Math.floor(sec / 3600)).padStart(2, '0');
    const m = String(Math.floor((sec % 3600) / 60)).padStart(2, '0');
    const s = String(sec % 60).padStart(2, '0');
    return `${h}:${m}:${s}`;
  }

  function renderTimer() {
    const label = document.getElementById('sgRingText');
    const arc = document.getElementById('sgRingArc');
    const btn = document.getElementById('sgCompleteBtn');
    const card = document.getElementById('sgTimerCard');
    const sub = document.getElementById('sgTimerSub');
    if (!label || !arc || !btn) return;

    const total = 10 * 3600;
    const elapsed = Math.min(total, total - timerSeconds);
    const ratio = challengeState === 'counting' ? elapsed / total : 1;
    const circumference = 163.36;
    arc.style.strokeDashoffset = String(circumference * (1 - ratio));

    if (challengeState === 'counting') {
      label.textContent = formatHMS(timerSeconds).slice(0, 5);
      btn.textContent = `يتفعّل بعد ${formatHMS(timerSeconds)}`;
      btn.className = 'sg-mini-btn is-locked';
      btn.disabled = true;
      sub.textContent = 'تأمّل هادئ لمدّة 10 دقائق — يتحقّق الخادم بعد 10 ساعات من البدء';
    } else if (challengeState === 'ready') {
      label.textContent = '10:00';
      arc.style.stroke = '#1594AC';
      btn.textContent = 'تسجيل الإنجاز';
      btn.className = 'sg-mini-btn is-ready';
      btn.disabled = false;
      sub.textContent = 'اكتملت مهلة التحقّق (10 ساعات) — يمكنك الآن تسجيل إنجاز اليوم';
      if (card) {
        card.classList.remove('is-unlocked');
        void card.offsetWidth;
        card.classList.add('is-unlocked');
      }
    } else {
      label.textContent = '100%';
      arc.style.stroke = '#167A5E';
      btn.textContent = 'أُنجز تحدي اليوم';
      btn.className = 'sg-mini-btn is-done';
      btn.disabled = true;
      sub.textContent = 'ارتفع رصيدك الشهري إلى 25/30 يوماً — تبقّت 5 أيام للذهبية';
      const fill = document.getElementById('sgProgFill');
      const count = document.getElementById('sgProgCount');
      const note = document.getElementById('sgProgNote');
      if (fill) fill.style.width = '83.3%';
      if (count) count.innerHTML = '<bdi>25/30</bdi> يوماً';
      if (note) note.textContent = 'تبقّت 5 أيام لشارة بطل الشهر الذهبية';
    }
  }

  function simulate10hUnlock() {
    setScreen('badges');
    timerSeconds = 0;
    challengeState = 'ready';
    renderTimer();
  }

  function toggleModal(open) {
    const m = document.getElementById('sgCelebrationModal');
    if (m) m.classList.toggle('is-open', open);
  }

  function equipTier(tier) {
    const ring = document.getElementById('sgProfileRing');
    const title = document.getElementById('sgHeroTier');
    const pill = document.getElementById('sgHeroPill');
    if (ring) ring.dataset.tier = tier;
    if (title && TIER_LABELS[tier]) title.textContent = TIER_LABELS[tier].name;
    if (pill && TIER_LABELS[tier]) pill.textContent = TIER_LABELS[tier].pill;
    document.querySelectorAll('.sg-tier-card').forEach((c) => {
      c.classList.toggle('is-equipped', c.dataset.tier === tier);
    });
  }

  const MONTH_DAYS = [
    [1,'أ1 · الرسو','تنفّس هادئ لثلاث دقائق'],[2,'أ1 · الرسو','لحظة حضور بلا شاشات'],
    [3,'أ1 · الرسو','تسمية الشعور السائد'],[4,'أ1 · الرسو','إرخاء الكتفين والفك'],
    [5,'أ1 · الرسو','كوب ماء بوعي تام'],[6,'أ1 · الرسو','المشي الهادئ لعشر دقائق'],
    [7,'أ1 · الرسو','تدوين إنجاز صغير (أسبوع مكتمل)'],[8,'أ2 · الهدوء','إيقاف فكرة مقلقة'],
    [9,'أ2 · الهدوء','تقليل ضجيج الإشعارات'],[10,'أ2 · الهدوء','رسالة لطف للنفس'],
    [11,'أ2 · الهدوء','تفريغ الذهن على ورق'],[12,'أ2 · الهدوء','طقس تهدئة قبل النوم'],
    [13,'أ2 · الهدوء','قبول ما خارج السيطرة'],[14,'أ2 · الهدوء','استراحة منتصف اليوم'],
    [15,'أ3 · الحدود · 50% برونزية','حدّ لطيف وواضح'],[16,'أ3 · الحدود','رسالة اطمئنان لصديق'],
    [17,'أ3 · الحدود','الإنصات دون مقاطعة'],[18,'أ3 · الحدود','التخفّف من المقارنة'],
    [19,'أ3 · الحدود','طلب مساعدة صغيرة'],[20,'أ3 · الحدود · 66% فضية','تقدير شخص في حياتك'],
    [21,'أ3 · الحدود','مساحة هدوء شخصية'],[22,'أ4 · الامتنان','إعادة صياغة تحدٍ'],
    [23,'أ4 · الامتنان','ترتيب ركن واحد'],[24,'أ4 · الامتنان','ثلاث نعم يومية'],
    [25,'أ4 · اليوم','التأمّل في رحلة الشهر'],[26,'أ4 · الامتنان','فعل لطف صامت'],
    [27,'أ4 · الامتنان','وجبة بلا تشتّت'],[28,'أ4 · الامتنان','التسامح مع التقصير'],
    [29,'أ4 · الامتنان','رسالة لذاتك القادمة'],[30,'أ4 · الختام · 100% ذهبية','احتفاء بالاستمرارية']
  ];

  function playCue(cue) {
    if (window.SanadAudio) window.SanadAudio.play(cue);
  }

  function initMonthGrid() {
    const grid = document.getElementById('sgMonthGrid');
    const detail = document.getElementById('sgDayDetail');
    if (!grid || !detail) return;
    MONTH_DAYS.forEach(([day, arc, title]) => {
      const b = document.createElement('button');
      b.type = 'button';
      b.className = 'sg-day-cell';
      if (day <= 24) b.classList.add('is-done');
      if (day === 25) b.classList.add('is-today', 'is-selected');
      if (day === 15) b.classList.add('is-bronze');
      if (day === 20) b.classList.add('is-silver');
      if (day === 30) b.classList.add('is-gold');
      b.textContent = String(day);
      b.addEventListener('click', () => {
        playCue('tap');
        grid.querySelectorAll('.sg-day-cell').forEach((c) => c.classList.remove('is-selected'));
        b.classList.add('is-selected');
        detail.innerHTML = `<strong>اليوم ${day} (${arc}):</strong> ${title}`;
      });
      grid.appendChild(b);
    });
  }

  document.addEventListener('DOMContentLoaded', () => {
    document.querySelectorAll('.sg-sw-btn, .sg-dock-btn').forEach((btn) => {
      btn.addEventListener('click', () => {
        playCue('glide');
        setScreen(btn.dataset.target);
      });
    });

    initSegmented('sgTherapySeg', (pos) => {
      playCue('glide');
      const f = document.getElementById('sgTherapyFind');
      const b = document.getElementById('sgTherapyBookings');
      if (f) f.style.display = pos === 0 ? 'block' : 'none';
      if (b) b.style.display = pos === 1 ? 'block' : 'none';
    });

    initSegmented('sgCommSeg', (pos) => {
      playCue('glide');
      const p = document.getElementById('sgFeedPeople');
      const o = document.getElementById('sgFeedOfficial');
      if (p) p.style.display = pos === 0 ? 'block' : 'none';
      if (o) o.style.display = pos === 1 ? 'block' : 'none';
    });

    document.querySelectorAll('.sg-therapy-card').forEach((card) => {
      card.addEventListener('click', () => {
        playCue('tap');
        document.querySelectorAll('.sg-therapy-card').forEach((c) => c.classList.remove('is-selected'));
        card.classList.add('is-selected');
      });
    });

    const reactTrigger = document.getElementById('sgReactTrigger');
    const tray = document.getElementById('sgReactTray');
    const reactLabel = document.getElementById('sgReactLabel');
    const reactCounter = document.getElementById('sgReactCount');

    if (reactTrigger && tray) {
      reactTrigger.addEventListener('click', (e) => {
        e.stopPropagation();
        playCue('tap');
        tray.classList.toggle('is-open');
      });
      document.addEventListener('click', () => tray.classList.remove('is-open'));

      tray.querySelectorAll('.sg-tray-item').forEach((item) => {
        item.addEventListener('click', (e) => {
          e.stopPropagation();
          playCue('reaction');
          const key = item.dataset.react;
          const meta = REACTIONS[key];
          if (!meta) return;
          if (activeReaction === key) {
            activeReaction = null;
            reactionCount -= 1;
            reactTrigger.classList.remove('is-picked');
            reactTrigger.style.color = '';
            if (reactLabel) reactLabel.textContent = 'تفاعل';
          } else {
            if (!activeReaction) reactionCount += 1;
            activeReaction = key;
            reactTrigger.classList.add('is-picked');
            reactTrigger.style.color = meta.color;
            if (reactLabel) reactLabel.textContent = meta.label;
          }
          if (reactCounter) reactCounter.textContent = `${reactionCount} تفاعلاً`;
          tray.classList.remove('is-open');
        });
      });
    }

    const form = document.getElementById('sgCommentForm');
    const input = document.getElementById('sgCommentInput');
    const list = document.getElementById('sgCommentList');
    const countEl = document.getElementById('sgCommentCount');
    let commentTotal = 2;

    if (form && input && list) {
      form.addEventListener('submit', (e) => {
        e.preventDefault();
        const text = input.value.trim();
        if (!text) return;
        playCue('comment');
        const item = document.createElement('div');
        item.className = 'sg-comment';
        const author = document.createElement('div');
        author.className = 'sg-comment-name';
        author.textContent = 'أنت · الآن';
        const body = document.createElement('div');
        body.textContent = text;
        item.append(author, body);
        list.appendChild(item);
        input.value = '';
        commentTotal += 1;
        if (countEl) countEl.textContent = `${commentTotal} تعليقات`;
      });
    }

    document.querySelectorAll('.sg-tier-card').forEach((c) => {
      c.addEventListener('click', () => {
        playCue('tap');
        equipTier(c.dataset.tier);
      });
    });

    const completeBtn = document.getElementById('sgCompleteBtn');
    if (completeBtn) {
      completeBtn.addEventListener('click', () => {
        if (challengeState === 'ready') {
          playCue('complete');
          challengeState = 'done';
          const card = document.getElementById('sgTimerCard');
          if (card) card.classList.add('is-done');
          const count = document.getElementById('sgProgCount');
          if (count) {
            count.classList.remove('is-bumped');
            void count.offsetWidth;
            count.classList.add('is-bumped');
          }
          renderTimer();
        }
      });
    }

    const simBtn = document.getElementById('sgSimUnlock');
    if (simBtn) simBtn.addEventListener('click', () => { playCue('unlock'); simulate10hUnlock(); });

    const openModalBtn = document.getElementById('sgOpenModal');
    if (openModalBtn) openModalBtn.addEventListener('click', () => { setScreen('badges', false); playCue('celebrate'); toggleModal(true); });

    const replayBtn = document.getElementById('sgReplayMotion');
    if (replayBtn) replayBtn.addEventListener('click', () => { playCue('glide'); replayEntrance(); });

    const equipClose = document.getElementById('sgModalEquip');
    if (equipClose) equipClose.addEventListener('click', () => { playCue('complete'); equipTier('gold'); toggleModal(false); });

    const shareClose = document.getElementById('sgModalClose');
    if (shareClose) shareClose.addEventListener('click', () => { playCue('tap'); toggleModal(false); });

    const soundToggle = document.getElementById('sgSoundToggle');
    if (soundToggle) {
      soundToggle.addEventListener('click', () => {
        const next = !(window.SanadAudio && window.SanadAudio.isEnabled());
        if (window.SanadAudio) window.SanadAudio.setEnabled(next);
        soundToggle.classList.toggle('is-muted', !next);
        soundToggle.querySelector('span:last-child').textContent = next ? 'الصوت: مفعّل' : 'الصوت: صامت';
        if (next) playCue('tap');
      });
    }

    document.querySelectorAll('.sg-cue-btn').forEach((b) => {
      b.addEventListener('click', () => playCue(b.dataset.cue));
    });

    initMonthGrid();
    setScreen('badges', false);
    renderTimer();
    setInterval(() => {
      if (challengeState === 'counting' && timerSeconds > 0) {
        timerSeconds -= 1;
        renderTimer();
      }
    }, 1000);
  });
})();
