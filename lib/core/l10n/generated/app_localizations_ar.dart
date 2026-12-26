// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Arabic (`ar`).
class AppLocalizationsAr extends AppLocalizations {
  AppLocalizationsAr([String locale = 'ar']) : super(locale);

  @override
  String get appTitle => 'منبه الفجر';

  @override
  String get commonRetry => 'إعادة المحاولة';

  @override
  String get commonCancel => 'إلغاء';

  @override
  String get commonSave => 'حفظ';

  @override
  String get commonContinue => 'متابعة';

  @override
  String get commonBack => 'رجوع';

  @override
  String get commonSkip => 'تخطي الآن';

  @override
  String get commonDone => 'تم';

  @override
  String get commonErrorGeneric => 'حدث خطأ غير متوقع. يرجى المحاولة مرة أخرى.';

  @override
  String get navSettings => 'الإعدادات';

  @override
  String get navChallenge => 'تحدي إثبات الفعل';

  @override
  String get navAlarm => 'منبه الفجر';

  @override
  String get navOnboarding => 'الإعداد الأولي';

  @override
  String get scheduleSunriseLabel => 'الشروق';

  @override
  String get schedule30DayTitle => 'جدول الـ 30 يوماً القادمة';

  @override
  String get scheduleRecalculateButton => 'إعادة حساب جدول 30 يوماً';

  @override
  String get scheduleEmptyState =>
      'لا يوجد جدول مواقيت محفوظ. اضغط لإعادة الحساب أوفلاين لـ 30 يوماً.';

  @override
  String get settingsTitle => 'الإعدادات';

  @override
  String get settingsKpisTitle => 'مؤشرات الأداء وسلسلة الالتزام';

  @override
  String get settingsCurrentStreak => 'السلسلة الحالية';

  @override
  String get settingsLongestStreak => 'أطول سلسلة';

  @override
  String settingsStreakDays(int count) {
    return '$count يوم';
  }

  @override
  String get settingsStreakFrozenBadge => 'السلسلة مجمدة (إجازة)';

  @override
  String get otherPrayersStatsTitle => 'بقية الصلوات';

  @override
  String get otherPrayersStatsEmpty =>
      'لا توجد نتائج لبقية الصلوات خلال آخر ٣٠ يومًا.';

  @override
  String get otherPrayersStatsError => 'تعذّر تحميل إحصاءات بقية الصلوات.';

  @override
  String otherPrayersStatsLine(String prayer, String completed, String total) {
    String _temp0 = intl.Intl.selectLogic(prayer, {
      'dhuhr': 'الظهر',
      'asr': 'العصر',
      'maghrib': 'المغرب',
      'isha': 'العشاء',
      'jumuah': 'الجمعة',
      'other': 'الصلاة',
    });
    return '$_temp0: تم $completed من $total';
  }

  @override
  String get settingsCompletionRate => 'نسبة الإتمام';

  @override
  String get settingsAvgTimeToWake => 'متوسط زمن الاستيقاظ';

  @override
  String settingsMinutesValue(String minutes) {
    return '$minutes د';
  }

  @override
  String get settingsLanguageTitle => 'اللغة';

  @override
  String get settingsLanguageArabic => 'العربية';

  @override
  String get settingsLanguageEnglish => 'English';

  @override
  String get settingsVacationTitle => 'وضع الإجازة';

  @override
  String get settingsVacationSubtitle =>
      'إيقاف جميع منبهات الصلاة مؤقتاً مع تجميد سلسلة الالتزام لعدد محدد من الأيام.';

  @override
  String get settingsVacationDurationLabel => 'المدة (بالأيام)';

  @override
  String get settingsVacationActivateButton => 'تفعيل وضع الإجازة';

  @override
  String settingsVacationActiveUntil(String date) {
    return 'مفعّل حتى $date';
  }

  @override
  String get settingsEmergencyQuotaTitle => 'رصيد تجاوز الطوارئ الشهري';

  @override
  String settingsEmergencyQuotaRemaining(int remaining, int total) {
    return 'المتبقي $remaining من $total هذا الشهر';
  }

  @override
  String get settingsDryRunTitle => 'منبه تجريبي (بعد 10 ثوانٍ)';

