part of 'holiday_calendar.dart';

// 按国务院办公厅年度通知及后续修订整理。跨年元旦归入 1 月 1 日所在年份。
const _pastSchedules = <int, List<_Break>>{
  // https://app.www.gov.cn/govdata/gov/201711/30/415918/article.html
  2018: [
    _Break(StatutoryHoliday.newYear, 20171230, 20180101),
    _Break(StatutoryHoliday.springFestival, 20180215, 20180221, [
      20180211,
      20180224,
    ]),
    _Break(StatutoryHoliday.qingming, 20180405, 20180407, [20180408]),
    _Break(StatutoryHoliday.labourDay, 20180429, 20180501, [20180428]),
    _Break(StatutoryHoliday.dragonBoat, 20180616, 20180618),
    _Break(StatutoryHoliday.midAutumn, 20180922, 20180924),
    _Break(StatutoryHoliday.nationalDay, 20181001, 20181007, [
      20180929,
      20180930,
    ]),
  ],
  // https://app.www.gov.cn/govdata/gov/201812/06/432792/article.html
  // 劳动节调整 https://app.www.gov.cn/govdata/gov/201903/22/436883/article.html
  2019: [
    _Break(StatutoryHoliday.newYear, 20181230, 20190101, [20181229]),
    _Break(StatutoryHoliday.springFestival, 20190204, 20190210, [
      20190202,
      20190203,
    ]),
    _Break(StatutoryHoliday.qingming, 20190405, 20190407),
    _Break(StatutoryHoliday.labourDay, 20190501, 20190504, [
      20190428,
      20190505,
    ]),
    _Break(StatutoryHoliday.dragonBoat, 20190607, 20190609),
    _Break(StatutoryHoliday.midAutumn, 20190913, 20190915),
    _Break(StatutoryHoliday.nationalDay, 20191001, 20191007, [
      20190929,
      20191012,
    ]),
  ],
  // https://app.www.gov.cn/govdata/gov/201911/21/451111/article.html
  // 春节延长 https://app.www.gov.cn/govdata/gov/202001/27/453442/article.html
  2020: [
    _Break(StatutoryHoliday.newYear, 20200101, 20200101),
    _Break(StatutoryHoliday.springFestival, 20200124, 20200202, [20200119]),
    _Break(StatutoryHoliday.qingming, 20200404, 20200406),
    _Break(StatutoryHoliday.labourDay, 20200501, 20200505, [
      20200426,
      20200509,
    ]),
    _Break(StatutoryHoliday.dragonBoat, 20200625, 20200627, [20200628]),
    _Break.combined(20201001, 20201008, [20200927, 20201010]),
  ],
  // https://app.www.gov.cn/govdata/gov/202011/26/465359/article.html
  2021: [
    _Break(StatutoryHoliday.newYear, 20210101, 20210103),
    _Break(StatutoryHoliday.springFestival, 20210211, 20210217, [
      20210207,
      20210220,
    ]),
    _Break(StatutoryHoliday.qingming, 20210403, 20210405),
    _Break(StatutoryHoliday.labourDay, 20210501, 20210505, [
      20210425,
      20210508,
    ]),
    _Break(StatutoryHoliday.dragonBoat, 20210612, 20210614),
    _Break(StatutoryHoliday.midAutumn, 20210919, 20210921, [20210918]),
    _Break(StatutoryHoliday.nationalDay, 20211001, 20211007, [
      20210926,
      20211009,
    ]),
  ],
  // https://app.www.gov.cn/govdata/gov/202110/25/477434/article.html
  2022: [
    _Break(StatutoryHoliday.newYear, 20220101, 20220103),
    _Break(StatutoryHoliday.springFestival, 20220131, 20220206, [
      20220129,
      20220130,
    ]),
    _Break(StatutoryHoliday.qingming, 20220403, 20220405, [20220402]),
    _Break(StatutoryHoliday.labourDay, 20220430, 20220504, [
      20220424,
      20220507,
    ]),
    _Break(StatutoryHoliday.dragonBoat, 20220603, 20220605),
    _Break(StatutoryHoliday.midAutumn, 20220910, 20220912),
    _Break(StatutoryHoliday.nationalDay, 20221001, 20221007, [
      20221008,
      20221009,
    ]),
  ],
  // https://app.www.gov.cn/govdata/gov/202212/08/495070/article.html
  2023: [
    _Break(StatutoryHoliday.newYear, 20221231, 20230102),
    _Break(StatutoryHoliday.springFestival, 20230121, 20230127, [
      20230128,
      20230129,
    ]),
    _Break(StatutoryHoliday.qingming, 20230405, 20230405),
    _Break(StatutoryHoliday.labourDay, 20230429, 20230503, [
      20230423,
      20230506,
    ]),
    _Break(StatutoryHoliday.dragonBoat, 20230622, 20230624, [20230625]),
    _Break.combined(20230929, 20231006, [20231007, 20231008]),
  ],
  // https://app.www.gov.cn/govdata/gov/202310/25/508678/article.html
  2024: [
    _Break(StatutoryHoliday.newYear, 20231230, 20240101),
    _Break(StatutoryHoliday.springFestival, 20240210, 20240217, [
      20240204,
      20240218,
    ]),
    _Break(StatutoryHoliday.qingming, 20240404, 20240406, [20240407]),
    _Break(StatutoryHoliday.labourDay, 20240501, 20240505, [
      20240428,
      20240511,
    ]),
    _Break(StatutoryHoliday.dragonBoat, 20240608, 20240610),
    _Break(StatutoryHoliday.midAutumn, 20240915, 20240917, [20240914]),
    _Break(StatutoryHoliday.nationalDay, 20241001, 20241007, [
      20240929,
      20241012,
    ]),
  ],
};
