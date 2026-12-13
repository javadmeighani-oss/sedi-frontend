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
    // R-184 am.2/am.3: Sedi's voice in the chat (listen pill, preparing state, the «Sedi replies with voice» switch)
    'voice.listen': {
      'fa': 'گوش بده',
      'ar': 'استمع',
      'en': 'Listen',
    },
    'voice.pause': {
      'fa': 'مکث',
      'ar': 'إيقاف مؤقت',
      'en': 'Pause',
    },
    'voice.preparing': {
      'fa': 'صدایش را آماده می‌کنم',
      'ar': 'أجهّز الصوت',
      'en': 'Preparing the voice',
    },
    'voice.failed': {
      'fa': 'الان نتوانستم صدایش را آماده کنم؛ متنش همین‌جاست.',
      'ar': 'لم أستطع تجهيز الصوت الآن؛ النص هنا.',
      'en': 'I could not prepare the voice just now; the text is right here.',
    },
    // R-184 am.6: voice bubbles (words closed until the user opens them) and the user's voice message in the chat
    'voice.text': {
      'fa': 'متن',
      'ar': 'النص',
      'en': 'Text',
    },
    'voice.text.hide': {
      'fa': 'بستن متن',
      'ar': 'إخفاء النص',
      'en': 'Hide text',
    },
    'voice.converting': {
      'fa': 'در حال تبدیل صدا به متن',
      'ar': 'أحوّل الصوت إلى نص',
      'en': 'Turning the voice into text',
    },
    'voice.words.failed': {
      'fa': 'نتوانستم متن را بخوانم؛ دوباره امتحان کنیم؟',
      'ar': 'لم أستطع قراءة النص؛ هل نحاول مرة أخرى؟',
      'en': 'I could not read the words; shall we try again?',
    },
    'voice.retry': {
      'fa': 'تلاش دوباره',
      'ar': 'حاول مرة أخرى',
      'en': 'Try again',
    },
    'chat.sedi.settings': {
      'fa': 'تنظیمات صدی',
      'ar': 'إعدادات صدي',
      'en': 'Sedi settings',
    },
    'voice.setting.title': {
      'fa': 'صدی با صدا جواب بدهد',
      'ar': 'صدي تردّ بالصوت',
      'en': 'Sedi replies with voice',
    },
    'voice.setting.body': {
      'fa': 'پاسخ‌های بعدی صدی را بخوان و متنشان را هم نشان بده.',
      'ar': 'اقرأ ردود صدي القادمة واعرض نصها أيضاً.',
      'en': "Read Sedi's next replies aloud and show their text too.",
    },
    'voice.setting.note': {
      'fa': 'فرستادن پیام صوتی همیشه ممکن است؛ این فقط صدای خود صدی را روشن می‌کند. هر وقت خواستی از همین‌جا خاموشش کن.',
      'ar': 'إرسال الرسائل الصوتية متاح دائماً؛ هذا يشغّل صوت صدي فقط. أوقفه من هنا متى شئت.',
      'en': 'You can always send voice messages; this only turns on Sedi\'s own voice. Switch it off here whenever you like.',
    },
    'voice.setting.on': {
      'fa': 'صدای صدی روشن است',
      'ar': 'صوت صدي مفعّل',
      'en': "Sedi's voice is on",
    },
    'voice.setting.off': {
      'fa': 'صدای صدی خاموش است',
      'ar': 'صوت صدي متوقف',
      'en': "Sedi's voice is off",
    },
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
    // FE-L1 nutrition page «حساب امروز» (design board Nutrition; R-133 am.10)
    'nutrition.account.title': {'fa': 'حساب امروز', 'ar': 'حساب اليوم', 'en': 'Today\'s account'},
    'nutrition.goal': {
      'fa': 'هدف: {low} تا {high} کیلوکالری (تقریبی)',
      'ar': 'الهدف: {low} إلى {high} سعرة (تقريبًا)',
      'en': 'Goal: {low} to {high} kcal (approx.)',
    },
    'nutrition.left': {'fa': 'کیلوکالری مانده', 'ar': 'سعرة متبقية', 'en': 'kcal left'},
    'nutrition.within': {'fa': 'در بازهٔ امروزت هستی', 'ar': 'أنت ضمن نطاق اليوم', 'en': 'You are inside today\'s range'},
    'nutrition.over': {'fa': 'از بازهٔ امروز بیشتر شده', 'ar': 'تجاوزت نطاق اليوم', 'en': 'Above today\'s range'},
    'nutrition.empty': {
      'fa': 'هنوز وعده‌ای برای امروز ثبت نشده.',
      'ar': 'لم تُسجَّل أي وجبة اليوم بعد.',
      'en': 'No meal is recorded for today yet.',
    },
    'nutrition.slot.breakfast': {'fa': 'صبحانه', 'ar': 'الفطور', 'en': 'Breakfast'},
    'nutrition.slot.lunch': {'fa': 'ناهار', 'ar': 'الغداء', 'en': 'Lunch'},
    'nutrition.slot.dinner': {'fa': 'شام', 'ar': 'العشاء', 'en': 'Dinner'},
    'nutrition.slot.snack': {'fa': 'میان‌وعده', 'ar': 'وجبة خفيفة', 'en': 'Snack'},
    'nutrition.slot.drink': {'fa': 'نوشیدنی', 'ar': 'مشروب', 'en': 'Drink'},
    'nutrition.slot.other': {'fa': 'وعده', 'ar': 'وجبة', 'en': 'Meal'},
    'nutrition.logChat': {'fa': 'ثبت وعده در گفتگو با صدی', 'ar': 'سجّل وجبتك في الحوار مع صدي', 'en': 'Log a meal in chat with Sedi'},
    'nutrition.suggest.title': {
      'fa': 'پیشنهاد غذا برای {n} کیلوکالری مانده',
      'ar': 'اقتراح طعام لـ {n} سعرة متبقية',
      'en': 'Food ideas for the {n} kcal left',
    },
    'nutrition.suggest.plain': {'fa': 'پیشنهاد غذا', 'ar': 'اقتراح طعام', 'en': 'Food ideas'},
    'nutrition.replace': {'fa': 'جایگزین کن', 'ar': 'استبدل', 'en': 'Replace'},
    'nutrition.replace.title': {'fa': 'با غذای خودت عوض کن', 'ar': 'استبدله بطعامك', 'en': 'Swap it for your own food'},
    'nutrition.own.title': {'fa': 'یا غذای خودت را بگذار', 'ar': 'أو ضع طعامك أنت', 'en': 'Or put your own food'},
    'nutrition.own.sub': {
      'fa': 'غذاهایی که قبلاً با صدی ثبت کرده‌ای:',
      'ar': 'أطعمة سجّلتها سابقًا مع صدي:',
      'en': 'Foods you already logged with Sedi:',
    },
    'nutrition.own.hint': {
      'fa': 'غذایی که می‌خواهی ثبت کنی را بنویس',
      'ar': 'اكتب الطعام الذي تريد تسجيله',
      'en': 'Write the food you want to log',
    },
    'nutrition.own.add': {'fa': 'افزودن', 'ar': 'إضافة', 'en': 'Add'},
    'nutrition.note': {
      'fa': 'عددها تقریبی‌اند. با نشانهٔ جایگزینی هر ردیف را با غذای خودت عوض می‌کنی؛ اگر غذایی در جدول من نبود، در گفتگو اندازه‌اش را می‌پرسم و انرژی‌اش را حساب می‌کنم. هر ردیف را بزنی، به حساب امروز اضافه می‌شود و در گفتگو هم می‌دانم.',
      'ar': 'الأرقام تقريبية. بعلامة الاستبدال تغيّر كل صف بطعامك أنت؛ وإن لم يكن الطعام في جدولي أسألك في الحوار عن كميته وأحسب طاقته. وعندما تضغط أي صف يُضاف إلى حساب اليوم وأعرفه في الحوار أيضًا.',
      'en': 'Numbers are approximate. The swap mark lets you replace any row with your own food; if a food is not in my table I ask the size in chat and work out its energy. Tap a row and it is added to today\'s account, and I know it in chat too.',
    },
    'nutrition.logged': {'fa': 'به حساب امروز اضافه شد', 'ar': 'أُضيف إلى حساب اليوم', 'en': 'Added to today\'s account'},
    'nutrition.notLogged': {'fa': 'ثبت نشد؛ دوباره امتحان کن', 'ar': 'لم يُسجَّل؛ حاول مرة أخرى', 'en': 'Could not log it; try again'},
    'nutrition.toChat': {
      'fa': 'این غذا را نشناختم؛ در گفتگو اندازه‌اش را می‌پرسم',
      'ar': 'لم أتعرّف على هذا الطعام؛ أسألك عن كميته في الحوار',
      'en': 'I did not recognise that food; I will ask its size in chat',
    },
    'nutrition.needs': {
      'fa': 'برای حساب دقیق‌تر چند پاسخ کوتاه از تو لازم دارم؛ در گفتگو می‌پرسم.',
      'ar': 'أحتاج منك بضع إجابات قصيرة لحساب أدق؛ أسألك في الحوار.',
      'en': 'I need a few short answers from you for a more exact account; I will ask in chat.',
    },
    'nutrition.needsBtn': {'fa': 'ادامه در گفتگو', 'ar': 'تابع في الحوار', 'en': 'Continue in chat'},
    'nutrition.allergyFirst': {
      'fa': 'قبل از پیشنهاد غذا باید حساسیت‌های غذایی‌ات را بدانم؛ در گفتگو می‌پرسم.',
      'ar': 'قبل اقتراح الطعام أحتاج أن أعرف حساسيتك الغذائية؛ أسألك في الحوار.',
      'en': 'Before suggesting food I need to know your food allergies; I will ask in chat.',
    },
    'nutrition.noOptions': {
      'fa': 'برای این مقدار پیشنهادی ندارم.',
      'ar': 'لا اقتراح لدي لهذه الكمية.',
      'en': 'I have no idea for this amount.',
    },
    'nutrition.error': {
      'fa': 'الان نتوانستم حساب امروز را بخوانم. چند لحظهٔ دیگر دوباره باز کن.',
      'ar': 'لم أستطع قراءة حساب اليوم الآن. افتح الصفحة بعد لحظات.',
      'en': 'I could not read today\'s account just now. Open the page again in a moment.',
    },
    'nutrition.seed.log': {'fa': 'می‌خواهم وعده‌ام را ثبت کنم.', 'ar': 'أريد تسجيل وجبتي.', 'en': 'I want to log my meal.'},
    'nutrition.seed.food': {
      'fa': 'می‌خواهم این را ثبت کنم: {food}. اندازه‌اش را از من بپرس.',
      'ar': 'أريد تسجيل هذا: {food}. اسألني عن كميته.',
      'en': 'I want to log this: {food}. Ask me its size.',
    },
    'nutrition.seed.needs': {
      'fa': 'برای حساب امروزم چه چیزهایی را باید به تو بگویم؟',
      'ar': 'ما الذي عليّ أن أخبرك به لحساب يومي؟',
      'en': 'What do I need to tell you for my daily account?',
    },
    'nutrition.weight.title': {'fa': 'وزن این هفته‌ات چقدر است؟', 'ar': 'كم وزنك هذا الأسبوع؟', 'en': 'What is your weight this week?'},
    'nutrition.weight.hint': {'fa': 'مثلاً ۷۲٫۵', 'ar': 'مثلًا 72.5', 'en': 'e.g. 72.5'},
    'nutrition.weight.unit': {'fa': 'کیلوگرم', 'ar': 'كغ', 'en': 'kg'},
    'nutrition.weight.save': {'fa': 'ثبت', 'ar': 'تسجيل', 'en': 'Save'},
    'nutrition.weight.saved': {'fa': 'وزنت ثبت شد', 'ar': 'تم تسجيل وزنك', 'en': 'Your weight is saved'},
    'nutrition.weight.bad': {'fa': 'یک عدد معتبر بنویس', 'ar': 'اكتب رقمًا صحيحًا', 'en': 'Write a valid number'},
    // FE-L2 exercise page «حرکت امروز» + progress chart (design boards Exercise / Progress; R-133 am.10)
    'exercise.title': {'fa': 'ورزش', 'ar': 'الرياضة', 'en': 'Exercise'},
    'exercise.goal': {'fa': 'هدف امروز', 'ar': 'هدف اليوم', 'en': 'Today\'s goal'},
    'exercise.left': {'fa': '{n} کیلوکالری مانده', 'ar': 'متبقٍ {n} سعرة', 'en': '{n} kcal left'},
    'exercise.reached': {'fa': 'هدف امروزت انجام شد. آفرین', 'ar': 'أنجزت هدف اليوم. أحسنت', 'en': 'Today\'s goal is done. Well done'},
    'exercise.progress.sentence': {
      'fa': 'از {total} کیلوکالری، {p} درصد را انجام داده‌ای. هر حرکتی حساب است، حتی پیاده‌روی.',
      'ar': 'من أصل {total} سعرة أنجزت {p} بالمئة. كل حركة تُحسب، حتى المشي.',
      'en': 'Of {total} kcal you have done {p} percent. Every move counts, even a walk.',
    },
    'exercise.options.title': {'fa': 'چه حرکتی برای {n} کیلوکالری؟', 'ar': 'أي حركة لـ {n} سعرة؟', 'en': 'Which move for {n} kcal?'},
    'exercise.options.plain': {'fa': 'حرکت‌های پیشنهادی', 'ar': 'حركات مقترحة', 'en': 'Suggested moves'},
    'exercise.minutes': {'fa': '{n} دقیقه', 'ar': '{n} دقيقة', 'en': '{n} min'},
    'exercise.options.note': {
      'fa': 'عددها تقریبی‌اند؛ هر کدام را بزنی، شروع می‌کنی و بعد «انجام دادم» را می‌زنی.',
      'ar': 'الأرقام تقريبية؛ اضغط أيًّا منها وابدأ، ثم اضغط «أنجزت».',
      'en': 'Numbers are approximate; tap one, start it, then tap "Done".',
    },
    'exercise.gentle.title': {'fa': 'پیشنهاد ملایم امروز', 'ar': 'اقتراح لطيف لليوم', 'en': 'A gentle idea for today'},
    'exercise.done': {'fa': 'انجام دادم', 'ar': 'أنجزت', 'en': 'Done'},
    'exercise.notNow': {'fa': 'فعلاً نه', 'ar': 'ليس الآن', 'en': 'Not now'},
    'exercise.logged': {'fa': 'ثبت شد. آفرین', 'ar': 'تم التسجيل. أحسنت', 'en': 'Logged. Well done'},
    'exercise.notLogged': {'fa': 'ثبت نشد؛ دوباره امتحان کن', 'ar': 'لم يُسجَّل؛ حاول مرة أخرى', 'en': 'Could not log it; try again'},
    'exercise.energy.title': {'fa': 'قبل از ورزش انرژی‌ات چقدر است؟', 'ar': 'كم طاقتك قبل الرياضة؟', 'en': 'How is your energy before exercise?'},
    'exercise.energy.saved': {'fa': 'انرژی‌ات ثبت شد', 'ar': 'تم تسجيل طاقتك', 'en': 'Your energy is saved'},
    'exercise.pro': {'fa': 'باشگاه و برنامهٔ حرفه‌ای', 'ar': 'النادي والبرنامج الاحترافي', 'en': 'Gym and professional programme'},
    'exercise.physio': {'fa': 'برنامهٔ فیزیوتراپی', 'ar': 'برنامج العلاج الطبيعي', 'en': 'Physiotherapy programme'},
    'exercise.soon': {'fa': 'به‌زودی', 'ar': 'قريبًا', 'en': 'Soon'},
    'exercise.daily.title': {'fa': 'تمرینات روزانه', 'ar': 'التمارين اليومية', 'en': 'Daily exercise'},
    'exercise.proBox.title': {'fa': 'تمرینات حرفه‌ای', 'ar': 'التمارين الاحترافية', 'en': 'Professional training'},
    'exercise.proBox.hint': {'fa': 'برنامهٔ خودت را بساز', 'ar': 'ابنِ برنامجك', 'en': 'Build your own programme'},
    'nutrition.seed.program': {
      'fa': 'می‌خواهم یک برنامهٔ غذایی برایم آماده کنی.',
      'ar': 'أريد برنامجًا غذائيًا تجهّزه لي.',
      'en': 'I want you to prepare a nutrition programme for me.',
    },
    'exercise.daily.talk': {'fa': 'صحبت با صدی دربارهٔ تمرین امروز', 'ar': 'تحدّث مع صدي عن تمرين اليوم', 'en': 'Talk to Sedi about the exercise of today'},
    'exercise.seed.daily': {
      'fa': 'می‌خواهم دربارهٔ تمرین امروزم با تو صحبت کنم.',
      'ar': 'أريد أن أتحدّث معك عن تمريني اليوم.',
      'en': 'I want to talk to you about my exercise today.',
    },
    'exercise.proBox.talk': {'fa': 'صحبت با صدی', 'ar': 'تحدّث مع صدي', 'en': 'Talk to Sedi'},
    'exercise.seed.pro': {
      'fa': 'می‌خواهم یک برنامهٔ ورزشی برایم آماده کنی.',
      'ar': 'أريد برنامجًا رياضيًا تجهّزه لي.',
      'en': 'I want you to prepare an exercise programme for me.',
    },
    // R-150: the profile mosaic - one tile per section (title + one live line).
    'profile.tile.plan': {'fa': 'اشتراک من', 'ar': 'اشتراكي', 'en': 'My plan'},
    'profile.tile.plan.sub': {'fa': 'پلن‌ها و مصرف امروز', 'ar': 'الخطط واستهلاك اليوم', 'en': 'Plans and today\'s use'},
    'profile.tile.summary.sub': {'fa': 'تصویر کلی از تو', 'ar': 'صورة عامة عنك', 'en': 'The big picture of you'},
    'profile.tile.memory.sub': {'fa': 'آنچه صدی به یاد دارد', 'ar': 'ما يتذكره صدي', 'en': 'What Sedi remembers'},
    'profile.tile.places.sub': {'fa': 'برای مراقبت‌های اورژانسی', 'ar': 'للرعاية الطارئة', 'en': 'For emergency care'},
    'profile.tile.privacy': {'fa': 'حافظه و حریم خصوصی', 'ar': 'الذاكرة والخصوصية', 'en': 'Memory and privacy'},
    'profile.tile.privacy.sub': {'fa': 'کنترل حافظهٔ صدی', 'ar': 'التحكم بذاكرة صدي', 'en': 'Control Sedi\'s memory'},
    // R-161: the Fitness box (nutrition programmes + exercise training live inside it).
    'fitness.title': {'fa': 'تناسب اندام', 'ar': 'اللياقة البدنية', 'en': 'Fitness'},
    // R-162: the Fitness page = ONE «talk to Sedi» box + the programmes built with her.
    'fitness.talk.title': {'fa': 'صحبت با صدی', 'ar': 'تحدّث مع صدي', 'en': 'Talk to Sedi'},
    'fitness.talk.hint': {
      'fa': 'می‌توانی برنامهٔ غذایی مستقل، تمرینات ورزشی روزانهٔ سبک یا حرفه‌ای، و حتی هر دو را در یک برنامه داشته باشی؛ پیگیری و اجرای برنامه را صدی برایت انجام می‌دهد.',
      'ar': 'يمكنك الحصول على برنامج غذائي مستقل، أو تمارين رياضية يومية خفيفة أو احترافية، وحتى دمجهما معًا في برنامج واحد؛ ويتولى صدي المتابعة وتنفيذ البرنامج عنك.',
      'en': 'You can have an independent nutrition programme, light or professional daily exercise, or both merged into one programme; Sedi follows it up and runs the execution for you.',
    },
    'fitness.seed': {
      'fa': 'می‌خواهم یک برنامهٔ تناسب اندام برایم آماده کنی.',
      'ar': 'أريد برنامجًا للياقة البدنية تجهّزه لي.',
      'en': 'I want you to prepare a fitness programme for me.',
    },
    'fitness.list.title': {'fa': 'برنامه‌های من', 'ar': 'برامجي', 'en': 'My programmes'},
    'fitness.list.empty': {'fa': 'هنوز برنامه‌ای نساخته‌ای؛ با دکمهٔ بالا شروع کن.', 'ar': 'لم تُنشئ برنامجًا بعد؛ ابدأ بالزر أعلاه.', 'en': 'You have no programme yet; start with the button above.'},
    'fitness.tile.merged': {'fa': 'تمرین و تغذیه', 'ar': 'تمارين وتغذية', 'en': 'Training and nutrition'},
    'fitness.tile.nutrition': {'fa': 'برنامهٔ غذایی', 'ar': 'برنامج غذائي', 'en': 'Nutrition'},
    'fitness.tile.exercise': {'fa': 'تمرین', 'ar': 'تمرين', 'en': 'Training'},
    'programme.how.title': {'fa': 'نحوهٔ اجرا', 'ar': 'طريقة التنفيذ', 'en': 'How to do it'},
    'programme.alt.title': {'fa': 'جانشین‌ها', 'ar': 'البدائل', 'en': 'Substitutes'},
    // R-149: programme cards (name, how to run it, talk, feedback, own chart, export).
    'exercise.start.title': {'fa': 'تمریناتت را شروع کن', 'ar': 'ابدأ تمارينك', 'en': 'Start your exercises'},
    'exercise.start.hint': {'fa': 'با صدی گفتگو کن تا برنامه‌ای که می‌خواهی را با هم بچینید.', 'ar': 'تحدّث مع صدي لنرتّب معًا البرنامج الذي تريده.', 'en': 'Talk to Sedi and put together the programme you want, step by step.'},
    'exercise.list.title': {'fa': 'تمرینات من', 'ar': 'تماريني', 'en': 'My exercises'},
    'exercise.list.empty': {'fa': 'هنوز برنامه‌ای نچیده‌ای؛ با دکمهٔ بالا شروع کن.', 'ar': 'لم ترتّب برنامجًا بعد؛ ابدأ بالزر أعلاه.', 'en': 'You have no programme yet; start with the button above.'},
    'exercise.list.error': {'fa': 'برنامه‌ها بارگذاری نشد؛ کمی بعد دوباره امتحان کن.', 'ar': 'تعذّر تحميل البرامج؛ حاول بعد قليل.', 'en': 'The programmes did not load; try again in a moment.'},
    'programme.days.title': {'fa': 'روزهای هفته', 'ar': 'أيام الأسبوع', 'en': 'Days of the week'},
    'programme.day.1': {'fa': 'د', 'ar': 'إث', 'en': 'Mon'},
    'programme.day.2': {'fa': 'س', 'ar': 'ثل', 'en': 'Tue'},
    'programme.day.3': {'fa': 'چ', 'ar': 'أر', 'en': 'Wed'},
    'programme.day.4': {'fa': 'پ', 'ar': 'خم', 'en': 'Thu'},
    'programme.day.5': {'fa': 'ج', 'ar': 'جم', 'en': 'Fri'},
    'programme.day.6': {'fa': 'ش', 'ar': 'سب', 'en': 'Sat'},
    'programme.day.7': {'fa': 'ی', 'ar': 'أح', 'en': 'Sun'},
    'programme.log.title': {'fa': 'این هفته چه شد؟', 'ar': 'ماذا حدث هذا الأسبوع؟', 'en': 'How did this week go?'},
    'programme.log.empty': {'fa': 'هنوز روزی برای این حرکت نگذشته است.', 'ar': 'لم يمرّ يوم لهذه الحركة بعد.', 'en': 'No day has passed for this move yet.'},
    'programme.log.done': {'fa': 'انجام شد', 'ar': 'تمّ', 'en': 'Done'},
    'programme.log.missed': {'fa': 'ثبت نشد', 'ar': 'لم يُسجَّل', 'en': 'Not recorded'},
    'programme.log.today': {'fa': 'امروز', 'ar': 'اليوم', 'en': 'Today'},
    'programme.notdone': {'fa': 'انجام نشد', 'ar': 'لم يتم', 'en': 'Not done'},
    'programme.notdone.title': {'fa': 'چرا امروز انجام نشد؟', 'ar': 'لماذا لم يتم اليوم؟', 'en': 'Why was it not done today?'},
    'programme.today.done': {'fa': 'امروز انجام شد', 'ar': 'تمّ اليوم', 'en': 'Done today'},
    'programme.today.skipped': {'fa': 'امروز انجام نشد', 'ar': 'لم يتم اليوم', 'en': 'Not done today'},
    'programme.skipopt.no_time': {'fa': 'وقت نداشتم', 'ar': 'لم يكن لدي وقت', 'en': 'I had no time'},
    'programme.skipopt.tired': {'fa': 'خسته بودم', 'ar': 'كنت متعبًا', 'en': 'I was tired'},
    'programme.skipopt.pain': {'fa': 'درد داشتم', 'ar': 'شعرت بألم', 'en': 'I felt pain'},
    'programme.skipopt.too_hard': {'fa': 'حرکت سخت بود', 'ar': 'كانت الحركة صعبة', 'en': 'The move was too hard'},
    'programme.skipopt.other': {'fa': 'دلیل دیگری داشتم', 'ar': 'لسبب آخر', 'en': 'Another reason'},
    'programme.skipreason.no_time': {'fa': 'وقت نداشتی', 'ar': 'لم يكن لديك وقت', 'en': 'no time'},
    'programme.skipreason.tired': {'fa': 'خسته بودی', 'ar': 'كنت متعبًا', 'en': 'tired'},
    'programme.skipreason.pain': {'fa': 'درد داشتی', 'ar': 'شعرت بألم', 'en': 'pain'},
    'programme.skipreason.too_hard': {'fa': 'حرکت سخت بود', 'ar': 'كانت الحركة صعبة', 'en': 'too hard'},
    'programme.skipreason.other': {'fa': 'دلیل دیگر', 'ar': 'سبب آخر', 'en': 'other reason'},
    'programme.nutrition.title': {'fa': 'تغذیهٔ این تمرین', 'ar': 'تغذية هذا التمرين', 'en': 'Nutrition for this training'},
    'programme.nutrition.before': {'fa': 'پیش از تمرین', 'ar': 'قبل التمرين', 'en': 'Before the session'},
    'programme.nutrition.after': {'fa': 'بعد از تمرین', 'ar': 'بعد التمرين', 'en': 'After the session'},
    'programme.nutrition.kcal': {'fa': '≈ {n} کالری', 'ar': '≈ {n} سعرة', 'en': '≈ {n} kcal'},
    'programme.nutrition.talk': {'fa': 'صحبت دربارهٔ تغذیه با صدی', 'ar': 'تحدّث مع صدي عن التغذية', 'en': 'Talk to Sedi about nutrition'},
    'programme.nutrition.seed': {'fa': 'می‌خواهم دربارهٔ تغذیهٔ برنامهٔ «{title}» با تو صحبت کنم.', 'ar': 'أريد أن أتحدّث معك عن تغذية برنامج «{title}».', 'en': 'I want to talk to you about the nutrition of my programme «{title}».'},
    'programme.items.title': {'fa': 'برنامه و چگونگی اجرا', 'ar': 'البرنامج وطريقة التنفيذ', 'en': 'The programme and how to run it'},
    'programme.week': {'fa': 'این هفته {n}٪', 'ar': 'هذا الأسبوع {n}٪', 'en': 'This week {n}%'},
    'programme.month': {'fa': 'این ماه {n}٪', 'ar': 'هذا الشهر {n}٪', 'en': 'This month {n}%'},
    'programme.kcal': {'fa': '≈ {n} کالری', 'ar': '≈ {n} سعرة', 'en': '≈ {n} kcal'},
    'programme.paused': {'fa': 'متوقف', 'ar': 'متوقف', 'en': 'Paused'},
    'programme.done': {'fa': 'انجام شد', 'ar': 'تمّ', 'en': 'Done'},
    'programme.done.saved': {'fa': 'ثبت شد.', 'ar': 'تم التسجيل.', 'en': 'Saved.'},
    'programme.done.failed': {'fa': 'ثبت نشد؛ کمی بعد دوباره امتحان کن.', 'ar': 'لم يُسجَّل؛ حاول بعد قليل.', 'en': 'Not saved; try again in a moment.'},
    'programme.feedback.title': {'fa': 'این برنامه برای تو چطور بود؟', 'ar': 'كيف كان هذا البرنامج لك؟', 'en': 'How was this programme for you?'},
    'programme.rating.easy': {'fa': 'آسان بود', 'ar': 'كان سهلًا', 'en': 'Easy'},
    'programme.rating.ok': {'fa': 'مناسب بود', 'ar': 'كان مناسبًا', 'en': 'Just right'},
    'programme.rating.hard': {'fa': 'سخت بود', 'ar': 'كان صعبًا', 'en': 'Hard'},
    'programme.rating.unsuitable': {'fa': 'مناسب من نیست', 'ar': 'لا يناسبني', 'en': 'Not for me'},
    'programme.rating.pain': {'fa': 'درد داشتم', 'ar': 'شعرت بألم', 'en': 'It hurt'},
    'programme.talk': {'fa': 'صحبت با صدی دربارهٔ این برنامه', 'ar': 'تحدّث مع صدي عن هذا البرنامج', 'en': 'Talk to Sedi about this programme'},
    'programme.seed': {
      'fa': 'می‌خواهم دربارهٔ برنامهٔ «{title}» با تو صحبت کنم.',
      'ar': 'أريد أن أتحدّث معك عن برنامج «{title}».',
      'en': 'I want to talk to you about my programme «{title}».',
    },
    'programme.chart': {'fa': 'نمودار پیشرفت این برنامه', 'ar': 'مخطط تقدّم هذا البرنامج', 'en': 'Progress chart of this programme'},
    'programme.chart.title': {'fa': 'پیشرفت برنامه', 'ar': 'تقدّم البرنامج', 'en': 'Programme progress'},
    'programme.chart.sessions': {'fa': '{done} از {planned} جلسه انجام شد', 'ar': 'أُنجزت {done} من {planned} جلسات', 'en': '{done} of {planned} sessions done'},
    'programme.chart.empty': {'fa': 'هنوز چیزی ثبت نشده؛ با اولین انجام، نمودار شروع می‌شود.', 'ar': 'لم يُسجَّل شيء بعد؛ مع أول تنفيذ يبدأ المخطط.', 'en': 'Nothing recorded yet; the chart starts with the first one you do.'},
    'programme.chart.done': {'fa': 'انجام‌شده', 'ar': 'المُنجَز', 'en': 'Done'},
    'programme.chart.planned': {'fa': 'برنامه‌ریزی‌شده', 'ar': 'المخطَّط', 'en': 'Planned'},
    'programme.export': {'fa': 'خروجی PDF', 'ar': 'تصدير PDF', 'en': 'PDF export'},
    'programme.export.preparing': {'fa': 'در حال آماده‌کردن فایل PDF هستم.', 'ar': 'أُجهّز ملف PDF الآن.', 'en': 'I am preparing the PDF file.'},
    'programme.export.empty': {'fa': 'هنوز چیزی برای این فایل ثبت نشده است؛ بعد از چند روز دوباره امتحان کن.', 'ar': 'لم يُسجَّل بعد ما يكفي لهذا الملف؛ جرّب مرة أخرى بعد أيام.', 'en': 'Nothing is recorded for this file yet; try again after a few days.'},
    'programme.export.failed': {'fa': 'الان نتوانستم فایل PDF را بسازم. چند لحظهٔ دیگر دوباره امتحان کن.', 'ar': 'لم أستطع إنشاء ملف PDF الآن. جرّب مرة أخرى بعد لحظات.', 'en': 'I could not make the PDF file just now. Try again in a moment.'},
    'programme.today.title': {
      'fa': 'برنامهٔ امروز',
      'ar': 'برنامج اليوم',
      'en': 'The programme for today',
    },
    'programme.today.none': {
      'fa': 'امروز در این برنامه نوبتی نداری؛ استراحت هم بخشی از برنامه است.',
      'ar': 'لا توجد حصة لك اليوم في هذا البرنامج؛ الراحة جزء من البرنامج.',
      'en': 'Nothing is planned for you today in this programme; rest is part of the plan too.',
    },
    'programme.past.title': {
      'fa': 'روزهای گذشته',
      'ar': 'الأيام الماضية',
      'en': 'Past days',
    },
    'programme.past.done': {
      'fa': 'انجام شد',
      'ar': 'أُنجز',
      'en': 'Done',
    },
    'programme.past.notdone': {
      'fa': 'انجام نشد',
      'ar': 'لم يُنجز',
      'en': 'Not done',
    },
    'programme.menu.rename': {
      'fa': 'تغییر نام',
      'ar': 'تغيير الاسم',
      'en': 'Rename',
    },
    'programme.menu.delete': {
      'fa': 'حذف برنامه',
      'ar': 'حذف البرنامج',
      'en': 'Delete programme',
    },
    'programme.menu.edit': {
      'fa': 'ویرایش با صدی',
      'ar': 'تعديل مع صدي',
      'en': 'Edit with Sedi',
    },
    'programme.menu.tooltip': {
      'fa': 'گزینه‌های برنامه',
      'ar': 'خيارات البرنامج',
      'en': 'Programme options',
    },
    'programme.rename.title': {
      'fa': 'نام تازهٔ برنامه',
      'ar': 'الاسم الجديد للبرنامج',
      'en': 'New name of the programme',
    },
    'programme.rename.save': {
      'fa': 'ذخیره',
      'ar': 'حفظ',
      'en': 'Save',
    },
    'programme.rename.cancel': {
      'fa': 'انصراف',
      'ar': 'إلغاء',
      'en': 'Cancel',
    },
    'programme.rename.failed': {
      'fa': 'نام برنامه تغییر نکرد؛ یک نام دیگر امتحان کن.',
      'ar': 'لم يتغيّر اسم البرنامج؛ جرّب اسمًا آخر.',
      'en': 'The name was not changed; try another name.',
    },
    'programme.delete.title': {
      'fa': 'این برنامه حذف شود؟',
      'ar': 'هل نحذف هذا البرنامج؟',
      'en': 'Delete this programme?',
    },
    'programme.delete.body': {
      'fa': 'برنامه از فهرست برداشته می‌شود و یادآورهایش متوقف می‌شود؛ سابقه‌اش در حافظهٔ صدی می‌ماند و می‌توانی از صدی بخواهی برش گرداند.',
      'ar': 'يُزال البرنامج من القائمة وتتوقف تذكيراته؛ ويبقى سجله في ذاكرة صدي ويمكنك أن تطلب منها إعادته.',
      'en': 'The programme leaves your list and its reminders stop; its history stays in Sedi memory and you can ask her to bring it back.',
    },
    'programme.delete.confirm': {
      'fa': 'حذف کن',
      'ar': 'احذف',
      'en': 'Delete',
    },
    'programme.delete.done': {
      'fa': 'برنامه حذف شد.',
      'ar': 'تم حذف البرنامج.',
      'en': 'The programme was deleted.',
    },
    'programme.delete.failed': {
      'fa': 'حذف انجام نشد؛ دوباره امتحان کن.',
      'ar': 'لم يتم الحذف؛ حاول مرة أخرى.',
      'en': 'It could not be deleted; try again.',
    },
    'programme.edit.seed': {
      'fa': 'می‌خواهم برنامهٔ «{title}» را اصلاح کنیم.',
      'ar': 'أريد أن نعدّل برنامج «{title}».',
      'en': 'I want us to change my programme «{title}».',
    },
    'exercise.progress': {'fa': 'پیشرفت و نمودار تغییرات', 'ar': 'التقدّم ومخطط التغيّر', 'en': 'Progress and change chart'},
    'exercise.error': {
      'fa': 'الان نتوانستم حرکت امروز را بخوانم. چند لحظهٔ دیگر دوباره باز کن.',
      'ar': 'لم أستطع قراءة حركة اليوم الآن. افتح الصفحة بعد لحظات.',
      'en': 'I could not read today\'s movement just now. Open the page again in a moment.',
    },
    'exercise.needsBtn': {'fa': 'ادامه در گفتگو', 'ar': 'تابع في الحوار', 'en': 'Continue in chat'},
    'exercise.seed.needs': {
      'fa': 'برای هدف ورزشی امروزم چه چیزهایی را باید به تو بگویم؟',
      'ar': 'ما الذي عليّ أن أخبرك به لهدفي الرياضي اليوم؟',
      'en': 'What do I need to tell you for today\'s exercise goal?',
    },
    'exercise.seed.done': {'fa': 'امروز ورزش کردم.', 'ar': 'تمرّنت اليوم.', 'en': 'I exercised today.'},
    'progress.title': {'fa': 'پیشرفت', 'ar': 'التقدّم', 'en': 'Progress'},
    'progress.range': {'fa': '{n} روز', 'ar': '{n} يومًا', 'en': '{n} days'},
    'progress.chart.title': {'fa': 'انرژی فعالیت و وزن', 'ar': 'طاقة النشاط والوزن', 'en': 'Activity energy and weight'},
    'progress.step.day': {'fa': 'هر ستون = یک روز', 'ar': 'كل عمود = يوم', 'en': 'Each bar = one day'},
    'progress.step.week': {'fa': 'هر ستون = یک هفته', 'ar': 'كل عمود = أسبوع', 'en': 'Each bar = one week'},
    'progress.legend.burn': {'fa': 'کیلوکالری فعالیت', 'ar': 'سعرات النشاط', 'en': 'Activity kcal'},
    'progress.legend.weight': {'fa': 'وزن', 'ar': 'الوزن', 'en': 'Weight'},
    'progress.stat.weight': {'fa': 'تغییر وزن', 'ar': 'تغيّر الوزن', 'en': 'Weight change'},
    'progress.stat.kg': {'fa': '{n} کیلو', 'ar': '{n} كغ', 'en': '{n} kg'},
    'progress.stat.avg': {'fa': 'میانگین انرژی فعالیت', 'ar': 'متوسط طاقة النشاط', 'en': 'Average activity energy'},
    'progress.stat.perDay': {'fa': '{n} در روز', 'ar': '{n} في اليوم', 'en': '{n} a day'},
    'progress.stat.mood': {'fa': 'انرژی روحی', 'ar': 'الطاقة النفسية', 'en': 'Mood energy'},
    'progress.stat.of5': {'fa': '{n} از ۵', 'ar': '{n} من 5', 'en': '{n} of 5'},
    'progress.stat.none': {'fa': '—', 'ar': '—', 'en': '—'},
    'progress.see.title': {'fa': 'صدی چه می‌بیند', 'ar': 'ماذا ترى صدي', 'en': 'What Sedi sees'},
    'progress.see.down': {
      'fa': 'در این بازه وزنت آرام پایین آمده و حرکتت ادامه دارد؛ همین روند را نگه دار.',
      'ar': 'في هذه الفترة نزل وزنك بهدوء وحركتك مستمرة؛ حافظ على هذا الاتجاه.',
      'en': 'In this period your weight came down gently and you kept moving; keep this pace.',
    },
    'progress.see.moving': {
      'fa': 'در این بازه {n} روز حرکت داشته‌ای؛ هر هفته کمی بیشتر، بهترین راه است.',
      'ar': 'تحرّكت في هذه الفترة {n} يومًا؛ زيادة قليلة كل أسبوع هي أفضل طريق.',
      'en': 'You moved on {n} days in this period; a little more each week is the best way.',
    },
    'progress.see.empty': {
      'fa': 'هنوز چیزی ثبت نشده؛ از امروز شروع کن، هر حرکت کوچک هم حساب است.',
      'ar': 'لم يُسجَّل شيء بعد؛ ابدأ من اليوم، فكل حركة صغيرة تُحسب.',
      'en': 'Nothing is logged yet; start today, every small move counts.',
    },
    'progress.footer': {
      'fa': 'نمودار فقط از چیزهایی ساخته می‌شود که خودت ثبت کرده‌ای.',
      'ar': 'يُبنى المخطط مما سجّلته أنت فقط.',
      'en': 'The chart is built only from what you logged yourself.',
    },
    'progress.error': {
      'fa': 'الان نتوانستم نمودار را بخوانم. چند لحظهٔ دیگر دوباره باز کن.',
      'ar': 'لم أستطع قراءة المخطط الآن. افتح الصفحة بعد لحظات.',
      'en': 'I could not read the chart just now. Open the page again in a moment.',
    },
  };
}