  @override
  String get settingsDryRunSubtitle =>
      'اختبر صوت المنبه وشاشة القفل والكاميرا دون التأثير على سلسلة الالتزام.';

  @override
  String get settingsDryRunButton => 'تجربة المنبه الآن (10 ثوانٍ)';

  @override
  String get settingsDryRunCancelButton => 'إلغاء المنبه التجريبي';

  @override
  String get settingsDryRunScheduled =>
      'تمت جدولة المنبه التجريبي ليرنّ بعد 10 ثوانٍ.';

  @override
  String get settingsDryRunCancelled => 'تم إلغاء المنبه التجريبي.';

  @override
  String get settingsLockWindowNotice =>
      'نافذة القفل قبل الفجر مفعّلة (T - 30m): تعديل منبه الفجر والرصيد والإجازة مقفل.';

  @override
  String get settingsErrorLockWindow =>
      'هذا الإجراء محظور خلال نافذة القفل قبل الفجر (30 دقيقة).';

  @override
  String get settingsErrorQuotaExceeded =>
      'تم استنفاد رصيد تجاوز الطوارئ الشهري.';

  @override
  String get settingsErrorValidation => 'يرجى إدخال قيمة صالحة.';

  @override
  String get alarmRingingTitle => 'منبه الفجر';

  @override
  String get alarmStatusIdle => 'المنبه مجدول';

  @override
  String get alarmStatusLockedPreFajr => 'نافذة القفل قبل الفجر مفعّلة';

  @override
  String get alarmStatusRingingInitial => 'حان وقت صلاة الفجر!';

  @override
  String get alarmStatusSnoozed => 'غفوة — 5 دقائق';

  @override
  String get alarmStatusRingingRelentless => 'رنين متواصل — استيقظ الآن!';

  @override
  String get alarmStatusChallengeActive => 'التحدي قيد التنفيذ';

  @override
  String get alarmStatusCompleted => 'تم إتمام التحدي';

  @override
  String get alarmStatusVacationFrozen => 'وضع الإجازة مفعّل';

  @override
  String get alarmSnoozeButton => 'غفوة (5 دقائق)';

  @override
  String get alarmStartChallengeButton => 'بدء تحدي إثبات الفعل';

  @override
  String get alarmEmergencyHoldButton =>
      'اضغط باستمرار 60 ثانية لتجاوز الطوارئ';

  @override
  String alarmEmergencyMutedHint(int seconds) {
    return 'تم كتم الصوت — استمر بالضغط ($seconds ث متبقية)';
  }

  @override
  String get alarmEmergencyReleasedError =>
      'تم رفع الإصبع مبكراً — أُعيد العداد وعاد الرنّ.';

  @override
  String get alarmEmergencyNoQuota => 'لا يوجد رصيد طوارئ متبقٍ هذا الشهر.';

  @override
  String get alarmDryRunBadge => 'منبه تجريبي';

  @override
  String alarmSnoozeCountdown(String time) {
    return 'الرنّ التالي خلال $time';
  }

  @override
  String get alarmRelentlessLoopHint => 'يرنّ كل دقيقة واحدة حتى إتمام التحدي';

  @override
  String alarmEmergencyRemainingCount(int count) {
    return 'رصيد الطوارئ المتبقي: $count';
  }

  @override
  String get challengeTitle => 'تحدي إثبات الفعل';

  @override
  String get challengePhotoInstruction =>
      'قف على سجادة الصلاة ووجّه الكاميرا نحو قدميك بزاوية (-15° إلى 25°) والتقط صورة حية.';

  @override
  String challengeTiltValid(String degrees) {
    return 'زاوية الوقوف صحيحة ($degrees°)';
  }

  @override
  String challengeTiltInvalid(String degrees) {
    return 'اضبط زاوية الهاتف بين -15° و 25° (الحالية: $degrees°)';
  }

  @override
  String get challengeCapturePhoto => 'التقاط صورة حية';

  @override
  String get challengeToggleTorch => 'تشغيل/إيقاف الفلاش';

  @override
  String get challengeVerifying => 'جارٍ التحقق...';

  @override
  String get challengeVerifiedSuccess =>
      'تم إتمام التحدي بنجاح! تم إيقاف المنبه.';

