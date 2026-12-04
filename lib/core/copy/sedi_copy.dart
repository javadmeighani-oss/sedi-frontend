/// Sedi copy catalog, app side (R-043): the ONE place for the app's own notification wording
/// (tray action labels, tray progress labels, smart-notification inbox labels) in fa / ar / en.
///
/// The text of a notification itself comes from the backend (its own catalog, `backend/app/sedi_copy.py`).
/// Rules (checked by `test/sedi_copy_quality_test.dart`): all three languages, the same `{placeholders}`,
/// Persian with half-spaces and the brand «صدی», Arabic in Arabic letters, Sedi's friendly voice.
class SediCopy {
  SediCopy._();

  static const List<String> languages = ['fa', 'ar', 'en'];

  /// `fa-IR` / `FA` -> `fa`; anything unsupported -> `en`.
  static String normalizeLanguage(String? language) {
    final code = (language ?? '').trim().toLowerCase().replaceAll('_', '-').split('-').first;
    return languages.contains(code) ? code : 'en';
  }

  /// The text for [key] in [language] (falls back to English, then to the key itself so a typo is visible).
  static String t(String key, String? language) {
    final entry = entries[key];
    if (entry == null) return key;
    return entry[normalizeLanguage(language)] ?? entry['en'] ?? key;
  }

