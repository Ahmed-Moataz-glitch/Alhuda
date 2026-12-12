import 'package:flutter/material.dart';
import 'package:alhuda/features/app_guide/data/models/app_feature_info.dart';
import 'package:alhuda/features/app_guide/data/models/app_guide_step.dart';
import 'package:alhuda/features/allah_names/presentation/view/widgets/allah_names_widget.dart';
import 'package:alhuda/features/azkar/presentation/view/widgets/azkar_widget.dart';
import 'package:alhuda/features/fiqh/presentation/view/widgets/fiqh_widget.dart';
import 'package:alhuda/features/hadith/presentation/view/widgets/hadith_widget.dart';
import 'package:alhuda/features/prayer_times/presentation/view/widgets/prayer_times_widget.dart';
import 'package:alhuda/features/qibla/presentation/view/pages/qiblah_page.dart';
import 'package:alhuda/features/quran/presentation/view/widgets/quran_widget.dart';
import 'package:alhuda/features/tajweed_mutun/presentation/view/widgets/tajweed_mutun_widget.dart';
import 'package:alhuda/features/takweem/presentation/view/widgets/hijri_calendar_widget.dart';
import 'package:alhuda/features/tasbeeh/presentation/view/widgets/tasbeeh_widget.dart';

class AppGuideData {
  static const String videoAssetPath = 'assets/video/app_guide.mp4';
  static const String videoUrl = 'https://www.youtube.com/watch?v=5lrnmmRFXSI';
  static const String videoId = '5lrnmmRFXSI';
  static const String videoTitle = 'شرح مميزات وطريقة استخدام تطبيق الهُدى';
  static const String videoDescription =
      'جولة مرئية شاملة تستعرض كيفية تصفح القرآن والتفسير، معرفة القبلة بالشمس بدون نت، متابعة الأذكار ومواقيت الصلاة، والتسبيح الإلكتروني.';