  @override
  String get challengeRejectedDefault =>
      'فشل التحقق. يرجى الوقوف على سجادة الصلاة والمحاولة مرة أخرى.';

  @override
  String get challengeOfflineFallbackNotice =>
      'تم التبديل للوضع الأوفلاين. أكمل التحدي البديل.';

  @override
  String get challengeBarcodeTitle => 'تحدي باركود الحمام';

  @override
  String get challengeBarcodeInstruction =>
      'انهض وامشِ إلى الحمام وامسح باركود المنتج المسجل مسبقاً.';

  @override
  String get challengeBarcodeMismatch =>
      'الباركود الممسوح لا يطابق المنتج المسجل.';

  @override
  String get challengeCameraUnavailable =>
      'الكاميرا غير متاحة. تم التبديل إلى تحدي الحساب واقفاً.';

  @override
  String get onboardingTitle => 'إعداد منبه الفجر';

  @override
  String onboardingStepOf(int current, int total) {
    return 'الخطوة $current من $total';
  }

  @override
  String get onboardingStep1Title => 'الموقع والمدينة';

  @override
  String get onboardingStep1Subtitle =>
      'اختر مدينتك أو أدخل الإحداثيات لحساب مواقيت صلاة الفجر دون إنترنت.';

  @override
  String get onboardingCityLabel => 'اسم المدينة';

  @override
  String get onboardingCityHint => 'مثال: القاهرة';

  @override
  String get onboardingLatitudeLabel => 'خط العرض';

  @override
  String get onboardingLongitudeLabel => 'خط الطول';

  @override
  String get onboardingPresetCitiesLabel => 'اختيار سريع للمدينة';

  @override
  String get onboardingCityCairo => 'القاهرة';

  @override
  String get onboardingCityMakkah => 'مكة المكرمة';

  @override
  String get onboardingCityMadinah => 'المدينة المنورة';

  @override
  String get onboardingCityRiyadh => 'الرياض';

  @override
  String get onboardingCityIstanbul => 'إسطنبول';

  @override
  String get onboardingCityLondon => 'لندن';

  @override
  String get onboardingLocationSaveButton => 'حفظ الموقع والمتابعة';

  @override
  String get onboardingLocationErrorInvalid =>
      'يرجى إدخال اسم مدينة وإحداثيات صحيحة.';

  @override
  String get onboardingStep2Title => 'بوابة الصلاحيات الإلزامية';

  @override
  String get onboardingStep2Subtitle =>
      'يحتاج منبه الفجر إلى هذه الصلاحيات للرنّ فوق شاشة القفل والتحقق من نهوضك.';

  @override
  String get onboardingPermFullScreenTitle => 'العرض فوق شاشة القفل';

  @override
  String get onboardingPermFullScreenDesc =>
      'يسمح بظهور تحدي المنبه مباشرة فوق شاشة القفل.';

  @override
  String get onboardingPermBatteryTitle => 'استثناء تحسين البطارية';

  @override
  String get onboardingPermBatteryDesc =>
      'يمنع النظام من إيقاف منبه الفجر قبل الفجر.';

  @override
  String get onboardingPermCameraTitle => 'صلاحية الكاميرا';

  @override
  String get onboardingPermCameraDesc =>
      'مطلوبة لتصوير سجادة الصلاة الحية ومسح الباركود.';

  @override
  String get onboardingPermAlarmTitle => 'المنبهات الدقيقة / AlarmKit';

  @override
  String get onboardingPermAlarmDesc =>
      'يجدول منبهات الفجر الدقيقة على أندرويد وiOS 26+.';

  @override
  String get onboardingPermGranted => 'ممنوحة';

  @override
  String get onboardingPermMissing => 'مطلوبة';

  @override
  String get onboardingPermRequestButton => 'منح الصلاحيات';

  @override
  String get onboardingPermRefreshButton => 'تحديث الحالة';

  @override
  String get onboardingPermGateBlocked =>
      'يجب منح جميع الصلاحيات الإلزامية قبل المتابعة.';

  @override
  String get onboardingStep3Title => 'الخصوصية ومفتاح Gemini';

  @override
  String get onboardingStep3Subtitle =>
      'يستخدم منبه الفجر مفتاح Google AI Studio الخاص بك (BYOK) دون خوادم أو حفظ للصور.';