  static const Map<String, Map<String, String>> entries = {
    // R-123: the waiting bubble while Sedi searches / prepares a long answer (text + blinking dots)
    'chat.waiting.checking': {
      'fa': 'در حال بررسی هستم',
      'ar': 'أراجع الآن',
      'en': 'I am checking',
    },
    'chat.waiting.searching': {
      'fa': 'در حال جست‌وجو هستم',
      'ar': 'أبحث الآن',
      'en': 'I am searching',
    },
    'chat.waiting.long': {
      'fa': 'جست‌وجو کمی بیشتر طول کشید؛ هنوز با تو هستم',
      'ar': 'استغرق البحث وقتاً أطول قليلاً؛ ما زلت معك',
      'en': 'The search is taking a little longer; I am still with you',
    },
    'inbox.title': {
      'fa': 'اعلان‌های هوشمند',
      'ar': 'الإشعارات الذكية',
      'en': 'Smart Notifications',
    },
    'inbox.filterAll': {
      'fa': 'همه',
      'ar': 'الكل',
      'en': 'All',
    },
    'inbox.filterUnread': {
      'fa': 'خوانده‌نشده',
      'ar': 'غير مقروء',
      'en': 'Unread',
    },
    'inbox.filterDelete': {
      'fa': 'حذف',
      'ar': 'حذف',
      'en': 'Delete',
    },
    'inbox.cancelSelection': {
      'fa': 'لغو',
      'ar': 'إلغاء',
      'en': 'Cancel',
    },
    'inbox.deleteSelected': {
      'fa': 'حذف انتخاب‌شده',
      'ar': 'حذف المحدد',
      'en': 'Delete selected',
    },
    'inbox.deleteConfirmTitle': {
      'fa': 'حذف موارد انتخاب‌شده؟',
      'ar': 'حذف المحدد؟',
      'en': 'Delete selected?',
    },
    'inbox.deleteConfirmBody': {
      'fa': 'از صندوق اعلان‌ها حذف می‌شوند. این کار از اینجا قابل بازگشت نیست.',
      'ar': 'ستُزال من صندوق الوارد. لا يمكن التراجع عن ذلك هنا.',
      'en': 'They will be removed from your inbox. This cannot be undone here.',
    },
    'inbox.deleteConfirmAction': {
      'fa': 'حذف',
      'ar': 'حذف',
      'en': 'Delete',
    },
    'inbox.likeAction': {
      'fa': 'پسندیدن',
      'ar': 'إعجاب',
      'en': 'Like',
    },
    'inbox.dislikeAction': {
      'fa': 'فعلاً نه',
      'ar': 'ليس الآن',
      'en': 'Not now',
    },
    'inbox.dislikeReasonTitle': {
      'fa': 'چرا فعلاً نه؟',
      'ar': 'لماذا ليس الآن؟',
      'en': 'Why not now?',
    },
    'inbox.dislikeReasonHint': {
      'fa': 'با یک ضربه جواب بده؛ دفعه‌ی بعد زمان و شکل پیام را مناسب‌تر می‌کنم.',
      'ar': 'اختر إجابة واحدة، وسأجعل الرسالة التالية أنسب وقتًا وشكلًا.',
      'en': 'Tap one answer; I will make the next message fit you better.',
    },
    'inbox.dislikeReasonMore': {
      'fa': 'دلیل دیگر',
      'ar': 'سبب آخر',
      'en': 'Another reason',
    },
    'inbox.dislikeReasonLabel.busy_now': {
      'fa': 'الان درگیرم',
      'ar': 'مشغول الآن',
      'en': "I'm busy now",
    },
    'inbox.dislikeReasonLabel.rest_time': {
      'fa': 'وقت استراحتم است',
      'ar': 'وقت راحتي',
      'en': 'Rest time',
    },
    'inbox.dislikeReasonLabel.not_in_mood': {
      'fa': 'حوصله ندارم',
      'ar': 'لا رغبة لدي',
      'en': 'Not in the mood',
    },
    'inbox.dislikeReasonLabel.too_frequent': {
      'fa': 'زیاد پیام می‌دهی',
      'ar': 'كثيرة جداً',
      'en': 'Too many',
    },
    'inbox.dislikeReasonLabel.irrelevant': {
      'fa': 'به من ربطی ندارد',
      'ar': 'لا تخصني',
      'en': 'Not relevant to me',
    },
    'inbox.dislikeReasonLabel.unclear': {
      'fa': 'نامفهوم بود',
      'ar': 'غير واضحة',
      'en': 'Unclear',
    },
    'inbox.dislikeReasonLabel.not_helpful': {
      'fa': 'به کارم نیامد',
      'ar': 'لم تفدني',
      'en': 'Not helpful',
    },
    'inbox.dislikeReasonLabel.default': {
      'fa': 'وقتش مناسب نبود',
      'ar': 'توقيت غير مناسب',
      'en': 'Wrong time',
    },
    'inbox.planNotDoneTitle': {
      'fa': 'اشکالی ندارد. چه شد؟',
      'ar': 'لا بأس. ماذا حدث؟',
      'en': 'That is fine. What happened?',
    },
    'inbox.planNotDoneHint': {
      'fa': 'با دانستن دلیل، برنامه را برایت راحت‌تر می‌کنم.',
      'ar': 'بمعرفة السبب أجعل برنامجك أسهل عليك.',
      'en': 'Knowing why helps me make your plan easier for you.',
    },
    'inbox.planReasonLabel.no_time': {
      'fa': 'وقت نداشتم',
      'ar': 'ضيق الوقت',
      'en': 'No time',
    },
    'inbox.planReasonLabel.dont_like': {
      'fa': 'خوشم نیامد',
      'ar': 'لم يعجبني',
      'en': "Didn't like it",
    },
    'inbox.planReasonLabel.default': {
      'fa': 'حالم بد بود',
      'ar': 'لست بخير',
      'en': 'Felt unwell',
    },
    'inbox.talkToSedi': {
      'fa': 'صحبت با صدی',
      'ar': 'التحدث مع صدي',
      'en': 'Talk to Sedi',
    },
    'inbox.groupToday': {
      'fa': 'امروز',
      'ar': 'اليوم',
      'en': 'Today',
    },
    'inbox.groupYesterday': {
      'fa': 'دیروز',
      'ar': 'أمس',
      'en': 'Yesterday',
    },
    'inbox.actionFailed': {
      'fa': 'انجام عملیات ممکن نشد. دوباره تلاش کنید.',
      'ar': 'تعذر إكمال الإجراء. حاول مرة أخرى.',
      'en': 'Could not complete action. Try again.',
    },
    'inbox.hideFailed': {
      'fa': 'حذف اعلان‌ها ممکن نشد. دوباره تلاش کنید.',
      'ar': 'تعذر حذف الإشعارات. حاول مرة أخرى.',
      'en': 'Could not delete notifications. Try again.',
    },
    'inbox.loading': {
      'fa': 'در حال بارگذاری اعلان‌ها...',
      'ar': 'جاري تحميل الإشعارات...',
      'en': 'Loading notifications...',
    },
    'inbox.emptyTitle': {
      'fa': 'هیچ اعلان ارسال‌شده‌ای در این بازه تاریخچه نیست',
      'ar': 'لا إشعارات مُرسلة في نافذة السجل هذه',
      'en': 'No sent notifications in this history window',
    },
    'inbox.emptySubtitle': {
      'fa': 'اعلان‌های زمان‌بندی‌شده یا ناموفق اینجا نشان داده نمی‌شوند.',
      'ar': 'الإشعارات المجدولة أو الفاشلة لا تُعرض هنا.',
      'en': 'Scheduled or failed notifications are not shown here.',
    },
    'inbox.fallbackTitle': {
      'fa': 'اعلان',
      'ar': 'إشعار',
      'en': 'Notification',
    },
    'inbox.noDetails': {
      'fa': 'بدون جزئیات',
      'ar': 'بدون تفاصيل',
      'en': 'No details',
    },
    'inbox.markAsRead': {
      'fa': 'علامت به‌عنوان خوانده‌شده',
      'ar': 'تعيين كمقروء',
      'en': 'Mark as read',
    },
    'inbox.now': {
      'fa': 'الان',
      'ar': 'الآن',
      'en': 'Now',
    },
    'inbox.categoryLabel.daily_status': {
      'fa': 'وضعیت روزانه',
      'ar': 'الحالة اليومية',
      'en': 'Daily status',
    },
    'inbox.categoryLabel.reminder': {
      'fa': 'یادآوری',
      'ar': 'تذكير',
      'en': 'Reminder',
    },
    'inbox.categoryLabel.event_reminder': {
      'fa': 'یادآوری رویداد',
      'ar': 'تذكير بالحدث',
      'en': 'Event reminder',
    },
    'inbox.categoryLabel.medication_reminder': {
      'fa': 'یادآوری دارو',
      'ar': 'تذكير بالدواء',
      'en': 'Medication reminder',
    },
    'inbox.categoryLabel.care_follow_up': {
      'fa': 'پیگیری مراقبت',
      'ar': 'متابعة الرعاية',
      'en': 'Care follow-up',
    },
    'inbox.categoryLabel.care_recommendation': {
      'fa': 'پیشنهاد مراقبت',
      'ar': 'توصية رعاية',
      'en': 'Care recommendation',
    },
    'inbox.categoryLabel.engagement_checkin': {
      'fa': 'حال\u200cپرسی',
      'ar': 'اطمئنان',
      'en': 'Check-in',
    },
    'inbox.categoryLabel.health_status': {
      'fa': 'وضعیت سلامت',
      'ar': 'الحالة الصحية',
      'en': 'Health status',
    },
    'inbox.categoryLabel.device_alert': {
      'fa': 'هشدار دستگاه',
      'ar': 'تنبيه الجهاز',
      'en': 'Device alert',
    },
    'inbox.categoryLabel.critical_alert': {
      'fa': 'هشدار مهم',
      'ar': 'تنبيه مهم',
      'en': 'Important alert',
    },
    'inbox.categoryLabel.chat_continuation': {
      'fa': 'گفتگو',
      'ar': 'محادثة',
      'en': 'Conversation',
    },
    'inbox.categoryLabel.system': {
      'fa': 'سیستم',
      'ar': 'النظام',
      'en': 'System',
    },
    'tray.action.like': {
      'fa': 'پسندیدن',
      'ar': 'إعجاب',
      'en': 'Like',
    },
    'tray.action.dislike': {
      'fa': 'فعلاً نه',
      'ar': 'ليس الآن',
      'en': 'Not now',
    },
    // R-073: the tray answers are short (three equal buttons; Samsung cuts anything over about 12 characters).
    'tray.reason.busy_now': {
      'fa': 'الان درگیرم',
      'ar': 'مشغول الآن',
      'en': 'Busy now',
    },
    'tray.reason.rest_time': {
      'fa': 'در استراحتم',
      'ar': 'وقت راحتي',
      'en': 'Resting',
    },
    'tray.reason.not_in_mood': {
      'fa': 'حوصله ندارم',
      'ar': 'لا رغبة لدي',
      'en': 'Not in mood',
    },
    'tray.action.open_chat': {
      'fa': 'صحبت با صدی',
      'ar': 'التحدث مع صدي',
      'en': 'Talk to Sedi',
    },
    'tray.action.done': {
      'fa': 'آره، انجام شد',
      'ar': 'تم',
      'en': 'Done',
    },
    'tray.action.plan_not_done': {
      'fa': 'نشد',
      'ar': 'لم يتم',
      'en': 'Not done',
    },
    'tray.action.later': {
      'fa': 'بعداً',
      'ar': 'لاحقًا',
      'en': 'Later',
    },
    'tray.processing.like': {
      'fa': 'در حال ثبت پسندیدنت…',
      'ar': 'جارٍ تسجيل إعجابك…',
      'en': 'Sending Like…',
    },
    'tray.processing.dislike': {
      'fa': 'در حال ثبت نظرت…',
      'ar': 'جارٍ تسجيل رأيك…',
      'en': 'Sending…',
    },
    'tray.processing.open_chat': {
      'fa': 'در حال آماده\u200cسازی…',
      'ar': 'جارٍ التحضير…',
      'en': 'Preparing…',
    },
    'tray.processing.default': {
      'fa': 'در حال پردازش…',
      'ar': 'جارٍ المعالجة…',
      'en': 'Processing…',
    },
    // R-138 plans / usage / payment (design boards 1-4b)
    'plans.title': {
      'fa': 'پلن‌های صدی',
      'ar': 'خطط صدي',
      'en': 'Sedi plans',
    },
    'plans.intro': {
      'fa': 'چت، یادآوری‌ها، فرستادن پیام صوتی، اتصال گجت و تحلیل داده‌ی گجت در هر سه پلن رایگان و بدون محدودیت است. پلن‌ها فقط تعداد «کارهای تخصصی» در روز را تعیین می‌کنند.',
      'ar': 'المحادثة والتذكيرات وإرسال الرسائل الصوتية وربط الأجهزة وتحليل بياناتها مجانية وبلا حد في الخطط الثلاث. الخطط تحدد فقط عدد «المهام المتخصصة» في اليوم.',
      'en': 'Chat, reminders, sending voice messages, connecting a gadget and analysing its data are free and unlimited in all three plans. The plans only set how many specialist tasks you get per day.',
    },
    'plans.perDay': {
      'fa': 'کار تخصصی در روز',
      'ar': 'مهام متخصصة في اليوم',
      'en': 'specialist tasks a day',
    },
    'plans.unlimited': {
      'fa': 'بدون سقف روزانه',
      'ar': 'بلا سقف يومي',
      'en': 'No daily cap',
    },
    'plans.free.desc': {
      'fa': 'برای شروع و استفادهٔ سبک؛ هر روز از نیمه‌شب تهران دوباره پر می‌شود.',
      'ar': 'للبدء والاستخدام الخفيف؛ تتجدد كل يوم عند منتصف ليل طهران.',
      'en': 'For starting out and light use; it refills every day at Tehran midnight.',
    },
    'plans.plus.desc': {
      'fa': 'برای کسی که برنامهٔ تغذیه، ورزش، فیزیوتراپی و پیدا کردن پزشک را هر روز دنبال می‌کند.',
      'ar': 'لمن يتابع كل يوم خطة التغذية والتمرين والعلاج الطبيعي والبحث عن طبيب.',
      'en': 'For someone who follows a nutrition, exercise and physiotherapy plan and looks for doctors every day.',
    },
    'plans.pro.desc': {
      'fa': 'هر چقدر لازم داری از کارهای تخصصی استفاده کن؛ مناسب کسی که صدی را همهٔ روز همراه خودش دارد.',
      'ar': 'استخدم المهام المتخصصة بقدر ما تحتاج؛ مناسبة لمن يرافقه صدي طوال اليوم.',
      'en': 'Use specialist tasks as much as you need; for someone who has Sedi with them all day.',
    },
    'plans.current': {
      'fa': 'پلن فعلی تو',
      'ar': 'خطتك الحالية',
      'en': 'Your current plan',
    },
    'plans.recommended': {
      'fa': 'پیشنهاد صدی',
      'ar': 'اقتراح صدي',
      'en': 'Sedi suggests',
    },
    'plans.price.pending': {
      'fa': 'قیمت به‌زودی اعلام می‌شود',
      'ar': 'سيُعلن السعر قريبًا',
      'en': 'Price coming soon',
    },
    'plans.upgrade.plus': {
      'fa': 'ارتقا به پلاس',
      'ar': 'الترقية إلى بلس',
      'en': 'Upgrade to Plus',
    },
    'plans.upgrade.pro': {
      'fa': 'ارتقا به پرو',
      'ar': 'الترقية إلى برو',
      'en': 'Upgrade to Pro',
    },
    'plans.what.title': {
      'fa': 'کار تخصصی یعنی چه؟',
      'ar': 'ما المهمة المتخصصة؟',
      'en': 'What is a specialist task?',
    },
    'plans.what.body': {
      'fa': 'برنامهٔ تغذیه، ورزش و فیزیوتراپی، پیدا کردن پزشک، فیزیوتراپ، داروخانه و آزمایشگاه، فایل خلاصهٔ وضعیت، تحلیل نسخه و آزمایش، دستیار صوتی، گفت‌وگوی تصویری، ساخت تصویر و جست‌وجوهای تخصصی. هر بار که یکی را شروع می‌کنی یک واحد حساب می‌شود.',
      'ar': 'خطة التغذية والتمرين والعلاج الطبيعي، والبحث عن طبيب أو أخصائي علاج طبيعي أو صيدلية أو مختبر، وملف ملخص الحالة، وتحليل الوصفات والفحوص، والمساعد الصوتي، والمحادثة المرئية، وإنشاء الصور، وعمليات البحث المتخصصة. كل مرة تبدأ واحدة منها تُحسب وحدة.',
      'en': 'Nutrition, exercise and physiotherapy plans, finding a doctor, physiotherapist, pharmacy or lab, the status file, prescription and lab analysis, the voice assistant, visual chat, image creation and specialist searches. Each time you start one it counts as one unit.',
    },
    'plans.what.free': {
      'fa': 'دیدن برنامهٔ امروز، ثبت «انجام دادم»، جواب دادن به پرسش پیگیری و ادامهٔ همان جست‌وجو حساب نمی‌شود. موقعیت‌های اورژانسی و پیگیری مراقبتی هیچ‌وقت متوقف نمی‌شوند.',
      'ar': 'مشاهدة برنامج اليوم وتسجيل «تم» والإجابة عن أسئلة المتابعة ومواصلة البحث نفسه لا تُحسب. حالات الطوارئ والمتابعة الرعائية لا تتوقف أبدًا.',
      'en': 'Viewing the plan for today, marking "done", answering a follow-up question and continuing the same search are not counted. Emergencies and care follow-up are never stopped.',
    },
    'usage.title': {
      'fa': 'مصرف من',
      'ar': 'استهلاكي',
      'en': 'My usage',
    },
    'usage.card.title': {
      'fa': 'اشتراک من',
      'ar': 'اشتراكي',
      'en': 'My plan',
    },
    'usage.today': {
      'fa': 'امروز {used} از {limit} کار تخصصی',
      'ar': 'اليوم {used} من {limit} مهام متخصصة',
      'en': 'Today {used} of {limit} specialist tasks',
    },
    'usage.today.unlimited': {
      'fa': 'امروز {used} کار تخصصی انجام دادی',
      'ar': 'أنجزت اليوم {used} مهام متخصصة',
      'en': 'Today you did {used} specialist tasks',
    },
    'usage.reset': {
      'fa': 'فردا از نیمه‌شب تهران دوباره {limit} کار داری.',
      'ar': 'غدًا بعد منتصف ليل طهران تعود لك {limit} مهام.',
      'en': 'Tomorrow after Tehran midnight you have {limit} tasks again.',
    },
    'usage.month': {
      'fa': 'این ماه {n} کار تخصصی',
      'ar': 'هذا الشهر {n} مهام متخصصة',
      'en': 'This month {n} specialist tasks',
    },
    'usage.freeNote': {
      'fa': 'چت، یادآوری‌ها، پیام صوتی و اتصال گجت در همهٔ پلن‌ها بدون محدودیت است.',
      'ar': 'المحادثة والتذكيرات والرسائل الصوتية وربط الأجهزة بلا حد في كل الخطط.',
      'en': 'Chat, reminders, voice messages and gadget connection are unlimited in every plan.',
    },
    'usage.seePlans': {
      'fa': 'مشاهدهٔ پلن‌ها',
      'ar': 'عرض الخطط',
      'en': 'See plans',
    },
    'usage.error': {
      'fa': 'الان نتوانستم مصرفت را بگیرم؛ کمی بعد دوباره امتحان کن.',
      'ar': 'تعذر تحميل استهلاكك الآن؛ جرّب بعد قليل.',
      'en': 'I could not load your usage right now; try again in a moment.',
    },
    // the box when the daily allowance is used up (same texts as the backend 429 body, used if it carries none)
    'plans.limit.free': {
      'fa': 'سهمیهٔ امروزت تمام شد؛ پلن کاری خودت را ارتقا بده یا یک روز صبر کن.',
      'ar': 'يرجى ترقية خطتك أو الانتظار يومًا واحدًا.',
      'en': 'Please upgrade your plan or wait one day.',
    },
    'plans.limit.plus': {
      'fa': 'سهمیهٔ امروز پلن پلاس تمام شد؛ می‌توانی به پلن پرو بروی یا یک روز صبر کنی.',
      'ar': 'انتهت حصة اليوم في خطة بلس؛ يمكنك الانتقال إلى خطة برو أو الانتظار يومًا واحدًا.',
      'en': 'The Plus allowance for today is used up; you can move to Pro or wait one day.',
    },
    'plans.limit.fair_use': {
      'fa': 'امروز سهمیهٔ استفادهٔ منصفانه تمام شد؛ فردا ادامه می‌دهیم.',
      'ar': 'انتهت حصة الاستخدام العادل لهذا اليوم؛ نواصل غدًا.',
      'en': 'The fair-use allowance for today is used up; we continue tomorrow.',
    },
    'plans.limit.cta.upgrade': {
      'fa': 'ارتقای پلن',
      'ar': 'ترقية الخطة',
      'en': 'Upgrade plan',
    },
    'plans.limit.cta.later': {
      'fa': 'بعداً',
      'ar': 'لاحقًا',
      'en': 'Maybe later',
    },
    'pay.title': {
      'fa': 'پرداخت امن',
      'ar': 'دفع آمن',
      'en': 'Secure payment',
    },
    'pay.notActive.title': {
      'fa': 'درگاه پرداخت هنوز فعال نیست',
      'ar': 'بوابة الدفع غير مفعّلة بعد',
      'en': 'The payment gateway is not active yet',
    },
    'pay.notActive.body': {
      'fa': 'وقتی قیمت پلن‌ها مشخص و درگاه وصل شود، همین صفحه کار می‌کند.',
      'ar': 'عندما تُحدَّد أسعار الخطط وتُربط البوابة تعمل هذه الصفحة نفسها.',
      'en': 'Once plan prices are set and the gateway is connected, this same page will work.',
    },
    'pay.soon': {
      'fa': 'به‌زودی',
      'ar': 'قريبًا',
      'en': 'Soon',
    },
    'pay.plan': {
      'fa': 'پلن انتخابی',
      'ar': 'الخطة المختارة',
      'en': 'Selected plan',
    },
    'pay.monthly': {
      'fa': 'ماهانه',
      'ar': 'شهري',
      'en': 'Monthly',
    },
    'pay.yearly': {
      'fa': 'سالانه',
      'ar': 'سنوي',
      'en': 'Yearly',
    },
    'pay.amount': {
      'fa': 'مبلغ قابل پرداخت',
      'ar': 'المبلغ المستحق',
      'en': 'Amount due',
    },
    'pay.amount.pending': {
      'fa': 'بعد از تعیین قیمت نمایش داده می‌شود',
      'ar': 'يظهر بعد تحديد السعر',
      'en': 'Shown once the price is set',
    },
    'pay.method': {
      'fa': 'روش پرداخت',
      'ar': 'طريقة الدفع',
      'en': 'Payment method',
    },
    'pay.method.gateway': {
      'fa': 'درگاه پرداخت صدی',
      'ar': 'بوابة دفع صدي',
      'en': 'Sedi payment gateway',
    },
    'pay.method.sub': {
      'fa': 'پرداخت به تومان، از طریق درگاه بانکی',
      'ar': 'الدفع بالتومان عبر بوابة مصرفية',
      'en': 'Pay in toman through a bank gateway',
    },
    'pay.secure': {
      'fa': 'پرداخت در صفحهٔ امن درگاه انجام می‌شود. صدی شمارهٔ کارت یا رمز تو را نمی‌بیند و نگه نمی‌دارد.',
      'ar': 'يتم الدفع في صفحة البوابة الآمنة. لا يرى صدي رقم بطاقتك أو رمزك ولا يحتفظ بهما.',
      'en': 'Payment happens on the gateway\'s secure page. Sedi never sees or keeps your card number or PIN.',
    },
    'pay.button.disabled': {
      'fa': 'پرداخت (فعلاً غیرفعال)',
      'ar': 'الدفع (معطّل حاليًا)',
      'en': 'Pay (disabled for now)',
    },
  };
}