  static List<AppFeatureInfo> getFeatures() => [
        AppFeatureInfo(
          id: 'quran',
          title: 'المصحف الشريف',
          subtitle: 'تلاوة وتفسير وبحث الآيات',
          description:
              'تصفح القرآن الكريم كاملاً برسم عثماني واضح مع إمكانية قراءة التفسير الميسر لأي آية بنقرة واحدة، وحفظ العلامات المرجعية والبحث السريع.',
          badge: '١١٤ سورة',
          icon: Icons.menu_book_rounded,
          highlights: [
            'فهرس كامل للسور مع بيان مكية أو مدنية وعدد الآيات',
            'تفسير ميسر بضغطة زر لكل آية لتسهيل التدبر',
            'حفظ العلامات المرجعية والصفحات للرجوع إليها لاحقاً',
            'وضوح تام للخط القرآني مع تناسق كامل في القراءة',
          ],
          navigationBuilder: (_) => const QuranWidget(),
        ),
        AppFeatureInfo(
          id: 'hadith',
          title: 'الأحاديث النبوية',
          subtitle: 'صحيح البخاري ومسلم والأربعون النووية',
          description:
              'مكتبة شاملة للسنة النبوية الشريفة مصنفة حسب الأبواب والكتب، مع إمكانية البحث الفوري في نصوص الأحاديث وشروحها دون الحاجة للإنترنت.',
          badge: 'كتب الصحاح',
          icon: Icons.auto_stories_rounded,
          highlights: [
            'صحيح الإمام البخاري كاملاً بجميع أبوابه وأحاديثه',
            'صحيح الإمام مسلم مصنفاً حسب الكتب الفقهية والروحانية',
            'الأربعون النووية مع الشرح المبسط والتخريج',
            'محرك بحث فوري وسلس في جميع متون الأحاديث',
          ],
          navigationBuilder: (_) => const HadithWidget(),
        ),
        AppFeatureInfo(
          id: 'prayer_times',
          title: 'مواقيت الصلاة والأذان',
          subtitle: 'مواقيت دقيقة وتنبيهات الأذان لكل المدن',
          description:
              'متابعة الصلوات الخمس والوقت المتبقي حتى الصلاة القادمة بدقة متناهية، مع إشعارات الأذان المسموعة واختيار أصوات المؤذنين ودعم التوقيت الصيفي.',
          badge: 'الصلوات الخمس',
          icon: Icons.access_time_filled_rounded,
          highlights: [
            'حساب فلكي دقيق لمواقيت الصلاة وفق خطوط الطول والعرض',
            'إشعارات وتنبيهات أذان مع خيارات التحكم والوقف',
            'قائمة واسعة بمدن ومحافظات مصر والعالم الإسلامي',
            'دعم التوقيت الصيفي والتعديل اليدوي للدقائق',
          ],
          navigationBuilder: (_) => const PrayerTimesWidget(),
        ),
        AppFeatureInfo(
          id: 'qibla',
          title: 'القبلة',
          subtitle: 'بوصلة الكعبة وطريقة الشمس والقمر',
          description:
              'تحديد دقيق لاتجاه القبلة بواسطة مستشعر البوصلة المباشر، أو بطريقة الشمس والقمر الفلكية المبتكرة 100% بدون إنترنت وبدون مستشعر.',
          badge: 'مستشعر وفلكي',
          icon: Icons.explore_rounded,
          highlights: [
            'فحص تلقائي لمستشعر البوصلة في الهاتف لتحديد الوضع الأنسب',
            'بوصلة حية تفاعلية مع توجيه دقيق ومباشر نحو الكعبة المشرفة',
            'طريقة فلكية ذكية عبر الشمس والقمر للأجهزة التي لا تدعم مستشعر البوصلة',
            'تعمل دون الحاجة إلى إنترنت وبلا استهلاك بيانات',
          ],
          navigationBuilder: (_) => const QiblahPage(hasScaffold: false),
        ),
        AppFeatureInfo(
          id: 'takweem',
          title: 'التقويم الهجري',
          subtitle: 'المناسبات الإسلامية، أطوار القمر ومحول التاريخ',
          description:
              'عرض متكامل للتقويمين الهجري والميلادي مع متابعة الأيام البيض، المناسبات الدينية المباركة، ومراحل طور القمر مع أداة دقيقة لتحويل التواريخ.',
          badge: 'هجري وميلادي',
          icon: Icons.calendar_month_rounded,
          highlights: [
            'مطابقة دقيقة بين التاريخ الهجري والميلادي يومياً',
            'تنبيهات للأيام البيض ومواسم الصيام والمناسبات الدينية',
            'استعراض تفاعلي لأطوار القمر (هلال، بدر، محاق)',
            'محول تواريخ سريع ودقيق بين الهجري والميلادي',
          ],
          navigationBuilder: (_) => const HijriCalendarWidget(),
        ),
        AppFeatureInfo(
          id: 'tasbeeh',
          title: 'التسبيح الحر والسبحة',
          subtitle: 'سبحة ذكية وتتبع الأوراد اليومية',
          description:
              'سبحة إلكترونية متطورة تساعدك على ذكر الله والاستغفار مع خاصية الاهتزاز اللمسي لتأكيد التسبيح دون الحاجة للنظر إلى الشاشة وتتبع الإجمالي.',
          badge: 'عداد الأوراد',
          icon: Icons.fingerprint_rounded,
          highlights: [
            'عداد تفاعلي سريع مع زر إعادة ضبط بنقرة واحدة',
            'اهتزاز لمسي هادئ عند كل تسبيحة وعند إتمام الهدف',
            'أذكار واستغفارات جاهزة مع إمكانية إضافة أوراد خاصة',
            'حفظ تلقائي للعدادات حتى بعد إغلاق التطبيق',
          ],
          navigationBuilder: (_) => const TasbeehWidget(),
        ),
        AppFeatureInfo(
          id: 'azkar',
          title: 'حصن المسلم والأذكار',
          subtitle: 'أذكار الصباح والمساء واليوم والليلة',
          description:
              'تشكيلة وافية من أذكار المسلم اليومية من حصن المسلم، مزودة بعدادات تفاعلية تحسب التكرار المتبقي لكل ذكر مع بيان فضله وسنده.',
          badge: 'حصن المسلم',
          icon: Icons.shield_moon_rounded,
          highlights: [
            'أذكار الصباح والمساء مرتبة وسهلة القراءة',
            'أذكار النوم، الاستيقاظ، الصلاة، والمسجد وغيرها',
            'عداد تكرار تنازلي يتفاعل عند لمس كل ذكر',
            'نصوص مضبوطة بالشكل مع بيان أجر وثواب الذكر',
          ],
          navigationBuilder: (_) => const AzkarWidget(),
        ),
        AppFeatureInfo(
          id: 'allah_names',
          title: 'أسماء الله الحسنى',
          subtitle: '٩٩ اسماً بشواهدها ومعانيها القرآنية',
          description:
              'استعراض أسماء الله الحسنى بتصميم إيماني راقٍ، متضمناً معاني الأسماء الجليلة وشواهدها من الآيات القرآنية والأحاديث الشريفة.',
          badge: '٩٩ اسماً',
          icon: Icons.stars_rounded,
          highlights: [
            'بطاقات أنيقة لجميع أسماء الله الحسنى الـ ٩٩',
            'شرح لغوي وإيماني مبسط لكل اسم من أسماء الله',
            'الشواهد القرآنية والنبوية التي تذكر الاسم الكريم',
            'سهولة التصفح والتأمل في معاني وأسرار الأسماء',
          ],
          navigationBuilder: (_) => const AllahNamesWidget(),
        ),
        AppFeatureInfo(
          id: 'fiqh',
          title: 'الفقه الإسلامي الميسر',
          subtitle: 'موسوعة الأحكام الفقهية الميسرة',
          description:
              'مرجع فقهي ميسر وموثق يقدم أحكام العبادات من طهارة وصلاة وصيام وزكاة وحج بأسلوب عصري واضح يجيب عن استفسارات المسلم اليومية.',
          badge: 'أحكام ومسائل',
          icon: Icons.library_books_rounded,
          highlights: [
            'أبواب الطهارة والصلاة والصيام والزكاة والحج',
            'إجابات مباشرة وميسرة على المسائل الفقهية الشائعة',
            'مدعومة بالأدلة من القرآن الكريم والسنة المطهرة',
            'فهرسة مريحة للوصول السريع إلى أي مسألة',
          ],
          navigationBuilder: (_) => const FiqhWidget(),
        ),
        AppFeatureInfo(
          id: 'tajweed_mutun',
          title: 'متون التجويد',
          subtitle: 'تحفة الأطفال والمقدمة الجزرية صوتاً ونصاً',
          description:
              'متنا التجويد المعتمدان: تحفة الأطفال للجمزوري والمقدمة الجزرية لابن الجزري، مع تلاوة صوتية متزامنة بيتاً ببيت وإمكانية التحميل بدون إنترنت وتكرار الحفظ.',
          badge: 'صوت ونص',
          icon: Icons.import_contacts_rounded,
          highlights: [
            'متن تحفة الأطفال كاملاً (٦١ بيتاً) والمقدمة الجزرية (١٠٩ أبيات)',
            'استماع متزامن مع تظليل البيت المقروء وتمرير تلقائي للنص',
            'تعدد القراء وإمكانية تكرار البيت أو الباب وسرعة القراءة للحفظ',
            'تحميل التلاوة للاستماع بدون إنترنت مع تتبع نسبة الحفظ والمفضلة',
          ],
          navigationBuilder: (_) => const TajweedMutunWidget(),
        ),
      ];