  @override
  String get onboardingPrivacyNoticeTitle => 'إفصاح الخصوصية والطبقة المجانية';

  @override
  String get onboardingPrivacyNoticeBody =>
      'تُعالج صور التحدي في الذاكرة المؤقتة (RAM) فقط وتُحذف فوراً (< 500ms) دون حفظها في المعرض أو القرص. ومع ذلك، قد تستخدم الطبقة المجانية (Free Tier) من Gemini API المدخلات والمخرجات لتحسين منتجات Google وقد يراجعها مراجعون بشريون. يمكنك تفعيل الفوترة في حساب Google AI Studio لتعطيل ذلك.';

  @override
  String get onboardingPrivacyConsentCheckbox =>
      'أفهم شروط الطبقة المجانية من Google وأوافق صراحةً على إرسال صور التحدي الحية إلى Gemini باستخدام مفتاحي الخاص.';

  @override
  String get onboardingApiKeyLabel => 'مفتاح Gemini API';

  @override
  String get onboardingApiKeyHint => 'الصق مفتاح Google AI Studio الخاص بك';

  @override
  String get onboardingTestKeyButton => 'اختبار وحفظ المفتاح';

  @override
  String get onboardingTestingKey => 'جارٍ اختبار المفتاح...';

  @override
  String get onboardingKeyValidated => 'تم التحقق من المفتاح وحفظه بأمان.';

  @override
  String get onboardingConsentRequiredError =>
      'يجب الموافقة على إفصاح الخصوصية قبل حفظ مفتاح API.';

  @override
  String get onboardingApiKeyInvalidError =>
      'فشل التحقق من المفتاح. تأكد من المفتاح والاتصال.';

  @override
  String get onboardingStep4Title => 'تحدي باركود الحمام (البديل الأوفلاين)';

  @override
  String get onboardingStep4Subtitle =>
      'سجّل باركود منتج في الحمام (مثل معجون الأسنان) كبديل أوفلاين لإثبات النهوض.';

  @override
  String get onboardingBarcodeLabel => 'قيمة الباركود';

  @override
  String get onboardingBarcodeHint => 'امسح أو أدخل باركود المنتج';

  @override
  String get onboardingScanBarcodeButton => 'مسح الباركود بالكاميرا';

  @override
  String get onboardingScanBarcodeHint =>
      'وجّه الكاميرا نحو باركود منتج في الحمام (مثل معجون الأسنان)';

  @override
  String get onboardingStopScanButton => 'إغلاق الكاميرا';

  @override
  String get onboardingOrEnterManually => 'أو أدخل الباركود يدوياً';

  @override
  String onboardingBarcodeScannedBadge(String code) {
    return 'تم مسح الباركود: $code';
  }

  @override
  String get onboardingScannerUnavailable =>
      'ماسح الكاميرا غير متاح هنا. يمكنك كتابة الرمز بالأسفل.';

  @override
  String get onboardingToggleFlashTooltip => 'تشغيل أو إيقاف الفلاش';

  @override
  String get onboardingRegisterBarcodeButton => 'حفظ الباركود والإنهاء';

  @override
  String get onboardingSkipBarcodeButton => 'تخطي الآن والإنهاء';

  @override
  String get onboardingCompletedMessage =>
      'اكتمل الإعداد! أنت جاهز لصلاة الفجر.';

  @override
  String get onboardingIncompleteError =>
      'يرجى إكمال جميع خطوات الإعداد المطلوبة أولاً.';

  @override
  String get appearanceTitle => 'المظهر والتصميم';

  @override
  String get appearanceThemeModeLabel => 'وضع الألوان';

  @override
  String get appearanceThemeSystem => 'تلقائي';

  @override
  String get appearanceThemeLight => 'فاتح';

  @override
  String get appearanceThemeDark => 'داكن';

  @override
  String get appearanceDesignLabel => 'اختر التصميم';

  @override
  String get appearanceDesignHorizon => 'فجر هادئ (60-30-10)';

  @override
  String get appearanceDesignHorizonDesc =>
      'أردوازي وحجر جيري مطفي بلمسة رمليّة هادئة';

  @override
  String get appearanceDesignSanctuary => 'المحراب الزمردي';

  @override
  String get appearanceDesignSanctuaryDesc => 'زمردي عميق وخطوط معمارية هادئة';

  @override
  String get appearanceDesignEditorial => 'التحريري السويسري';

  @override
  String get appearanceDesignEditorialDesc =>
      'تباين حاد وبساطة الساعات الكلاسيكية';

  @override
  String get scheduleSelectCityTitle => 'اختر المدينة';

  @override
  String get scheduleSelectMethodTitle => 'طريقة حساب المواقيت';

  @override
  String get cityCairo => 'القاهرة';

  @override
  String get cityAlexandria => 'الإسكندرية';

  @override
  String get cityMakkah => 'مكة المكرمة';

  @override
  String get cityMadinah => 'المدينة المنورة';

  @override
  String get cityRiyadh => 'الرياض';

  @override
  String get cityDubai => 'دبي';

  @override
  String get cityIstanbul => 'إسطنبول';

  @override
  String get cityLondon => 'لندن';

  @override
  String get cityNewYork => 'نيويورك';

  @override
  String get methodEgyptian => 'الهيئة المصرية العامة للمساحة';

  @override
  String get methodUmmAlQura => 'أم القرى';

  @override
  String get methodMuslimWorldLeague => 'رابطة العالم الإسلامي';

  @override
  String get methodNorthAmerica => 'أمريكا الشمالية (ISNA)';

  @override
  String get methodKarachi => 'كراتشي';

  @override
  String get methodDubai => 'دبي';

  @override
  String get methodTurkey => 'الشؤون الدينية التركية';

  @override
  String get appearanceDesignLiquid => 'الزجاج السائل';

  @override
  String get appearanceDesignLiquidDesc => 'زجاج جليدي شفاف ولمسة سماوية مضيئة';

  @override
  String get appearanceDesignDesert => 'سراب الصحراء';

  @override
  String get appearanceDesignDesertDesc => 'رمال دافئة وتيراكوتا ونحاس مصقول';

  @override
  String get appearanceDesignNordic => 'الصقيع الشمالي';

  @override
  String get appearanceDesignNordicDesc => 'بساطة إسكندنافية وأزرق جليدي نقي';

  @override
  String get appearanceDesignVelvet => 'مخمل منتصف الليل';

  @override
  String get appearanceDesignVelvetDesc => 'ليلي مخملي عميق ومدار ذهبي وردي';

  @override
  String get challengeRamOnlyBadge => 'في الذاكرة فقط • يُحذف خلال < 500ms';

  @override
  String get alarmChallengeRuleHint =>
      'لا يمكن إغلاق المنبّه قبل إتمام تحدي إثبات الفعل.';

  @override
  String get settingsBarcodeTitle => 'باركود الحمام (البديل الأوفلاين)';

  @override
  String get settingsBarcodeSubtitle =>
      'يُستخدم للتحقق من استيقاظك عند انقطاع الإنترنت أو تعذر الاتصال بـ Gemini.';

  @override
  String settingsBarcodeRegistered(String code) {
    return 'الباركود المسجل: $code';
  }

  @override
  String get settingsBarcodeNotSet => 'لم يتم تسجيل باركود للحمام بعد';

  @override
  String get settingsBarcodeScanOrEditButton => 'مسح أو تعديل الباركود';

  @override
  String get settingsBarcodeClearButton => 'حذف الباركود';

  @override
  String get settingsBarcodeSavedMessage => 'تم حفظ باركود الحمام بنجاح.';

  @override
  String get settingsBarcodeClearedMessage => 'تم حذف باركود الحمام.';

  @override
  String get settingsApiKeyTitle => 'مفتاح Gemini API والخصوصية';

  @override
  String get settingsApiKeyVerified => 'مفتاح API مُفعّل ومحفوظ بأمان';

  @override
  String get settingsApiKeyNotSet => 'لم يتم إعداد مفتاح Gemini API مفعّل';

  @override
  String get settingsApiKeyUpdateButton => 'تحديث مفتاح Gemini API';

  @override
  String get settingsEditLocationMethodButton =>
      'تعديل المدينة والإحداثيات وطريقة الحساب';

  @override
  String get settingsPermissionsTitle => 'حالة صلاحيات النظام الإلزامية';