  static List<AppGuideStep> getGuideSteps() => [
        const AppGuideStep(
          title: 'تحديد القبلة بالشمس بدون إنترنت',
          subtitle: 'طريقة دقيقة ومجربة بدون أي بوصلة مغناطيسية',
          icon: Icons.wb_sunny_rounded,
          category: 'القبلة',
          steps: [
            'افتح قسم "القبلة" من الصفحة الرئيسية للتطبيق.',
            'ضع الهاتف على سطح أفقي مستوٍ في مكان تتخلله أشعة الشمس.',
            'وجّه الهاتف بحيث يتطابق خط الظل المرسوم على الشاشة مع الظل الفعلي لجسم عمودي.',
            'سيشير السهم الذهبي فوراً وبدقة تامة إلى اتجاه الكعبة المشرفة في مكة المكرمة.',
          ],
          tip:
              'هذه الطريقة مثالية داخل المنازل أو في الرحلات، ولا تتأثر بالمعادن المحيطة إطلاقاً.',
        ),
        const AppGuideStep(
          title: 'ضبط مواقيت الصلاة وصوت الأذان',
          subtitle: 'تخصيص مدينتك والتنبيهات المسموعة للصلوات الخمس',
          icon: Icons.access_time_filled_rounded,
          category: 'الصلاة',
          steps: [
            'ادخل إلى قسم "مواقيت الصلاة" واضغط على زر الإعدادات أو اسم المدينة.',
            'اختر محافظتك أو مدينتك من القائمة لتحديد الإحداثيات المناسبة بدقة.',
            'اضغط على أيقونة الإعدادات لتحديد صوت المؤذن المفضل أو تشغيل/إيقاف التنبيه لكل صلاة.',
            'يمكنك تفعيل خيار التوقيت الصيفي أو ضبط فارق الدقائق إذا لزم الأمر.',
          ],
          tip:
              'عند سماع الأذان يمكنك إيقافه أو تأجيله مباشرة من خلال الإشعار في شريط التنبيهات.',
        ),
        const AppGuideStep(
          title: 'قراءة القرآن الكريم والبحث وتفسير الآيات',
          subtitle: 'تجربة قراءة وتدبر مرنة وسلسة للآيات',
          icon: Icons.menu_book_rounded,
          category: 'المصحف',
          steps: [
            'انتقل إلى قسم "المصحف الشريف" واختر السورة أو الجزء من الفهرس.',
            'لقراءة تفسير أي آية، انقر على رقم الآية أو نصها لعرض التفسير الميسر فوراً في لوحة سفلية.',
            'استخدم زر البحث للوصول السريع إلى أي سورة أو كلمة في القرآن الكريم.',
            'انقر على أيقونة العلامة المرجعية لحفظ مكان توقفك والعودة إليه في أي وقت.',
          ],
          tip:
              'يمكنك التبديل بين عرض السور وعرض الأجزاء والعلامات عبر التبويبات العلوية.',
        ),
        const AppGuideStep(
          title: 'استخدام السبحة الإلكترونية وتتبع الأوراد',
          subtitle: 'تسبيح سلس وتنبيه لمسي بالأهداف المكتملة',
          icon: Icons.fingerprint_rounded,
          category: 'التسبيح',
          steps: [
            'افتح قسم "التسبيح الحر" وستجد زر التسبيح الدائري المريح.',
            'انقر في أي مكان داخل الدائرة الكبيرة للعدّ، وستشعر باهتزاز لمسي هادئ عند كل ضغطة.',
            'اختر الذكر المفضل من القائمة المنسدلة لتحديد الهدف (مثلاً ٣٣ أو ١٠٠ مرة).',
            'عند اكتمال الورد، ستتلقى تنبيهاً مميزاً، ويمكنك تصفير العداد للبدء من جديد.',
          ],
          tip:
              'حتى لو خرجت من التطبيق، سيبقى عدد التسبيحات محفوظاً تماماً كما تركته.',
        ),
        const AppGuideStep(
          title: 'قراءة أذكار الصباح والمساء بالعدادات',
          subtitle: 'حصن نفسك يومياً بأذكار مأثورة وتكرار تلقائي',
          icon: Icons.shield_moon_rounded,
          category: 'الأذكار',
          steps: [
            'افتح قسم "الأذكار" واختر بطاقة "أذكار الصباح" أو "أذكار المساء".',
            'اقرأ الذكر ثم انقر على بطاقة الذكر لتقليل العداد التنازلي للتكرار المطلوب.',
            'عند انتهاء تكرار الذكر، ستتغير علامة الإنجاز لتوضح اكتمال قراءته.',
            'يمكنك قراءة فضل الذكر وسنده أسفل كل بطاقة لزيادة الأجر واستحضار المعنى.',
          ],
          tip:
              'تحتوي الصفحة أيضاً على أذكار النوم والاستيقاظ وأذكار دبر كل صلاة مكتوبة.',
        ),
        const AppGuideStep(
          title: 'التبديل بين الوضع الليلي والنهاري',
          subtitle: 'راحة كاملة لعينيك أثناء القراءة في الظلام أو النور',
          icon: Icons.palette_outlined,
          category: 'المظهر',
          steps: [
            'في أعلى شاشة التطبيق الرئيسية (شمال العنوان)، اضغط على أيقونة الشمس/القمر.',
            'سيتحول التطبيق فوراً بين المظهر النهاري المضيء والوضع الليلي الداكن.',
            'بالضغط المطول على الأيقونة، يمكنك اختيار "تلقائي" ليتماشى التطبيق مع وضع هاتفك.',
          ],
          tip:
              'الوضع الليلي مصمم بألوان دافئة ومريحة تحمي العينين أثناء التلاوة الليلية.',
        ),
      ];
}