  @override
  String get settingsVacationDeactivateButton => 'إنهاء وضع الإجازة الآن';

  @override
  String get settingsAlarmAndLocationSavedMessage => 'تم حفظ إعدادات الموقع.';

  @override
  String get onboardingPermNotificationsTitle => 'الإشعارات';

  @override
  String get onboardingPermNotificationsDesc =>
      'بدونها لا تظهر شاشة المنبه عند الرنين، ويرن الصوت فقط.';

  @override
  String get challengeTiltOutOfRange =>
      'أمسك الهاتف بزاوية الوقوف ثم حاول مرة أخرى.';

  @override
  String get challengeMathTitle => 'تحدي الحساب واقفاً';

  @override
  String get challengeMathInstruction =>
      'قف وأمسك الهاتف بزاوية بين -60° و 25° ثم حل ثلاث مسائل بلوحة الأرقام.';

  @override
  String challengeMathProgress(int current, int total) {
    return 'المسألة $current من $total';
  }

  @override
  String challengeMathProblemAddSemantics(String left, String right) {
    return '$left زائد $right';
  }

  @override
  String challengeMathProblemSubtractSemantics(String left, String right) {
    return '$left ناقص $right';
  }

  @override
  String challengeMathAnswerSemantics(String answer) {
    return 'إجابتك: $answer';
  }

  @override
  String get challengeMathAnswerEmptySemantics => 'لم تُدخل إجابة بعد';

  @override
  String get challengeMathDelete => 'حذف';

  @override
  String get challengeMathConfirm => 'تأكيد';

  @override
  String get challengeMathWrong =>
      'الإجابة غير صحيحة. هذه مسألة جديدة، وما حللته يبقى محسوباً.';

  @override
  String get challengeMathAdjustPhone =>
      'قف واضبط وضع الهاتف ثم أكّد الإجابة مرة أخرى.';

  @override
  String challengeMathTiltInvalid(String degrees) {
    return 'اضبط زاوية الهاتف بين -60° و 25° (الحالية: $degrees°)';
  }

  @override
  String get challengeSwitchToMath => 'لا توجد سجادة؟ أكمل بتحدي الحساب';

  @override
  String get lightCheckTitle => 'فحص الإضاءة';

  @override
  String get lightCheckInstruction =>
      'وجّه الكاميرا نحو مكان مضاء: الغرفة أو الحمام أو الممر. يلزم أن تعمّ الإضاءة الصورة كلها.';

  @override
  String get lightCheckMeasuring => 'جارٍ قياس الإضاءة…';

  @override
  String get lightCheckPassed => 'نجح فحص الإضاءة.';

  @override
  String get lightCheckFailed =>
      'الإضاءة غير كافية أو متركزة في بقعة واحدة. أنِر المكان ثم أعد المحاولة.';

  @override
  String get lightCheckCameraUnavailable =>
      'تعذّر تشغيل الكاميرا. أعد المحاولة أو انتقل إلى التحدي الكامل.';

  @override
  String get lightCheckPermissionDenied =>
      'لم يُسمح باستخدام الكاميرا. فعّل الإذن من إعدادات الجهاز أو انتقل إلى التحدي الكامل.';

  @override
  String get lightCheckFullChallenge => 'التحدي الكامل';

  @override
  String get lightCheckFailedWhileRinging =>
      'المنبه يرنّ الآن، لذا يلزم التحدي الكامل.';

  @override
  String get lightCheckPreviewLabel => 'معاينة الكاميرا';

  @override
  String lightCheckMedianValue(String value, String minimum) {
    return 'وسيط الإضاءة: $value (الحد الأدنى $minimum)';
  }

  @override
  String lightCheckLitShareValue(String value, String minimum) {
    return 'الخانات المضاءة: $value٪ (الحد الأدنى $minimum٪)';
  }

  @override
  String get homeTitle => 'منبهات الصلاة';

  @override
  String get prayerFajr => 'الفجر';

  @override
  String get prayerDhuhr => 'الظهر';

  @override
  String get prayerAsr => 'العصر';

  @override
  String get prayerMaghrib => 'المغرب';

  @override
  String get prayerIsha => 'العشاء';

  @override
  String get prayerJumuah => 'الجمعة';

  @override
  String prayerPair(String first, String second) {
    return '$first و$second';
  }

  @override
  String alarmTitle(String prayer) {
    return 'منبه $prayer';
  }

  @override
  String alarmSwitchLabel(String prayer) {
    return 'تشغيل منبه $prayer';
  }

  @override
  String get strictnessLight => 'خفيف';

  @override
  String get strictnessMedium => 'متوسط';

  @override
  String get strictnessStrict => 'صارم';

  @override
  String get strictnessLightHint => 'زر إيقاف عادي، وغفوة دون حد';

  @override
  String get strictnessMediumHint =>
      'ثلاث رنات على الأكثر، وينتهي بإتمام التحدي';

  @override
  String get strictnessStrictHint => 'يستمر الرنين حتى تُتم التحدي';

  @override
  String get ruleAtAdhan => 'مع الأذان';

  @override
  String ruleBeforeAdhan(int minutes) {
    String _temp0 = intl.Intl.pluralLogic(
      minutes,
      locale: localeName,
      other: 'قبل الأذان بـ $minutes دقيقة',
      few: 'قبل الأذان بـ $minutes دقائق',
      two: 'قبل الأذان بدقيقتين',
      one: 'قبل الأذان بدقيقة',
    );
    return '$_temp0';
  }

  @override
  String ruleAfterAdhan(int minutes) {
    String _temp0 = intl.Intl.pluralLogic(
      minutes,
      locale: localeName,
      other: 'بعد الأذان بـ $minutes دقيقة',
      few: 'بعد الأذان بـ $minutes دقائق',
      two: 'بعد الأذان بدقيقتين',
      one: 'بعد الأذان بدقيقة',
    );
    return '$_temp0';
  }

  @override
  String get ruleFixed => 'ساعة ثابتة';

  @override
  String get homeSilentFridays => 'لا يرن يوم الجمعة';

  @override
  String get homeNextAlarm => 'المنبه التالي';

  @override
  String get homeNoAlarmOn => 'لا توجد منبهات مفعّلة';

  @override
  String get homeFajrLocked =>
      'منبه الفجر مقفل من قبل موعده بـ 30 دقيقة حتى إتمام التحدي.';

  @override
  String activeAlarmRinging(String prayer) {
    return 'منبه $prayer يرن الآن';
  }

  @override
  String activeAlarmSnoozed(String prayer) {
    return 'منبه $prayer في غفوة';
  }

  @override
  String get activeAlarmCountdownHint => 'باقٍ على الرنة التالية';

  @override
  String get activeAlarmStartChallenge => 'استيقظت — ابدأ التحدي الآن';

  @override
  String get activeAlarmLightCheckHint =>
      'أثناء الغفوة يكفي فحص الإضاءة: وجّه الكاميرا إلى الغرفة وهي مضاءة.';

  @override
  String sheetAdhanAt(String time) {
    return 'الأذان $time';
  }

  @override
  String get sheetTimeRow => 'الموعد';

  @override
  String get sheetStrictnessRow => 'الصرامة';

  @override
  String get sheetChallengeRow => 'التحدي';

  @override
  String get sheetByAdhan => 'حسب الأذان';

  @override
  String get sheetOffsetBefore => 'قبله';

  @override
  String get sheetOffsetAt => 'معه';

  @override
  String get sheetOffsetAfter => 'بعده';

  @override
  String sheetOffsetMinutes(int minutes) {
    String _temp0 = intl.Intl.pluralLogic(
      minutes,
      locale: localeName,
      other: '$minutes دقيقة',
      few: '$minutes دقائق',
      two: 'دقيقتان',
      one: 'دقيقة واحدة',
    );
    return '$_temp0';
  }

  @override
  String get sheetOffsetLess => 'إنقاص الدقائق';

  @override
  String get sheetOffsetMore => 'زيادة الدقائق';

  @override
  String get sheetAlarmTime => 'وقت المنبه';

  @override
  String get sheetFajrAlwaysStrict =>
      'منبه الفجر صارم دائماً ولا يمكن تغيير مستواه.';

  @override
  String get challengeChoicePhoto => 'صورة السجادة';

  @override
  String get challengeChoicePhotoHint => 'يحتاج إلى الإنترنت';

  @override
  String get challengeChoiceBarcode => 'باركود الحمام';

  @override
  String get challengeChoiceBarcodeHint => 'يعمل دون إنترنت';

  @override
  String get challengeChoiceMath => 'حل مسائل حسابية واقفاً';

  @override
  String get challengeChoiceMathHint => 'يعمل في أي مكان';

  @override
  String get challengeChoiceNone => 'بلا تحدٍّ';

  @override
  String get sheetLightNoChallenge =>
      'المستوى الخفيف بلا تحدٍّ، ويكفي زر الإيقاف.';

  @override
  String get sheetMathFallback =>
      'إذا تعذّر هذا التحدي وقت الرنين، تظهر المسائل الحسابية تلقائياً.';

  @override
  String get sheetStepsTitle => 'ما سيحدث';

  @override
  String stepLight(String time) {
    return '$time · يرن المنبه، وينتهي بزر الإيقاف';
  }

  @override
  String stepMediumFirst(String time) {
    return '$time · الرنة الأولى';
  }

  @override
  String stepMediumSecond(String time) {
    return '$time · الرنة الثانية';
  }

  @override
  String stepMediumThird(String time) {
    return '$time · الرنة الثالثة، ثم يُسجَّل «فائت»';
  }

  @override
  String stepStrictFirst(String time) {
    return '$time · الرنة الأولى، مع غفوة واحدة';
  }

  @override
  String stepStrictRepeat(String time) {
    return '$time · يتكرر الرنين كل دقيقة';
  }

  @override
  String get stepStrictEnd => 'يتوقف عند إتمام التحدي';

  @override
  String warnAfterPrayerTime(String prayer, String end, String time) {
    return 'هذا الموعد بعد انتهاء وقت $prayer ($end $time).';
  }

  @override
  String warnBeforeAdhan(String prayer, String time) {
    return 'هذا الموعد قبل أذان $prayer بأكثر من ساعة (الأذان $time).';
  }

  @override
  String get warnStillRings => 'سيعمل المنبه كالمعتاد، لكن تأكد من الموعد.';

  @override
  String warnCloseAlarms(String prayers) {
    return 'الفارق بين هذا المنبه ومنبه $prayers أقل من 15 دقيقة.';
  }

  @override
  String get windowEndSunrise => 'الشروق';

  @override
  String get windowEndAsr => 'أذان العصر';

  @override
  String get windowEndMaghrib => 'أذان المغرب';

  @override
  String get windowEndIsha => 'أذان العشاء';

  @override
  String get windowEndFajr => 'أذان الفجر';

  @override
  String get settingsLocationTitle => 'الموقع وطريقة الحساب';

  @override
  String get settingsMadhabTitle => 'موعد العصر (المذهب)';

  @override
  String get settingsMadhabShafi => 'الجمهور';

  @override
  String get settingsMadhabHanafi => 'الحنفي';

  @override
  String alarmPrayerTitle(String prayer) {
    String _temp0 = intl.Intl.selectLogic(prayer, {
      'fajr': 'الفجر',
      'dhuhr': 'الظهر',
      'asr': 'العصر',
      'maghrib': 'المغرب',
      'isha': 'العشاء',
      'jumuah': 'الجمعة',
      'other': '',
    });
    return 'منبه $_temp0';
  }

  @override
  String alarmPrayerRinging(String prayer) {
    String _temp0 = intl.Intl.selectLogic(prayer, {
      'fajr': 'الفجر',
      'dhuhr': 'الظهر',
      'asr': 'العصر',
      'maghrib': 'المغرب',
      'isha': 'العشاء',
      'jumuah': 'الجمعة',
      'other': '',
    });
    return 'حان وقت صلاة $_temp0';
  }

  @override
  String alarmMergedTitle(String prayers) {
    return 'منبه $prayers';
  }

  @override
  String alarmMergedRinging(String prayers) {
    return 'حان وقت $prayers';
  }

  @override
  String get alarmStopButton => 'إيقاف';

  @override
  String get alarmMediumHint => 'ثلاث رنّات على الأكثر، ويُنهيها إتمام التحدي.';

  @override
  String get homeAlarmActiveLocked =>
      'لا يمكن تعديل هذا المنبه أو إيقافه وهو يرنّ أو في غفوة.';
}
